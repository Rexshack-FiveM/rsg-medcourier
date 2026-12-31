# rsg-medcourier

> **For FiveM for GTA V Enhanced only.** Not tested on a live server.

A medicine courier job. Players bring medicine from **QuickiePharm** in Rockford Hills to hospitals and private customers against the clock, in a company Sentinel GTS. The pharmacy, the car and its colours, and all 17 customers are the ones the game uses for its own medicine deliveries.

1. Go to **QuickiePharm** (pharmacy icon on the map) and sign up. This makes medicine courier your working job; switch between jobs with `/jobs`.
2. Choose **Start shift** at the door. The company car appears with four deliveries: three hospitals and one private customer.
3. The clock starts when you get in. Deliver in any order; the route goes to the nearest customer.
4. Park near the customer, walk to the marker with the medicine bag and press **E**.
5. The load is paid when everything is delivered or the time is up. Drive back to the pharmacy for the next one.
6. End the shift at the door, or anywhere with `/medshift`.

Crashes break medicine and lower the pay. Everything delivered in time earns a bonus, and a tip when there is time left.

## Install
1. Requires rsg-core 2.23.0 or newer (it adds the job and the Discord channel). Add `ensure rsg-medcourier` to server.cfg after rsg-core.
2. Used when they run: rsg-target, rsg-fuel, rsg-economy 1.7.3, rsg-reputation 1.3.6, rsg-jobcentre 1.3.0, rsg-police, rsg-anticheat.
3. No database tables and nothing to import.
4. The Sentinel GTS came with the Money Fronts update, so the server needs a game build that has it. On an older one, choose another car in `Config.Car.model`.

Settings: `shared/config.lua` (pay, clock, damage) and `shared/locations.lua` (pharmacy, bays and customers). Language: `setr rsg_locale "en"` (en, de, el, es, fr, ja, nl, pl, pt-br, ro).

See DOCS.md for details.

## Discord log
Uses the shared webhook system of rsg-core, channel `medcourier`. Set `set rsg_webhook_medcourier "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Logged: new couriers (`Config.LogHire`), the end of every shift with deliveries and earnings (`Config.LogShift`), the staff command and, off by default, every finished load (`Config.LogRuns`).

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
