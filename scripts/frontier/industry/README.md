# Industrial integration

Use `network.gd` as a RefCounted. It does not mutate player inventory or authorize spending. The session owns construction costs, geography, unlocks and persistence. IDs are shared positive integers. The model uses metres, radians, kilograms, seconds, kW and kWh. Field recipes use maker `field` and are executed by the session.

## Catalogue and placement

- `cards[kind]` has name, size (Vector3), cost (item counts), era (0–8), kw, category and description.
- `items[key]` has name, kg, group, fluid. `recipes[id]` has name, maker, era, inputs, outputs, seconds, kw and alternate. The IDs match the existing process book where possible. `learned[id] = true` unlocks alternate processes.
- `add(id,kind,pos,yaw,ore="")` returns true on success. Specify a seam key when placing digger or bore. Use `extractor_for(ore)` to check. Positions are world base centres. Set yaw in radians.
- `consumer(id,pos,kw,priority=0,size=Vector3.ONE,site={})` adds or updates a virtual power consumer. Supply the building record on installation to locate the power socket on the correct roof or apron. Subsequent calls can update demand alone. Read `machines[id].powered` after stepping.
- `machines[id]` has id, kind, pos, yaw, stock, recipe, progress (0–1), priority (0 first), enabled, powered, status, kw, heat, generation, charge and capacity. Use `deposit(id,item,count)` and `withdraw(id,item,count)`, returning quantity accepted. `capacity` is in cargo units. Stock excludes the active batch.
- `options(id,era=8,sandbox=false)` returns recipe IDs. `configure(id,recipe)` returns an empty string on success or an error message. Existing batch is returned to local stock or the action is rejected. `inspect(id)` returns operating data. `plan(item,count,era=8,available={},preferred={})` produces an advisory bill without spending anything.

## Connections

- `can_wire(kind,a,b,filter="",tier=1,via=[])` and `wire(id,kind,a,b,filter="",tier=1,via=[])` return an error message or an empty string. Valid types are power, belt, lift and pipe. The via points are world Vector3 values between the actual endpoints. The filter is an item key or an empty string. Tiers run 1–5. The model validates the ports and direction. The session validates the terrain.
- `link_cost(kind,a,b,tier=1,via=[])` returns a material bill, `path(kind,a,b,via=[])` returns PackedVector3Array including ends, `port(id,kind,outlet)` returns a world position.
- `links[id]` has id, kind, a, b, tier, via, path, filter, enabled, priority (0–3, equal shares by default), status, rate, cost. Raise capacity with `upgrade(id,tier)`. Reverse a cargo link with `reverse(id)`. Both return an error string or empty success.
- `unwire(id)` returns only contents in transit. `remove(id)` also unwires attached links and returns cargo and batch contents. Callers refund the original construction costs separately. Disconnect individual links first when tracking them independently.

## Simulation

- `step(dt,sunlight=1.0)` accumulates real simulation seconds. For terrain shading, pass a callable taking a world Vector3 and returning a number from 0–1 or a boolean. Alternatively supply the same number to all arrays. The external clock can pass sun position as a Vector3 via `sun_direction`.
- `forecast(id,seconds=180,solar=1.0)` returns reserve and demand estimates. `event_in()` reports seconds until the next solar event or 0 while active. `snapshot()` and `restore(data)` use native Godot Variants, preserving in-transit cargo and clock.
- `view.gd` is a Node3D. Call `setup(net)` once, then `refresh(eye)` each rendered frame. Use `ports(kind)` for selected link type or `ports("")` to hide. Colliders have integer metadata `piece_id`.

## Tuning and integration notes

- Use era 0 for First Breath. First miner and press are era 1. A single ore rig turns out one parcel every 9 s. One press consumes two ore every 18 s. A full sun starter grid needs a 4.6 kW panel for the pair plus a depot. Add more panels and a bank before loading a second line.
- Supply nominal kW to `consumer`. Per-machine `enabled` isolates loads and `commissioned` disables generation or loads until set true. Lower numerical priority wins. Fission trips at 90 °C and automatically restarts below 45 °C. Connect a powered radiator field. Active cooling uses separate coolant supply and hot return pipes.
- Cell, liner, cartridge and regulator are portable emergency items. The generating machine key is `fuel_cell`. A fluid reservoir uses `tank`, which is also a manufactured part ID. Chemical works accept all thirteen liquid and gas products for bottling. A matching unpack recipe returns the drum. Tank inlet head is 12 m, powered pumps add 72 m downstream.
- Fit unique crystals and inclusions through field operations. Their serials stay with the machine until the player uses Recover. Dismantling requires empty sockets. Each separator level adds 15% drive demand while processing a recipe with waste. The batch records only the fraction of work completed with a separator installed. On completion, credit that share of the discarded mass to the active recipe. Keep up to one parcel of residue between cycles. `net.produced` and `m.made` include the resulting output.
- Run `tools/check.sh frontier/industry_catalog frontier/industry frontier/industry_view` for focused validation. Tests use isolated game profiles. Content checks cover 244 cargo entries, 363 recipes, 45 discoveries, non-increasing process mass, era accessibility and construction prerequisites. Equipment, lines and travelling loads use the established Godot and Blender art, plus modular pipework and processing skids in `fittings.gd`.
