Config = {}

Config.Job = 'medcourier'  -- job name in rsg-core Config.Jobs
Config.Grade = 0           -- grade a new courier gets
Config.OpenHiring = true   -- anyone may sign up at the pharmacy; false: only staff or a boss can give the job

Config.CounterDistance = 3.0 -- metres from the pharmacy door to sign up and start or end a shift
Config.UseTarget = true      -- rsg-target at the door; without it a marker and the E key are used
Config.Command = 'medshift'  -- starts a shift at the pharmacy, ends it anywhere (false for none)
Config.TestCommand = 'medrun' -- staff (Config.Ace), on a shift: /medrun <1-17> makes that the only delivery left (false for none)
Config.Ace = 'rsg.admin'
Config.Blip = { sprite = 51, colour = 3, scale = 0.8 } -- pharmacy blip (false for none)

-- colour: primary, secondary, pearl and wheels, as in the game. plate: up to 4 letters, a number is added. Refuelled with every new load
Config.Car = { model = 'sentinel5', plate = 'PHRM', fuel = 100, colour = { 112, 67, 0, 156 } }

-- A load: this many hospitals and private customers.
Config.Stops = { hospitals = 3, private = 1 }
Config.FarHospitals = 1      -- at most this many of the hospitals outside the city in a load. The first load of a shift has none

-- The clock starts when the courier gets in the car: extra seconds, seconds for every delivery, and the way (straight lines, always to the
-- nearest delivery) at this speed in metres per second.
Config.Clock = { extra = 45, stop = 20, speed = 11.0 }

Config.Fragile = 1.25        -- percent of the medicine that breaks for every percent of damage to the car's body

-- Pay in dollars. rsg-economy's fare multiplier is applied on top of all of it.
-- The whole load is measured (straight lines, and back to the pharmacy) and divided evenly over its deliveries.
Config.Pay = {
    stop = 13,               -- every delivery
    perKm = 13,              -- for every kilometre of the load
    minimum = 30,            -- damaged medicine still pays this percent
    bonus = 25,              -- everything delivered in time
    tip = 25,                -- extra with everything delivered and TipSeconds or more left; less time gives a smaller part of it
}
Config.TipSeconds = 120
Config.PayTo = 'cash'        -- 'cash' or 'bank'

-- Reputation for honest work (needs rsg-reputation; its daily limits apply). false for none; 0 switches one part off.
Config.Reputation = {
    track = 'citizen',
    half = 2,                -- a load with at least half of it delivered
    full = 4,                -- a load with everything delivered (instead of half)
}

Config.CarryModel = 'prop_med_bag_01b' -- in the courier's hand near a customer; skipped when the game does not have it
Config.CarryDistance = 40.0  -- on foot this close to a customer, the courier carries the bag
Config.CarDistance = 120.0   -- the car must be this close to the customer
Config.ReturnRadius = 30.0   -- stop the car this close to the pharmacy door for the next load

Config.RunTimeout = 2400     -- seconds for one load and the way back before the shift ends
Config.IdleSeconds = 300     -- out of the car this long: the shift ends
Config.StartCooldown = 60    -- seconds between the start of two shifts
Config.MaxSpeed = 75.0       -- m/s; a delivery faster than this allows is refused and reported to rsg-anticheat

Config.PanelPosition = 'right' -- the on-screen panel: 'right', 'left', 'top-left' or 'top'

-- Discord log (rsg-core webhook channel "medcourier").
Config.LogHire = true
Config.LogShift = true   -- one entry when a shift ends: deliveries and earnings
Config.LogRuns = false   -- one entry for every finished load
