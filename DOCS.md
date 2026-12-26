# rsg-medcourier documentation

> **For FiveM for GTA V Enhanced only.** Not tested on a live server.

## Overview
Timed medicine deliveries for QuickiePharm. The server makes the car, picks the customers, runs the clock, watches the damage and pays. The client shows the route, the bag and the panel, and says which customer was served.

## Requirements
rsg-core 2.23.0 or newer (job and Discord channel `medcourier`). Optional: rsg-target (without it a marker and the E key are used), rsg-fuel, rsg-economy, rsg-reputation, rsg-jobcentre, rsg-police, rsg-anticheat.

## A shift
| Stage | What happens |
|---|---|
| `mount` | The car is loaded. The clock starts when the courier gets in |
| `deliver` | The customers can be served in any order, on foot, with the car within `CarDistance` |
| `return` | Everything is delivered, the time is up or the medicine is destroyed. The load is paid, and stopping within `ReturnRadius` of the pharmacy loads the car again, repairs it and fills the tank |

A shift ends when the courier ends it, changes job, is knocked out, loses the car, is out of it for `IdleSeconds` or needs longer than `RunTimeout`. What was delivered so far is paid then, except after a logout: that load pays nothing. The car is removed 6 seconds later (at once on logout).

## Customers
Seven hospitals and ten private customers. A load has `Stops.hospitals` (3) and `Stops.private` (1). At most `FarHospitals` (1) of the hospitals outside the city is in a load, and the first load of a shift has none. Customers of the last load come up again only when there are no others.

## The clock
`Clock.extra` (45) seconds, `Clock.stop` (20) for every delivery, and the way (straight lines, always to the nearest customer) at `Clock.speed` (11) metres a second. When the time is up, the deliveries that are left are lost.

## Damage
What the body of the car loses breaks medicine, times `Fragile`: with 1.25, 8% body damage costs 10%. It counts for the deliveries that are still to come. A repair on the way does not bring it back. At 0% the load is destroyed and the courier has to go back.

## Pay
- The whole load is measured (straight lines, and back to the pharmacy). Every delivery pays `Pay.stop` ($13) plus an equal part of `Pay.perKm` ($13) for that distance, times the percentage intact (never below `Pay.minimum`, 30%).
- Everything delivered: `Pay.bonus` ($25) and a tip of up to `Pay.tip` ($25), full with `TipSeconds` left on the clock.
- rsg-economy's fare multiplier is applied to all of it. Ledger reason: `job:medcourier`, one payment for the whole load.
- In a simulation of the server code a full load paid about $290 on average, and an hour about $870 to $1,020 at a steady 13 to 15 m/s in a straight line, before mistakes. The wage per payday is set in rsg-economy `Config.Payroll.Wages.medcourier`.

## Reputation
Needs rsg-reputation (optional). The points go to its Citizen track: 2 for a load with at least half of it delivered, 4 with all of it. Change them in `Config.Reputation`, or set it to `false` for none.

## Configuration
`shared/config.lua`:
| Option | Purpose |
|---|---|
| `Job`, `Grade`, `OpenHiring` | Job name in rsg-core, grade for new couriers, and whether anyone may sign up |
| `CounterDistance`, `UseTarget`, `Command`, `Blip` | The pharmacy door, rsg-target, shift command and map icon |
| `TestCommand`, `Ace` | Staff command and the permission for it |
| `Car` | Model, plate letters, fuel and colours |
| `Stops`, `FarHospitals` | What is in a load |
| `Clock` | Time for a load (see above) |
| `Fragile` | How easily the medicine breaks |
| `Pay`, `TipSeconds`, `PayTo` | Pay (see above) and the account it goes to |
| `Reputation` | Reputation points (see above) |
| `CarryModel`, `CarryDistance`, `CarDistance` | The bag, and how close the car has to be |
| `ReturnRadius`, `RunTimeout`, `IdleSeconds`, `StartCooldown` | Where new medicine is loaded, and timers in seconds |
| `MaxSpeed` | Fastest believable speed between two deliveries in m/s |
| `PanelPosition` | `right`, `left`, `top-left` or `top` |
| `LogHire`, `LogShift`, `LogRuns` | Discord log switches |

`shared/locations.lua`: the pharmacy, the places where the car appears, and the customers. Do not change it while somebody is on a shift.

## Commands
- `/medshift`: starts a shift at the pharmacy, ends it anywhere.
- `/medrun <1-17>` (staff, `rsg.admin`, on a shift): makes that customer the only delivery, with a new clock. The load before it pays nothing.

## Exports
Server: `IsOnShift(src)`, `GetCouriers()` (list of server ids). Client: `IsOnShift()`.

## Database
None. A shift is not kept after a restart.

## Security
- The server makes the car and reads its position and damage itself. For a delivery it checks the courier's position, that they are on foot, where the car is, the clock, job and being alive.
- A delivery that was reached faster than `MaxSpeed` is refused and reported to rsg-anticheat (`medcourier_delivery`).
- A delivery is marked as done before it counts, and the pay of a load is cleared before it is paid.

## Check in game
- The pharmacy door and the three places where the car appears.
- The 17 markers: can they be reached on foot, and is there a place to park within 120 metres? `/medrun 1` to `/medrun 17` go through them.
- How the bag sits in the hand (`CarryModel`; when the game does not have it, nothing is carried).
- Whether the clock is tight but fair, above all for The Bay Care Center in Paleto Bay.
- Whether the damage feels fair.

## Discord log
Uses the shared webhook system of rsg-core, channel `medcourier`. Set `set rsg_webhook_medcourier "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Events: `hire`, `shift`, `load`, `test`. Use `/webhooktest medcourier` to check it.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store
