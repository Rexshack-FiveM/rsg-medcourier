-- The medicine courier job. The server owns all of it: it picks the customers, runs the clock, watches the car and pays.
-- The client only shows the route and the bag, and says which customer was served.
local core = exports['rsg-core']
local shifts = {}              -- [src] = the shift
local busy, startedAt = {}, {} -- cleared on logout: Enhanced reuses server IDs

local function fail(err) return { ok = false, err = err } end
local function notify(src, key, kind, icon, ...) core:Notify(src, { description = L(key, ...), type = kind, icon = icon or 'car' }) end
local function flat(a, b) return #(vector2(a.x, a.y) - vector2(b.x, b.y)) end

local function pedOf(src)
    local ped = GetPlayerPed(src)
    if ped and ped ~= 0 then return ped end
end

local function atDoor(src)
    local ped = pedOf(src)
    return ped ~= nil and GetPlayerRoutingBucket(src) == 0 and #(GetEntityCoords(ped) - Config.Pharmacy) <= Config.CounterDistance + 3.0
end

-- In police custody.
local function held(src)
    if GetResourceState('rsg-police') ~= 'started' then return false end
    local ok, yes = pcall(function() return exports['rsg-police']:IsCuffed(src) or exports['rsg-police']:IsJailed(src) end)
    return ok and yes == true
end

local function working(src)
    local job = core:GetJob(src)
    return type(job) == 'table' and job.name == Config.Job
end

-- True when the player sits at the wheel of their company car.
local function driving(src, s)
    local ped = pedOf(src)
    return ped ~= nil and DoesEntityExist(s.car) and GetPedInVehicleSeat(s.car, -1) == ped
end

local function send(src, s)
    TriggerClientEvent('rsg-medcourier:client:shift', src, {
        stage = s.stage, load = s.load, car = s.net, stops = s.stops, left = s.left, count = #s.stops, intact = math.floor(s.intact),
        clock = s.ends and math.max(0, s.ends - os.time()) or s.clock, clockTotal = s.clock, round = math.floor(s.round), done = s.done, total = s.total,
    })
end

-- Honest work: reputation through rsg-reputation when it runs. In its own thread, so the job never waits for it.
local function addReputation(src, points)
    Employment.Work(src, Config.Job, points) -- counts for the weekly job report of rsg-jobcentre
    local track = Config.Reputation and Config.Reputation.track
    if not track or (points or 0) <= 0 or GetResourceState('rsg-reputation') ~= 'started' then return end
    CreateThread(function()
        local ok, err = pcall(function() exports['rsg-reputation']:Add(src, track, points, 'job_medcourier') end)
        if not ok then print(('^1[rsg-medcourier] reputation failed: %s^0'):format(err)) end
    end)
end

---------------------------------------------------------------- a load
-- Length in metres from a place past all stops, always to the nearest one that is left, and the way back from the last to the pharmacy.
local function measure(from, stops)
    local pos, open, total = from, {}, 0.0
    for i, stop in ipairs(stops) do open[i] = Config.Customers[stop.id].at end
    while #open > 0 do
        local best, gap
        for i, at in ipairs(open) do
            local d = flat(pos, at)
            if not gap or d < gap then best, gap = i, d end
        end
        pos, total = open[best], total + gap
        table.remove(open, best)
    end
    return total, flat(pos, Config.Pharmacy)
end

local function pickStops(first, last)
    local list, stops = {}, {}
    for i, c in ipairs(Config.Customers) do list[i] = { id = i, c = c, roll = math.random() + (last[i] and 1 or 0) } end -- customers of the last load come last
    table.sort(list, function(a, b) return a.roll < b.roll end)
    local far = first and 0 or Config.FarHospitals
    local want = { [true] = Config.Stops.private, [false] = Config.Stops.hospitals }
    for _, e in ipairs(list) do
        local private = e.c.private == true
        if want[private] > 0 and (not e.c.far or far > 0) then
            want[private] = want[private] - 1
            if e.c.far then far = far - 1 end
            stops[#stops + 1] = { id = e.id, done = false }
        end
    end
    return stops
end

local function setFuel(car)
    if GetResourceState('rsg-fuel') == 'started' then exports['rsg-fuel']:SetFuel(car, Config.Car.fuel)
    else Entity(car).state:set('fuel', Config.Car.fuel, true) end
end

local function newLoad(src, s, stops, from)
    local last = {}
    for _, stop in ipairs(s.stops or {}) do last[stop.id] = true end
    s.stops = stops or pickStops(s.load == 0, last)
    local way, back = measure(from or Config.Pharmacy, s.stops)
    local C = Config.Clock
    s.clock = math.floor(C.extra + C.stop * #s.stops + way / C.speed)
    s.pay = Config.Pay.stop + Config.Pay.perKm * (way + back) / 1000 / #s.stops -- dollars for one delivery, before damage and the fare multiplier
    s.load, s.left, s.hits, s.round, s.intact, s.body = s.load + 1, #s.stops, 0, 0, 100, nil
    s.ends, s.stage, s.loadedAt = nil, 'mount', os.time()
    setFuel(s.car)
    send(src, s)
end

-- Pays what the load earned so far. A whole load is paid at once, so small amounts do not get lost in rounding.
local function settle(src, s)
    local hits, base = s.hits, s.round
    if hits <= 0 then return end
    s.hits, s.round = 0, 0 -- before paying, so nothing can be paid twice
    local all = hits == #s.stops
    local left = s.ends and math.max(0, s.ends - os.time()) or 0
    local extra = all and Config.Pay.bonus + Config.Pay.tip * math.min(1.0, left / Config.TipSeconds) or 0
    local sum = math.floor(Economy.Price('fare', base + extra))
    if sum <= 0 then return end
    if not core:AddMoney(src, Config.PayTo, sum, 'job:medcourier') then return notify(src, 'err_generic', 'error') end
    s.total = s.total + sum
    notify(src, all and 'paid_all' or 'paid', 'success', 'money', hits, sum)
    local rep = Config.Reputation
    local points = all and (rep and rep.full or 4) or hits * 2 >= #s.stops and (rep and rep.half or 2) or 0
    if points > 0 then addReputation(src, points) end
    if Config.LogRuns then
        core:Log('medcourier', 'load', { src = src, title = 'Medicine load finished', level = 'success', fields = {
            { name = 'Delivered', value = ('%d/%d'):format(hits, #s.stops) }, { name = 'Intact', value = math.floor(s.intact) .. '%' }, { name = 'Earned', value = '$' .. sum } } })
    end
end

local function finish(src, s, key, kind)
    settle(src, s)
    s.stage, s.loadedAt = 'return', os.time()
    notify(src, key, kind)
    send(src, s)
end

---------------------------------------------------------------- shifts
local function removeCar(car) if car and DoesEntityExist(car) then DeleteEntity(car) end end

-- now: the player is gone or the script stops, so nobody has to get out of the car first.
local function endShift(src, reason, now)
    local s = shifts[src]
    if not s then return false end
    shifts[src] = nil
    if not now then settle(src, s) end
    TriggerClientEvent('rsg-medcourier:client:shiftEnded', src) -- also at the character screen, where the player stays connected
    if now then
        removeCar(s.car)
    else
        notify(src, reason, reason == 'shift_ended' and 'success' or 'warn')
        if s.done > 0 then notify(src, 'shift_summary', 'info', 'money', s.done, s.total) end
        SetTimeout(6000, function() removeCar(s.car) end)
    end
    if Config.LogShift then
        core:Log('medcourier', 'shift', { src = src, title = 'Medicine courier shift ended', level = 'info', fields = {
            { name = 'Deliveries', value = tostring(s.done) }, { name = 'Earned', value = '$' .. s.total },
            { name = 'Minutes', value = tostring((os.time() - s.started) // 60) }, { name = 'End', value = reason } } })
    end
    return true
end

local function freeBay()
    local vehicles = GetAllVehicles()
    for _, bay in ipairs(Config.Bays) do
        local clear = true
        for _, v in ipairs(vehicles) do
            if GetEntityRoutingBucket(v) == 0 and #(GetEntityCoords(v) - bay.xyz) < 3.0 then clear = false break end
        end
        if clear then return bay end
    end
end

Callback.register('hire', function(src)
    if not core:GetPlayerData(src) then return fail('err_generic') end
    if not Config.OpenHiring then return fail('err_closed') end
    if core:IsDead(src) or not atDoor(src) then return fail('err_counter') end
    if held(src) then return fail('err_cuffed') end
    if core:HasJob(src, Config.Job) then return fail('err_switch') end
    if Employment.Apply(src, Config.Job) then return { ok = true } end -- rsg-jobcentre decides who gets the job
    if core:JobLimitReached(src, Config.Job) then return fail('err_limit') end
    if not core:SetJob(src, Config.Job, Config.Grade) then return fail('err_generic') end
    if Config.LogHire then core:Log('medcourier', 'hire', { src = src, title = 'Hired as a medicine courier', level = 'info' }) end
    notify(src, 'hired', 'success', 'briefcase')
    return { ok = true }
end)

local function start(src)
    if shifts[src] then return fail('err_on_shift') end
    if not core:GetPlayerData(src) or core:IsDead(src) then return fail('err_generic') end
    if not working(src) then return fail(core:HasJob(src, Config.Job) and 'err_switch' or 'err_job') end
    if held(src) then return fail('err_cuffed') end
    if not atDoor(src) then return fail('err_counter') end
    if startedAt[src] and os.time() - startedAt[src] < Config.StartCooldown then return fail('err_shift_cooldown') end
    local bay = freeBay()
    if not bay then return fail('err_bays') end
    local car = CreateVehicleServerSetter(joaat(Config.Car.model), 'automobile', bay.x, bay.y, bay.z + 0.4, bay.w)
    local tries = 0
    while (not car or car == 0 or not DoesEntityExist(car)) and tries < 40 do Wait(50) tries = tries + 1 end
    if not car or car == 0 or not DoesEntityExist(car) then return fail('err_generic') end
    -- The player may have left or changed job while the car was being made.
    if not working(src) or not atDoor(src) then removeCar(car) return fail('err_generic') end
    SetVehicleNumberPlateText(car, ('%s%04d'):format(Config.Car.plate:sub(1, 4), math.random(0, 9999)))
    SetVehicleDoorsLocked(car, 1)
    local now = os.time()
    startedAt[src] = now
    local s = { car = car, net = NetworkGetNetworkIdFromEntity(car), started = now, seen = now, load = 0, done = 0, total = 0 }
    shifts[src] = s
    newLoad(src, s)
    notify(src, 'shift_started', 'success')
    return { ok = true }
end

Callback.register('start', function(src)
    if busy[src] then return fail('err_generic') end
    busy[src] = true
    local ok, res = pcall(start, src)
    busy[src] = nil
    if not ok then print(('^1[rsg-medcourier] start failed: %s^0'):format(res)) return fail('err_generic') end
    return res
end)

Callback.register('stop', function(src)
    if not endShift(src, 'shift_ended') then return fail('err_no_shift') end
    return { ok = true }
end)

---------------------------------------------------------------- a delivery
-- n: which of the stops of this load the courier stands at.
Callback.register('deliver', function(src, load, n)
    local s = shifts[src]
    if not s or s.stage ~= 'deliver' or load ~= s.load or math.type(n) ~= 'integer' then return fail('err_generic') end
    local stop, ped, now = s.stops[n], pedOf(src), os.time()
    if not stop or stop.done or now > s.ends + 2 or not ped or core:IsDead(src) or not working(src) or GetPlayerRoutingBucket(src) ~= 0 then return fail('err_generic') end
    local spot = Config.Customers[stop.id].at
    if GetVehiclePedIsIn(ped, false) ~= 0 or #(GetEntityCoords(ped) - spot) > 6.0 then return fail('err_generic') end
    if not DoesEntityExist(s.car) or flat(GetEntityCoords(s.car), spot) > Config.CarDistance then return fail('err_car_far') end
    local dist, took = flat(s.lastPos, spot), now - s.lastAt
    if took + 1 < dist / Config.MaxSpeed then
        if GetResourceState('rsg-anticheat') == 'started' then
            exports['rsg-anticheat']:Flag(src, 'medcourier_delivery', ('%dm in %ds'):format(math.floor(dist), took), 4)
        end
        return fail('err_generic')
    end
    stop.done = true
    s.left, s.lastPos, s.lastAt = s.left - 1, spot, now
    s.hits, s.done, s.round = s.hits + 1, s.done + 1, s.round + s.pay * math.max(Config.Pay.minimum, s.intact) / 100
    if s.left == 0 then
        finish(src, s, 'all_done', 'info')
    else
        notify(src, 'delivered', 'success')
        send(src, s)
    end
    return { ok = true }
end)

---------------------------------------------------------------- once a second
-- What the car lost on its body since the last look comes off the medicine. A repair on the way does not bring it back.
local function wear(src, s)
    local body = GetVehicleBodyHealth(s.car)
    if s.body and body < s.body then
        local before = math.floor(s.intact)
        s.intact = math.max(0, s.intact - (s.body - body) / 10 * Config.Fragile)
        if math.floor(s.intact) ~= before then send(src, s) end
    end
    s.body = body
end

local function tick(src, s, now)
    if not working(src) then return endShift(src, 'end_job') end
    if core:IsDead(src) then return endShift(src, 'end_dead') end
    if not DoesEntityExist(s.car) then return endShift(src, 'end_car') end
    local onCar = driving(src, s)
    if onCar then s.seen, s.driven = now, true end
    -- Its health is only trusted once somebody's game has reported it, so not before the first drive.
    if s.driven and GetVehicleEngineHealth(s.car) <= 0 then return endShift(src, 'end_car') end
    if now - s.seen > Config.IdleSeconds then return endShift(src, 'end_idle') end
    if now - s.loadedAt > Config.RunTimeout then return endShift(src, 'end_timeout') end

    if s.stage == 'mount' then
        if onCar then
            s.stage, s.ends, s.lastPos, s.lastAt = 'deliver', now + s.clock, GetEntityCoords(s.car), now
            send(src, s)
        end
    elseif s.stage == 'deliver' then
        wear(src, s)
        if s.intact <= 0 then finish(src, s, 'destroyed', 'error')
        elseif now > s.ends + 2 then finish(src, s, 'time_up', 'warn') end -- the last handover may still be on its way
    elseif s.stage == 'return' and onCar and GetEntitySpeed(s.car) < 1.0 and #(GetEntityCoords(s.car) - Config.Pharmacy) <= Config.ReturnRadius then
        TriggerClientEvent('rsg-medcourier:client:service', src, s.net)
        newLoad(src, s)
        notify(src, 'loaded', 'success')
    end
end

if Config.TestCommand then
    RegisterCommand(Config.TestCommand, function(src, args)
        if src == 0 then return print('Use this command in game.') end
        if not IsPlayerAceAllowed(src, Config.Ace) then return notify(src, 'err_access', 'error') end
        local s = shifts[src]
        if not s then return notify(src, 'err_no_shift', 'error') end
        local n = math.tointeger(tonumber(args[1]))
        if not n or not Config.Customers[n] then return notify(src, 'usage', 'info', 'info', Config.TestCommand, #Config.Customers) end
        newLoad(src, s, { { id = n, done = false } }, GetEntityCoords(s.car)) -- a load that is broken off pays nothing
        core:Log('medcourier', 'test', { src = src, title = 'Medicine load given by staff', level = 'admin', fields = { { name = 'Customer', value = Config.Customers[n].name } } })
    end, false)
end

CreateThread(function()
    while true do
        Wait(1000)
        local now, list = os.time(), {}
        for src in pairs(shifts) do list[#list + 1] = src end -- a shift can end inside tick
        for _, src in ipairs(list) do
            if shifts[src] then
                local ok, err = pcall(tick, src, shifts[src], now)
                if not ok then print(('^1[rsg-medcourier] %s^0'):format(err)) end
            end
        end
    end
end)

AddEventHandler('rsg-core:server:jobChanged', function(src, job)
    if shifts[src] and (not job or job.name ~= Config.Job) then endShift(src, 'end_job') end
end)

local function gone(src)
    endShift(src, 'logout', true)
    busy[src], startedAt[src] = nil, nil
end
AddEventHandler('rsg-core:server:playerUnloaded', gone)
AddEventHandler('playerDropped', function() gone(source) end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, s in pairs(shifts) do removeCar(s.car) end
end)

exports('IsOnShift', function(src) return shifts[tonumber(src)] ~= nil end)
exports('GetCouriers', function()
    local out = {}
    for src in pairs(shifts) do out[#out + 1] = src end
    return out
end)
