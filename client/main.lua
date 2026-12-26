-- The medicine courier job: the pharmacy, the route, the bag, the handover and the panel. The server decides everything.
local player = GetResourceState('rsg-core') == 'started' and exports['rsg-core']:GetPlayerData() or nil
local state          -- the shift as the server sees it, or nil
local endsAt = 0     -- game timer at which the time is up
local run = 0        -- goes up whenever the stage or the load changes; old threads see it and stop
local blips, zones = {}, {}
local bag, panelOn, handing = nil, false, false
local GIVE_DICT, GIVE = 'mp_common', 'givetake1_a'

AddEventHandler('rsg-core:client:dataChanged', function(data) player = data end)

local function notify(key, kind) exports['rsg-core']:Notify({ description = L(key), type = kind, icon = 'car' }) end

local function help(key)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(L(key))
    EndTextCommandDisplayHelp(0, false, true, -1)
end

local function hired() return player ~= nil and type(player.jobs) == 'table' and player.jobs[Config.Job] ~= nil end
local function working() return player ~= nil and player.job ~= nil and player.job.name == Config.Job end
local function flat(a, b) return #(vector2(a.x, a.y) - vector2(b.x, b.y)) end

local function call(name)
    local res = Callback.await(name)
    if not res or not res.ok then notify(res and res.err or 'err_generic', 'error') return false end
    return true
end

local function car()
    if state and NetworkDoesNetworkIdExist(state.car) then
        local veh = NetworkGetEntityFromNetworkId(state.car)
        if veh ~= 0 and DoesEntityExist(veh) then return veh end
    end
end
local function atWheel(veh) return veh ~= nil and GetPedInVehicleSeat(veh, -1) == PlayerPedId() end

-- Number and distance of the nearest delivery that is left.
local function nearestStop(pos)
    local best, gap
    for n, stop in ipairs(state.stops) do
        local d = not stop.done and flat(pos, Config.Customers[stop.id].at)
        if d and (not gap or d < gap) then best, gap = n, d end
    end
    return best, gap
end

---------------------------------------------------------------- panel
local function panel()
    if not state or IsPauseMenuActive() then
        if panelOn then SendNUIMessage({ action = 'hide' }) panelOn = false end
        return
    end
    panelOn = true
    local d = { action = 'panel', position = Config.PanelPosition, title = 'QuickiePharm', status = L('stage_' .. state.stage), rows = {},
        foot = { { L('panel_done'), tostring(state.done) }, { L('panel_total'), '$' .. state.total } } }
    if state.stage ~= 'return' then
        local left = state.stage == 'deliver' and math.max(0, math.ceil((endsAt - GetGameTimer()) / 1000)) or state.clock
        local share = left / math.max(1, state.clockTotal)
        d.bar = { label = L('panel_time'), value = ('%d:%02d'):format(left // 60, left % 60), share = share, low = share < 0.2 }
        d.rows[1] = { L('panel_intact'), state.intact .. '%' }
        d.rows[2] = { L('panel_delivered'), ('%d / %d'):format(state.count - state.left, state.count) }
        d.rows[3] = { L('panel_round'), '$' .. state.round }
        local n = state.stage == 'deliver' and nearestStop(GetEntityCoords(PlayerPedId()))
        if n then d.rows[4] = { L('panel_next'), Config.Customers[state.stops[n].id].name } end
    end
    SendNUIMessage(d)
end

CreateThread(function() -- the countdown, and hiding the panel behind the pause menu
    while true do
        Wait(500)
        if state then panel() end
    end
end)

---------------------------------------------------------------- map
local function clearBlips()
    for _, b in ipairs(blips) do if DoesBlipExist(b) then RemoveBlip(b) end end
    blips = {}
end

local function addBlip(pos, name, routed)
    local b = AddBlipForCoord(pos.x, pos.y, pos.z)
    SetBlipSprite(b, 1)
    SetBlipColour(b, 5)
    SetBlipScale(b, 0.9)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(name)
    EndTextCommandSetBlipName(b)
    if routed then
        SetBlipRoute(b, true)
        SetBlipRouteColour(b, 5)
    end
    blips[#blips + 1] = b
end

-- Every open delivery gets a blip, the nearest one the route. With an empty car: the pharmacy.
local function drawRoute()
    clearBlips()
    if not state then return end
    if state.stage == 'return' then return addBlip(Config.Pharmacy, L('blip_reload'), true) end
    local near = nearestStop(GetEntityCoords(PlayerPedId()))
    for n, stop in ipairs(state.stops) do
        local c = Config.Customers[stop.id]
        if not stop.done then addBlip(c.at, c.name, n == near) end
    end
end

---------------------------------------------------------------- the bag in the courier's hand
local function dropBag()
    if bag and DoesEntityExist(bag) then DeleteEntity(bag) end
    bag = nil
end

local noBag = false -- the game does not have the model
local function carryBag()
    if bag and DoesEntityExist(bag) or noBag then return end
    bag = nil
    local model = joaat(Config.CarryModel)
    if not IsModelInCdimage(model) then noBag = true return end
    RequestModel(model)
    local limit = GetGameTimer() + 5000
    while not HasModelLoaded(model) and GetGameTimer() < limit do Wait(0) end
    local ped = PlayerPedId()
    if not HasModelLoaded(model) or not state or state.stage ~= 'deliver' or IsPedInAnyVehicle(ped, true) then return end -- things may have changed while loading
    local pos = GetEntityCoords(ped)
    bag = CreateObject(model, pos.x, pos.y, pos.z - 5.0, true, true, false)
    SetModelAsNoLongerNeeded(model)
    if not bag or bag == 0 then bag = nil return end
    SetEntityCollision(bag, false, false)
    AttachEntityToEntity(bag, ped, GetPedBoneIndex(ped, 57005), 0.39, 0.0, 0.0, 0.0, 266.0, 60.0, true, true, false, true, 1, true)
end

local function handover(id, n)
    handing = true
    local ped = PlayerPedId()
    local ok, err = pcall(function()
        RequestAnimDict(GIVE_DICT)
        local limit = GetGameTimer() + 3000
        while not HasAnimDictLoaded(GIVE_DICT) and GetGameTimer() < limit do Wait(0) end
        if HasAnimDictLoaded(GIVE_DICT) then
            TaskPlayAnim(ped, GIVE_DICT, GIVE, 4.0, -4.0, 1500, 48, 0.0, false, false, false)
            Wait(1000)
            RemoveAnimDict(GIVE_DICT)
        end
    end)
    if not ok then print(('^1[rsg-medcourier] handover: %s^0'):format(err)) end
    local res
    for _ = 1, 3 do -- the server may still see the courier a moment behind
        if run ~= id or not state then break end
        res = Callback.await('deliver', state.load, n)
        if res and res.ok then break end
        Wait(500)
    end
    if res and res.ok then
        dropBag()
        PlaySoundFrontend(-1, 'PICKUP_DEFAULT', 'HUD_FRONTEND_STANDARD_PICKUPS_SOUNDSET', true)
    elseif run == id then notify(res and res.err or 'err_generic', 'error') end
    handing = false
end

---------------------------------------------------------------- on the road
local function marker(at, size)
    DrawMarker(1, at.x, at.y, at.z - 0.3, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, size, size, 1.0, 56, 189, 248, 140, false, false, 2, false, nil, nil, false)
end

local function deliverLoop(id)
    while run == id and state do
        local wait, ped = 500, PlayerPedId()
        local pos = GetEntityCoords(ped)
        local n, gap = nearestStop(pos)
        if not n then return end
        local spot = Config.Customers[state.stops[n].id].at
        local onFoot = not IsPedInAnyVehicle(ped, true)
        if onFoot and gap < Config.CarryDistance and not IsEntityDead(ped) then
            if not handing then carryBag() end
        elseif bag and not handing then dropBag() end
        if gap < Config.CarryDistance then
            wait = 0
            marker(spot, 1.0)
            if gap < 1.5 and onFoot and math.abs(pos.z - spot.z) < 2.5 then
                if not handing then
                    help('help_deliver')
                    if IsControlJustPressed(0, 38) and not IsEntityDead(ped) then CreateThread(function() handover(id, n) end) handing = true end
                end
            elseif gap < 14.0 and not onFoot then
                help('help_onfoot')
            end
        end
        Wait(wait)
    end
end

local function returnLoop(id)
    while run == id and state do
        local wait, veh = 500, car()
        if atWheel(veh) then
            local gap = flat(GetEntityCoords(veh), Config.Pharmacy)
            if gap < 80.0 then
                wait = 0
                marker(Config.Bays[1], 4.0)
                if gap < Config.ReturnRadius and GetEntitySpeed(veh) >= 1.0 then help('help_reload') end
            end
        end
        Wait(wait)
    end
end

---------------------------------------------------------------- server messages
RegisterNetEvent('rsg-medcourier:client:shift', function(new)
    local old = state
    state = new
    endsAt = GetGameTimer() + new.clock * 1000
    panel()
    if old and old.stage == new.stage and old.load == new.load then
        if old.left ~= new.left then drawRoute() end
        return
    end
    run = run + 1
    local id = run
    drawRoute()
    if new.stage == 'deliver' then
        notify('go_deliver', 'info')
        CreateThread(function() deliverLoop(id) end)
    else
        dropBag()
        if new.stage == 'return' then CreateThread(function() returnLoop(id) end) end
    end
end)

RegisterNetEvent('rsg-medcourier:client:shiftEnded', function()
    local veh, ped = car(), PlayerPedId()
    run, state = run + 1, nil
    clearBlips()
    dropBag()
    panel()
    if veh and IsPedInVehicle(ped, veh, false) then TaskLeaveVehicle(ped, veh, 0) end
end)

-- Back at the pharmacy: the car is repaired with the new load.
RegisterNetEvent('rsg-medcourier:client:service', function(net)
    local veh = NetworkDoesNetworkIdExist(net) and NetworkGetEntityFromNetworkId(net) or 0
    if veh == 0 or not NetworkHasControlOfEntity(veh) then return end
    SetVehicleFixed(veh)
    SetVehicleDirtLevel(veh, 0.0)
end)

---------------------------------------------------------------- engine and looks
-- The car is made by the server and the game does not always start its engine by itself, so it is started here: when the courier
-- sits down, and when they accelerate with the engine off. An empty or wrecked car stays off.
local function startEngine(veh)
    local fuel = tonumber(Entity(veh).state.fuel)
    if (fuel and fuel <= 0) or GetVehicleEngineHealth(veh) <= 0 then return end
    SetVehicleNeedsToBeHotwired(veh, false)
    SetVehicleUndriveable(veh, false)
    SetVehicleEngineOn(veh, true, false, false)
end

local dressed
local function dress(veh)
    if dressed == veh then return end
    dressed = veh
    local c = Config.Car.colour
    if not c then return end
    SetVehicleColours(veh, c[1], c[2])
    SetVehicleExtraColours(veh, c[3], c[4])
end

CreateThread(function()
    local tries = 0
    while true do
        local wait, veh = 500, car()
        if atWheel(veh) then
            wait = 200
            dress(veh)
            if GetIsVehicleEngineRunning(veh) then
                tries = 15 -- started; from now on the courier may switch it off
            elseif tries < 15 or IsControlPressed(0, 71) then -- 71: accelerate
                tries = tries + 1
                startEngine(veh)
            end
        else
            tries = 0
            if not veh then dressed = nil end
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- the pharmacy
local function hire() call('hire') end
local function startShift() call('start') end
local function endShift() if not handing then call('stop') end end

local function action() -- what the E key does at the door
    if state then endShift() elseif hired() then startShift() else hire() end
end

local function useTarget() return Config.UseTarget and GetResourceState('rsg-target') == 'started' end

local function removeZones()
    if GetResourceState('rsg-target') == 'started' then
        for _, z in ipairs(zones) do exports['rsg-target']:removeZone(z) end
    end
    zones = {}
end

local function registerTarget()
    if not useTarget() then return end
    removeZones()
    local dist = Config.CounterDistance
    zones[1] = exports['rsg-target']:addSphereZone({ coords = Config.Pharmacy, radius = 1.5, name = 'rsg-medcourier:door', options = {
        { name = 'medcourier_hire', label = L('target_hire'), icon = 'fa-solid fa-briefcase', distance = dist, canInteract = function() return Config.OpenHiring and not hired() end, onSelect = hire },
        { name = 'medcourier_start', label = L('target_start'), icon = 'fa-solid fa-box-open', distance = dist, canInteract = function() return hired() and not state end, onSelect = startShift },
        { name = 'medcourier_stop', label = L('target_stop'), icon = 'fa-solid fa-flag-checkered', distance = dist, canInteract = function() return state ~= nil end, onSelect = endShift },
    } })
end
AddEventHandler('onClientResourceStart', function(res) if res == 'rsg-target' then zones = {} registerTarget() end end)

CreateThread(function()
    local d = Config.Pharmacy
    if Config.Blip then
        local b = AddBlipForCoord(d.x, d.y, d.z)
        SetBlipSprite(b, Config.Blip.sprite)
        SetBlipColour(b, Config.Blip.colour)
        SetBlipScale(b, Config.Blip.scale)
        SetBlipAsShortRange(b, true)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentSubstringPlayerName('QuickiePharm')
        EndTextCommandSetBlipName(b)
    end
    local tries = 0
    while Config.UseTarget and GetResourceState('rsg-target') ~= 'started' and tries < 100 do Wait(100) tries = tries + 1 end
    if #zones == 0 then registerTarget() end
    while true do
        local wait, ped = 1000, PlayerPedId()
        if not useTarget() then
            local gap = #(GetEntityCoords(ped) - d)
            if gap < 20.0 then
                wait = 0
                DrawMarker(1, d.x, d.y, d.z - 1.2, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.2, 1.2, 0.6, 56, 189, 248, 140, false, false, 2, false, nil, nil, false)
                if gap < Config.CounterDistance and not IsPedInAnyVehicle(ped, false) then
                    help(state and 'prompt_stop' or working() and 'prompt_start' or hired() and 'err_switch' or 'prompt_hire')
                    if IsControlJustPressed(0, 38) then action() end
                end
            end
        end
        Wait(wait)
    end
end)

if Config.Command then
    RegisterCommand(Config.Command, function() if state then endShift() else startShift() end end, false)
end

exports('IsOnShift', function() return state ~= nil end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    dropBag()
    clearBlips()
    removeZones()
end)
