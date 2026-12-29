# Open issues and verification gaps

## South Pole 2.2 • candidate review

| Area | Observed issue | Verification |
|---|---|---|
| Current work | A previous receipt covered the new task and masked partial deliveries. On a narrow screen, the rover bill and the spaceport radius could be cut short. | Run `mission_orders` through the last order at both text sizes. Check the list for every component and confirm the 110 m service radius on the spaceport row. |
| Shift timing | Advancing time could send the crew to refuge before a timely delivery. | Compare ordinary and accelerated clocks on a proven home near the supply boundary. A late delivery must still interrupt work. |
| Heat exchange | A radiator waiting for its first recipe ignored water requested by the second. | In `thermal_plant`, swap the priorities and confirm the same water can circulate twice. |
| Machine readings | A full press could ask for iron. A warm cryoplant could report idle time while waiting for hydrogen. | Inspect the minute history in `industry_automation` and compare the status with the material that can actually enter. |
| First workshop | A working press could suggest making aluminium in the very furnace under construction. A cable could also call for an unbuilt Precision cell. | Compare the bill with and without enough bars, the same parts due elsewhere, locally available processes and a deliberate method override in `forecast_parts`. |
| Forecast | At small sizes, Forecast opened the equipment view without a graph or a sunlight estimate. | Use both power rows, step the timeline and switch back to the network. Check range and view separately at 100% and 125% with a shaded solar circuit. |
| Native diagnostics | A second quicksave could be mistaken for the requested postflight save. Craft with no work due could be missed. | The test driver records the latest timestamp before pressing F5. Keep flight handover and free play as distinct captures. Check the actual archived colony after a cold launch. |
| First circuit | A linked cabin in shadow still suggested connecting the same wire. The ramp pin could report arrival from behind a rail. | Check Orders and Life support against the circuit forecast, including zero light and a discharged bank. Check that the ramp bearing persists until the approach is usable. |
| Instrumented benchmark | At 960 × 540 the benchmark strip could overlap the construction objective. | `profiling/record` checks the strip against scaled visor bounds. Compare a Low construction capture with High. |
| Valve survey | A fresh Craft scan looked unanswered when a player faced the valve. Captions could also cover the only spare space. | The new contact appears beside the instruments, or just above the coupling control during a long transmission. The map pin stays separate. Check `exposure_ui` at compact size. |
| Pressure review | Taking down an upper wall could expose a breathable hall to vacuum without warning. Dismantling a standalone air plant could also waste its reserve. | `pressure_access` compares the current hull with the proposed opening and accounts for each affected volume once. Check Service, Undo, groups, an occupied room, a dry shell and a changing charge. |
| Building in stages | Paying a conveyor before its neighbouring machines could put the belt through an unfinished depot. | Check paid endpoints, a named service and the deferred depot in `staged_plans`. Only that plan’s remaining footprints guide the route. |
| Site drawings | Save outline rejected an oxygen station on an unoccupied shallow lens. | Check paid placement, reloading, double submission and an early paired station and Hearth hose in `staged_plans`. An industrial seam is still invalid. |
| Starting a water line | An operator tried to start a hose from inside the cabin. The active tool hid the door action. | The visor shows the mapped control to stow the hose and distinguishes the exterior station outlet from the Hearth inlet. Check `oxygen_orders`. |
| Expanded homes | A full 6 kW battery on a 7.42 kW proof circuit kept asking for more charge. | Compare the test load with enabled bank output, energy and line limits. `oxygen_plant` exercises a flat bank, an undersized bank and a disabled second bank. |
| Specialist arrivals | An active watch could have time left with no sealed kit for Sam or Noor. The crew objective repeated already-completed room requirements. | `district_watch` compares actual admission, kit planning and the correct supply rack. A stopped watch links to the affected home. |
| Recovery recipes | A nearby purifier could prompt new settlers to find spent kits before admitting their first specialist. | `forecast_parts` checks automatic source selection with shared returns and explicit method overrides. |
| Supply feedback | A new operator dismantled a working ice probe because zero flow during the first melt looked like the wrong terrain. | The valve, station and cargo sheet now identify the tapped ice. A countdown shows the melt and a separate message covers water in transit. Recheck in a fresh unaided campaign. |
| Craft receipts | An unacknowledged batch appeared to grant materials when the operator reopened Craft later. | The last receipt now states its age. The elapsed-time, input and stock checks are in `craft_bench_layout` and `craft_tick`. |
| Valve and approach | The hatch could offer to open while the visitor stood behind a rail. The arrival receipt could also imply the suit was refilling in a dry cabin. | The closed and open hatch both direct side approaches to the ramp. The suit distinguishes local battery charging, dry storage, unavailable compression and a working dock. Check `hab_pressure`, `hearth_entry` and `district_watch`. |
| Migration clock | Proving a home and quitting before a save cleared migration protection in earlier unproven copies. | Only active time is now charged to that expedition. `survival` covers the original slot, a partly spent conversion, the proven copy and genuine expiry. |
| Saved coupling | Reloading a connected suit dropped its hose before the next transfer. At zero air this could end the expedition. | `oxygen_orders` saves at the last tenth of a second, cold loads and checks the first dispatch. `survival` rejects a remote, disabled or invalid valve and accepts older saves without a connection. |
| Diagnosis | The first seal and subsequent respawn proof shared an ambiguous timer. A blocked district site offered reassignment without a remedy. | Orders separates the seal from generation and battery tests. Sites now explains blocked output, local air loss and shelter. Recheck both text sizes. |
| Foundations | The shipment stayed at zero after a working line filled the depot. The tile row repeated the shipped count even with eight in the pack. | Orders distinguishes carried parts, desk stock and shipped goods. The receipt still requires confirmation. Check `transactions` and the fresh pilot’s first handover. |
| Flight clearance | A water shutoff could leave a crewed flight cleared for one tick. A missing Recovery cot could prompt the player to wait for a fourth specialist. | Launch checks the live roster and reports the actual missing room or utility. The final pad review warns when a crew rack will run out before departure. Run `port` and `flight_checklist`. |
| New district | Posting a first resident before assigning any equipment could invalidate saves and omit kit consumption. | Register the watch at acceptance. Save before takeoff, during transit and on arrival, then check the first occupied second in `district_watch`. |
| Production | An outbound belt stole mineral fines from a purifier, jacket water competed with queued jobs and an unpowered drive used radiator capacity. | `thermal_plant` checks the two-way belt, two successive electrolysis orders and a working cryoplant alongside six shed drives. |
| Inventory | Unloading by hand could consume depot space reserved for a loaded vehicle. | `freight_policy` puts five booked parts and one belt parcel into the same six-slot intake. The same reservation informs the preview and final transfer. |
| Measurements | A press could score a trial using residue saved before it started. | Compare empty and preloaded presses in `industry_automation`. Keep actual pieces in the tray and account for stored mass across the measurement boundary. |
| Water proof | A continuously working shared purifier could fail the pressure test between batches when placed before Hearth. | `oxygen_plant` runs both installation orders with a priority hose and two spill tanks. |
| Reconnection | Copying a fitted machine could leave a filtered line without its port. | The design preserves jacket and tray switches independently from stock and stored heat. Check paid, repeated, disabled and legacy layouts in `staged_plans`. |
| Load boundaries | A shuttle passenger briefly reappeared on deck, and a delayed instrument reply could disappear on reload. | The district and investigation checks restore a departing passenger, remaining flight time and one pending echo without a simulation tick. |
| Benchmark | The former third-flight fixture predates the crew rack and utility test. | A refitted benchmark colony qualifies on the live simulation before capture. Run `benchmark_reference` and a packaged smoke test. |
| Hardware | Software rendering on Linux cannot establish frame pacing on the target PC, native Windows behaviour or physical controller feel. | Verify the native builds on the relevant hardware. |

Older entries below refer to earlier revisions. In particular, 2.2 adds the choice of an oxygen station or Hearth and requires an automatic utility test for recovery.

## South Pole 2.1

| Area | Observed behaviour | Verification still needed |
|---|---|---|
| Save continuity | The first movement after a reload could cross the inner hatch without credit. A survey could also lose the route back to its bill. Both failures have focused save and reload regressions in `continuity_extra`. | Recheck independent progression and free play on a frozen candidate. |
| Crew expansion | The scripted quarters check expected Air reserve exactly one row below Atmosphere. The work order and shift controls can appear between them. The script now uses the visible control and checks its cartridge action. | Replay the previously failed chapter and the research wing when campaign runs resume. |
| First Breath | The chamber handed off to the cabin at exactly five metres while the order waited for a point beyond it. The entry check now shares the cabin boundary. | Retain both directional approaches in the district sweep. |
| Finding ingredients | A pilot tried to select a mineral from the Hearth bill and saw only tracking. Another trip through Craft stalled on the previous recipe. | Repeat the opening blind with the new scan buttons and recipe selector. |
| Compact instruments | Earlier captures clipped kit guidance, crowded the forecast and left small scroll controls. | Review rendered controls at both UI scales on Low and High, including the smallest supported window. |
| Campaign | A developmental run reached Heavy Industry. Scripted replay and restored chapters do not prove independent progression. | Verify a fresh continuous keyboard and mouse campaign, the departure and a free play reload. |

## Expansion 2.0

| ID | Observation | Next check |
|---|---|---|
| F01 | Fixed the ramp prompt opening the inspection menu outside lock range. The replay now walks through both doors. | Revisit after building a second module |
| F02 | A full placement mesh masked the entrance. Replaced with a translucent projection and relit the cabin. | Verify placement, gauges and interior at multiple resolutions |
| F03 | Fixed the indoor glove and both sets of boots. Verified a Low lock round trip, plus the indoor outfit at High. | Check physical lighting and reflections on target hardware |
| F04 | The automated opening remains faster than the first-time target. Collecting, crafting and fitting the air system takes about three minutes on a rehearsed route. | Compare ordinary exploration and menu time before adding any extra work |
| F05 | The benchmark, field guide and long campaign replay now describe Expansion 2.0. The archive remains labelled. | Compare both native builds on their target systems |
| F06 | A continuous ordinary campaign reached departure with an operating network and rail freight, using player inputs and 127 matching save handoffs. | Independent exploration remains separate. A scripted run does not measure first-time pacing |
| F07 | A partly raised first stair and low power leads blocked EVA. Adjusted stair feet to meet the terrain and routed leads overhead. | Replayed the walk, climb and descent with a working lift |
| F08 | Hovering moved menu focus while crossing the list. Crafting temporarily released pack mass and could displace output. | Click selection and reserved mass now have graphical and headless checks |
| F09 | Grouped salvage and undo now check the entire selection before changing stock. | Recheck after adding occupied hall layouts |
| F10 | Crew now call, board, ride and leave pressure lifts on their way to work. Fixtures cover return routes, shared calls, power loss and a removed landing. | Revisit when the first ordinary campaign recruits an upstairs specialist |
| F11 | Service platforms orient to the first assigned route. | Check clearance at multi-route junctions |
| F12 | A loaded campaign briefly showed the opening objective. The first frame now uses the restored era. | Continue checking after later era transitions |
| F13 | A precision cell stalled at 79.5% behind a ridge. The power readout only warned about particle storms. | Replayed the stalled save, forecast the terrain opening and completed the same part with one emergency cell |
| F14 | Compatibility rendering made mineral deposits almost black in shade. | Matched procedural colour handling and inspected the B18 in shadow and eight sunlit deposits on Low |
| F15 | Existing wire could put a combined mesh order ahead of wire drawing on the same press. | Ordered the dependencies after grouping runs and tested the complete rover with and without initial stock |
| F16 | A survey could return an industrial seam directly under an installed miner. | A fresh scan now omits the covered seam. The installation remains visible on the map |
| F17 | Choosing a filtered recipe left the recipe page open. | The station replay covers applying a replacement recipe, confirming outstanding orders and returning to the parent console |
| F18 | After a cockpit load the chase camera interpolated from the world origin. A moving switch put the camera 120.91 m away. | Reinitialised the anchor on restore and every cut. Repeated the moving switch at 12.0 m, quickloaded in motion, then switched both ways using controller events |
| F19 | A closed door showed the crossing prompt when the pilot stood against it. A rock blocked the ramp on a reloaded save. | Walked to the reloaded ramp on Low, pressed against the hatch, cycled both doors and reached breathable air |
| F20 | Throttle time alone determined pack usage. Braking returned no energy and a parked rover could drain a disabled bank. | Measured work at loaded tyres, tested regenerative braking and verified the shared discharge limit and grid priority |
| F21 | The parts planner overlooked goods already in a machine. | The estimate includes local buffers and live incoming parcels. The building ledger excludes both |
| F22 | An overloaded 6 kW bank showed zero seconds left while holding 0.93 kWh. | The forecast now reports stored energy and discharge limits when loads are shed |
| F23 | A stopped Kestrel could not identify an obstructing boulder. Editing the ground could remove every rock in a sector. | The road replay checks a sustained stop, a cancelled cut, fragments, reload and driving through the opening. Ground edits check individual rocks |
| F24 | Loading basalt for later furnace orders failed until the active process changed. | Manual delivery and Store queued inputs now cover the whole queue. Tested through controller and direct transfer |
| F25 | A completed fastener job held the last plate needed by the motor workshop. | Idle ordered machines release unneeded dispatch stock. Replayed the stalled colony into Water and Air |
| F26 | Continuous ore intake could monopolise the mixed depot. | Per-item limits preserve inbound cargo, resume automatically below the cap and survive blueprint copying |
| F27 | A projection using gross demand would drain cells even for disconnected loads. | The forecast simulates the priority and wire rules on a copy. A standalone Hearth reports its own reserve |
| F28 | Aiming down at Meridian Ridge and Tycho Scar could place Hearth over the engineer. | Default projection now allows for the ramp. Locking and building on the second site passed in all five districts |
| F29 | Rebuilding a pressurised H01 could regenerate the battery and a spent cartridge. | Normal campaign repairs preserve nearby residual charge and require 300 recoverable units to return a cartridge. Retest in a branched atmosphere |
| F30 | The suit timer ignored the upgraded scrubber and showed no walking estimate. | Equipment now reports time to an entrance with working air. Estimates use direct distance, with no pathfinding around cliffs or excavations |
| F31 | The 1.25 km ice waypoint disappeared on boarding Kestrel. | Both views now show the target and range. Confirmed by the pilot after a reload near the seam |
| F32 | The same route stranded a rover on a large boulder with two marginal wheel contacts and no warning. | Detect the load on the tyres and warn. The pilot and the input replay both recovered from the original save. Reverse and a mid-stroke reload passed |
| F33 | A second storey could pull a new deck up to a distant wall cap and leave its feet clear of the ground. | Require edge overlap before inheriting that height. Verified a two-storey design selected from the upper storey down, 16 m from the source |
| F34 | The private Hearth cabin looked like crew housing. Facilities could also qualify at disconnected outposts. | Programme has a Crew tab with a combined parts order and service status. Require a walkable route from one H01. Verified a blocked aisle and a second outpost |
| F35 | Reloading a staffed home displayed a false outage until the first grid step. | Restore the state of each circuit from its supplies. The fixture checks a live home and a separate outage without advancing time |
| F36 | An annex could consume all the gas needed to cycle the lock from outside. | Protect 18 units for entry. Unpowered egress still works. Replayed construction and entry with the remaining gas in a normal campaign |
| F37 | After installing another empty bank in shadow the forecast still advised adding a bank. | Compare usable output with a charged replay of the local circuit. Direct the player to the empty bank, low-priority loads or a limiting cable |
| F38 | A wired H01 had a pole extending down through the aisle. | Moved the fitting above the ceiling. Replayed the two-cable home and measured the mounted height after reload. |
| F39 | An oxygen pipe passed through installed equipment. | Offer a priced detour and preserve goods on the line. Replayed the obstructed network. |
| F40 | Kestrel looked empty with 33 kg of ice aboard. | Added a load gauge and lower deck loads. Verified empty, small and mixed loads on Low and High. |
| F41 | A kit at the Tern exchange could look missing. | Show actual eligible stock at the origin and offer to pin it. Tested local and remote supply. |
| F42 | A stalled winding blocked the order for its own coils. | Added queue reordering, then replayed the pilot's order with a save between cycles. |
| F43 | A straight bearing back from the mine sent the driver across steep ground. | Follow either direction of a recorded drive. Check long trips and multi-route interchanges. |
| F44 | The delivery counter looked empty with a complete order in the pack. | Split available and sent quantities. Tested the same order at the mine and the depot. |
| F45 | Kestrel could roll past 100° on a turn across a boulder between ground probes. | Added a swept obstacle check, a bank indicator and high-range brake hold. Verified low range, reverse, manual braking and a loaded return. Check unfamiliar slopes on the next pilot run. |
| F46 | A single accelerated drive crashed in the Godot mixer while copying playback routing. | Continuous tracks now change gain on their own mixer buses. Stress and driving repeats passed. The original fault was intermittent. Continue watching long replays. |
| F47 | The pilot found three identical miners in Settlements, all claiming one parcel per nine seconds. | Show the actual mineral, installed extraction speed, batches, stock and live status. Search by mineral and pin a named return. Confirmed ilmenite takes 22 s per parcel in the pilot's colony. |
| F48 | High-range assist repeatedly halted at the shoulders of low rocks, including on the survey lap. | Clip actual collision hulls to the tyre paths and crawl over lower edges. Preserve a brake hold for tall faces. Replayed the survey and pilot's drive. Watch lateral roll on side slopes. |
| F49 | On a 1.55 m stone, Kestrel kept asking for jacks already at full travel. | Identify the supporting stone from actual contact. While parked, connect the suit cutter through the raised jack and confirm the cut. Replayed through reload, verified the cost and drove away. |
| F50 | The pilot's two 6 kW banks were 15 W short of starting a 12 kW borer. A cancelled start showed zero line loss. | Report the attempted delivery gap separately from losses under load. Offer a lower drive speed. On Low the saved borer started at 90%, resumed mid-cycle and mined nickel. |
| F51 | The scanner could send the engineer nearly 5 km away even with 128 iron stored by an operating mine. | Keep survey returns geological and show a separate stock locator. Tested the nearest source, a remote pin and local collection. |
| F52 | A string mineral ID compared with an integer case or building ID interrupted drawing and could abort a refund partway through demolition. | Use type-safe comparisons across the visor, mining, lock, pickup and salvage paths. Replayed dismantling a connected borer with its seam pinned and checked the full return after reload. Already lost parts require the earlier save. |
| F53 | A new furniture footprint could overlap a resident. Blocking that placement alone left the operator waiting while a long work routine continued. | Recheck the footprint before spending and let a steady projection prompt the specialist to walk to nearby free floor. The Low replay moved the lab bench and verified a return to work. A fully obstructed floor still requires another layout. |
| F54 | A late separator installation could recover an entire batch. Power and heat stayed unchanged. | Charge only for processed material, meter 15% extra drive demand per active level, preserve earned residue across a reload and bypass zero-waste operations. Half-cycle tests and a Low four-cycle order pass. |
| F55 | The stock finder replay crossed Kestrel's parking bay. One clean run walked into the loaded vehicle. | Approach through the south aisle. The same Low checkpoint now passes all 46 checks. |
| F56 | The earlier rover repeatedly stopped for small rocks on the 7.48 km eastern traverse. The revised contacts let a loaded rover drive the full route both ways at Low. | Slow down for banked turns. The pilot overturned at 8.8 m/s on a cross slope, then cleared the same bend at 5.2 m/s. Keep testing approaches from other districts. |
| F57 | After loading a 2,000-machine colony the solar warning check computed 2,993 terrain rays in one frame. Advance forecasts now use a four-ray background budget. Real supply and the 184 s warning still resolve immediately. The same interval now traces 149 rays. | Profile the remaining 340 ms electrical dispatch, district entry and exterior draw calls. Retest on the target PC. |
| F58 | The pilot brought back just enough zircon for the current shipment and had to cross 7.5 km again for another unit. The miner and Programme now compare standard requirements across eras. | The Low player test priced two zircon for successive orders, checked the spaceport and pulsed for a real deposit. Recheck at a deep borer. |
| F59 | The pilot raised the heavy-industry peak with an isolated row of four Sundials serving no equipment. A cryoplant now qualifies on its own grid over 120 consecutive dispatches. | Verified half-second interruption, cold load, separate grid, idle equipment and load shedding. Recheck on the flight hardware route. |
| F60 | A tracked order suggested making two frames that were sitting in a case 5 m away. The planner now counts cases within reach. Machine queues link directly to the missing part's storage locations, production methods and seam scanner. | Check transfers at the industrial site with long queues. Nearby cases still need collection before building. |
| F61 | A shaded 23-panel field prompted the engineer to add another 75 kW. The trial now distinguishes temporary shade, solar disruption and scheduled receiver passes from a real shortfall in installed capacity. | Confirmed at the pilot's cryoplant on Low. Keep measuring actual power throughout the test. |
| F62 | A borer drawing 10.92 kW started on two banks, then tripped from heat. The drive table now estimates sustained temperatures at all five settings. Workshop times and costs use actual drive speed and fitted upgrades. | Verified the 75% batch and 90% warning at Northglass. The forecast assumes other loads stay steady. |
| F63 | A flickering home grid stopped the same distant batch eleven times. The shift clock now reports the first cut and groups repeats for that load. The player can restore interruptions at any time. | Verified one interruption on the same Low save and full local alerts on the habitat fixture. Reloading a save also restores all alerts. |
| F64 | A belt over a dip formed a 1.34 m barrier between Kestrel and the depot. The suit now braces against the actual upper guide up to 1.50 m. | Verified the loaded return, a saved push, a 1.70 m span and ordinary ballistic jumps. |
| F65 | A separator set to argon refused its future zirconia output belt. Connections now follow installed equipment and production still follows the active recipe. | Verified the gas pipe and solids route on the same column, including a reload and a delivered order. |
| F66 | A tank containing leftover fluid had no direct way to change product. Local cargo access now previews a partial or full drain and checks stock again on confirmation. | Verified the loss preview on Low, including stale confirmations and a different gas after draining. |
| F67 | Watching a launch froze the factory. Live flights now advance the simulation and keep the operator safe while movement is locked. | The Low pad test verified production during the countdown and an unchanged ledger during replay. Check an unskipped campaign departure. |
| F68 | A depot with unused space refused ice without explaining the intake cap. The transfer screen now distinguishes restricted material from a full depot and proposes room for this load. | Tested an inbound parcel, a partial fit, a full hold and an extra 110 kg of ice on the standard route. |
| F69 | Aiming through the open hall and apron missed every support and offered no interaction. The bay now accepts inspection and power connectors within sight. | Reproduced at the pilot’s hall. Verified both open fronts, facing away, a shorter sight line and clearance above the roof. |
| F70 | A pilot approaching shade could not isolate the 20 kW pad. Physical facilities now expose their breakers and local network independently of the selected launch. Commissioning holds the breaker open. | Checked the hall on an independent save and the active timer on a new apron. |
| F71 | The apron mast obscured the ground camera in the sunward corner on an independent save. Moved this tripod 2.6 m inward. | Checked the corrected sight line on the same save. Repeat with an actual loaded vehicle. |
| F72 | A 40 cm conveyor lip on a ridge fell below the knee probe. The pilot could jump in place indefinitely. Added two lower probes and bounded the initial step by walking speed. | Crossed the original span after reload, then cleared both sides of a 39 cm rail and a 14 cm rail in the EVA suite. |
| F73 | A single tracked order could ask the furnace for steel before producing its final iron bloom as a byproduct of titanium. Each grouped batch now waits in the estimate until all planned inputs are accounted for. | Reproduced with a six-billet order. Delivered all six without extra ore. Repeated the chiller order on Low. |
| F74 | A full depot between two working machines left the player looking at an unexplained shortage. Trace inputs now follows connected belts and pipes upstream and marks the affected site. | A saved 240 / 240 depot blocked plates between the press and the precision cell. Verified the controller path to stock and back, then marked the depot. |
| F75 | The route without optional expeditions reached the isotope separator three frames short and hit the oxygen warning before completing a breaker. | The pilot now uses a regular press order and a spare cartridge. Verified through installation of both cores. |
| F76 | A chemical plant started on graphite before the operator could configure it. Continuous polymer then held the furnace’s remaining carbon. | The projection now accepts a starting recipe and a cycle limit. Verified one polymer run, silicon smelting and the full electronics shipment on Low. |
| F77 | A construction ray through a terrain edge missed both faces at (172, 53). | Placement now probes 5 mm to either side of a miss and accepts only matching surfaces. Verified the original sight line and repeated placement. |
| F78 | A 48/48 press held mesh and later orders while its first order lacked fibre. | Preview a transfer that preserves useful inputs, then load only the next job. Verified the stalled press resumed on its own grid. |
| F79 | A reload check counted production during the first three live frames as a save error. | Compare time and counts at the restored frame boundary before production resumes. Replayed East Ridge on the standard route. |
| F80 | Long captions touched the visor controls at maximum scale. Clearing a shortcut could reopen the catalogue on release. | Reserve the controls area when sizing subtitles. Leave a cleared slot empty until the player makes a new selection. |
| F81 | The drive’s Faster action changed from X to Enter at minimum speed. | Kept Faster on X and disabled Slower at 25%. Verified the limit and both directions from the station panel. |
| F82 | The standard gallery pilot tried to use a second cartridge at 2,339 seconds of suit air. | Check the reserve before refilling. The return replay completed 30 checks with both ores and a spare cartridge. |
| F83 | The dial test sent full-screen mouse movement to a 64-pixel headless window. | Apply the root window transform when simulating mouse movement. The same angular thresholds pass headless and on Low. |
| F84 | Pointing at a loose clast could raise a script error in the new visor. | Replayed the upper deck route with 190 checks and clean output. |
| F85 | Cockpit hints covered the aft camera on High. | Moved them above the instrument panel and checked the monitor at 1920×1080. |
| F86 | Crouching to route a feed beneath an existing pipe conflicted with construction shortcuts. | Verified the projected conveyor keeps its first endpoint while the player crosses underneath. |
| F87 | Later orders could fill the cell with reserved products and strand a capacitor order despite an empty return belt. | Only stage products through a two-way depot when the next cycle lacks room. A filtered return, closed return, save in transit and exact parcel counts passed. |
| F88 | Liquid deliveries stopped after ground service took the last liquid from a reservoir containing vapour. | Refill the matching liquid. Count the gas against capacity and keep unfiltered cold plant outlets from taking process gas. Verified on the interrupted colony. |
| F89 | A thermal trip appeared as a 20 kW shortage and the Gateway watch appeared to reset after docking. | Show the temperature, reset point and cooling forecast. Start displaying the five-minute watch when the final era begins. |
| F90 | The display recovery baseline could retain an earlier VSync state. | Read the active driver state when opening settings. Checked timeout, cancellation, failed writes and unsupported modes on Xvfb. |
| F91 | When frames were running without drawing, a fixed frame count could expire before the loading threads finished. | Bound the test by elapsed time and yield during asynchronous loading. Restarted the Low campaign from the assembly checkpoint and completed the flight. |
| F92 | A straight alignment could reject a whole mine approach because the uphill end of one sleeper clipped a low shoulder. The operator could only read coordinates. | Fit short adjustable feet, reapply the grade limit, check all three cross-section samples and mark the first unresolved cut on the distance plot and map. |
| F93 | On a 4:3 screen the research tab strip hid the first category and long process names were clipped. | Keep all five tabs in view and give long input names two lines. Check the large interface scale and a return to Technology from Surveys. |
| F94 | A child page could inherit the live terrain viewport from the Field desk. | Hide the terrain viewport before handing control to a child or keyboard overlay. The pack test opens it by pointer and checks viewport visibility. |
| F95 | A loose rock has no item key, so pointing the visor at one could trigger a script error. | Draw the cutter mark for a clast. Repeated a real duplicate-line walk through the rock field at 1024 × 768. |
| F96 | The transfer to Mars wrote a Mars autosave a fraction of a second before the campaign advanced to Free play. The completed crew counter could read thousands of seconds against a target of 300. | Review the career at completed handover, before writing the archive. Keep the same crew and clock values, cap the display at its target and show the next contract after departure. Full and skipped flights agree in the saved file. |
| F97 | Controller Pause could draw over an open building list and leave the second screen readable underneath. | Hide the field CanvasLayer during pause and restore its prior visibility and selection on resume. Checked from both the field and a focused catalogue row. |
| F98 | Boarding at the instant a freight service was commissioned could bypass its loading cycle and take an empty train past a full mine depot. | Check the actual manifest before a passenger departure. Load if the minimum and receiving capacity allow it, or preserve the stock for a later journey. |
| F99 | A second freight route could claim the final spaces at a shared receiving yard without explaining the shortage during a new route survey. | Review powered holds, intake limits and outstanding reservations using the same calculation as dispatch. Identify the store, item and reserved amount before commissioning. |
| F100 | A cable routed by hand over a steep ridge could float between the player’s bends. | Ground the insulator posts on the edited terrain and test the geometry along the 1.3 km crossing. |
| F101 | A purifier waiting for filters locked six units of water, including three the local queue would never use. One missing parcel stalled electrolysis, titanium and the next tanker. | Allow surplus previously produced stock to leave while protecting the entire active input bill. Debit the output tag on every withdrawal and show the available amount on the supply trace. Reproduced through a mid-cycle save. |
| F102 | Completing the Mars transfer could leave the last programme page marked locked with a fourth compulsory launch, and a pinned shipment could survive its handover. | Read the current era from the career ledger. Show optional surface and orbital work separately. Retire the tracked shipment when its contract closes. |
| F103 | Check hold repeated the same reason and gave no way to inspect the affected service. | Show every flight check and select the first fault. Open the service switch, stock, process or crew sheet. A diagnostic click can never authorise a launch. |
| F104 | A construction preview could quote the last wire needed by a running precision cell. Undo point and Put away were shown for the same button. | Trace downstream demand from the actual debited depots. Offset it with available stock, incoming parcels and queued production. Give an advisory before spending. Show the current Back action and clear the advisory on undo. |
| F105 | A cold plant asking for hydrogen could stay idle indefinitely with 47 oxygen and one water occupying its feeder. | Trace the direct producer, check the line, filter and available gas, then offer the exact waiting order that can draw down the surplus. Review opens the normal move dialog. The operator still chooses whether to promote the order. |
| F106 | A passenger’s speed gauge covered the train buffer display. The visor offered Dismount at line speed. | Use a passenger sign above the windscreen with the current block, progress along the actual route, oxygen, speed and freight. Show Dismount only at a platform. Keep the arrival label in place until the player leaves. |
| F107 | The visor kept asking for the atlas after the player pinned a scan. The dashboard also disagreed with the visor’s speed scale. | Consume just the survey notice on opening the chart. Fit a matching km/h scale on the pilot display and check reverse speed as well as forward speed. |
| F108 | The passenger board could show a custom station name while Dispatch still used a number. Freight dropped the second station entirely on long routes. | Read names from the installed site. Add stop and signal lettering, track the origin by site ID and put each endpoint on its own line above the feed status. |
| F109 | Kestrel in the expanded region had no live route instrument. At narrow viewing angles the seated driver could also lose the speed dial. | Feed the monitor from the survey grid, recorded trail, hazard probe and six real contact patches. Skip sampling when out of view and show speed whenever the physical dial falls outside the frame. |
| F110 | The Inventory binding looked disabled and claimed to be analogue even though D-pad right opened the pack. | Let either gamepad row edit the one shared binding. Show its current value everywhere and keep keyboard bindings independent. Checked in Settings, on foot and during construction. |
| F111 | The benchmark still exercised the short lander campaign. Its first expanded version overlaid a tracked supply list and faced the underside of a pipe. | Validate five scenes from the live expedition, keep the status strip clear of the tracked list, reframe the workshop and verify no player files change. |
| F112 | Tool pages showed unrelated structures and left the size of an excavation or the result of Undo to guesswork. | Illustrate the selected operation from the same dimensions, controls, installed terminals and undo record used by construction. |
| F113 | In Frost Basin, LT plus D-pad buried a locked Hearth while the visor still said Rotate. The resulting support warning could send the pilot looking for extra foundations. | Change the visor keys while Precision is held. Measure shallow burial at the active footprint and name the bound controls for raising or lowering a projection. Leave the structural checks unchanged. |
| F114 | A fresh array or ore extractor disappeared under a red overlap projection before the pilot could admire or inspect it. | Hide the repeat preview only over the just-installed piece. Keep adjacent valid snaps active and revalidate when the operator aims away. |
| F115 | The shade alarm showed a 184-second lookahead alongside a much earlier shadow ETA. | Announce the affected grid once. Show only confirmed times and advance the visor and open station displays between terrain samples. |
| F116 | A generating Sundial reported zero load, no stock and zero production progress. | Use the electrical display for sources and banks. Nameplate power and displayed generation come from the same dispatch model. |
| F117 | An isolated Hearth showed a dead bus in the atlas while the internal reserve still supplied the cabin. | Show the measured built-in backup in both atlas filters and Field stations. Check from a restored Frost Basin campaign. |
| F118 | Delivering the last requirement left a completed page open until the next campaign tick. | Evaluate the completed order on the delivery tick. A new chapter appears immediately and a cold restore retains exactly one receipt. |
| F119 | Copying a process line discarded operating settings. | Carry configured speed, priority, reserve floor, heat guard and branch order into the plan. Leave charge, materials, temperature and pauses at the original site. Recheck settings before paying. |
| F120 | An industrial hall sealed before its air plant was installed could leave its controls unreachable. | Permit a dry auxiliary-lock crossing only when both spaces are empty and the gas supply is isolated. Offer external air and cell service at the docking wall. |
| F121 | A full hall had no controlled way to recover air before changing its shell. | Require an empty hall and locks, available storage and power. Hold vacuum until the operator requests a refill. Protect live boundaries throughout the transaction. |
| F122 | A large pressure estimate repeated its full enclosure survey on menu refresh. | Keep the geometric survey until the building or network changes. Recheck local supply, occupants and gas and independently reconstruct the order on confirmation. |
| F123 | A new operator faced a long manufacturing list without seeing the machine queue shortcut. | Show a batch hint on applicable factory plans and point to Tracked at the machine. |
| F124 | A running batch could look empty after its ingredients left the machine drawer. | Distinguish inventory, committed batch and incoming parcels. Pause both process and conveyor, restore them, then finish exactly one frame. |
| F125 | Reviewing a belt could immediately spend wire without showing the price or the unlock. | Offer a separate bill, open the relevant era or stock search, and require a matching local receipt to fit a tier. |
| F126 | Lift upgrades could replace the motor wire in the bill. Parcels could keep the old trip time after an upgrade. | Add the tier cost to the motor, retime every parcel at its current fraction and preserve order. A paid upgrade of a free base refunds only the extra parts. |
| F127 | One quick row could not keep different layouts for building a home and laying freight. | Provide four independently named sets. Keep the old row and selected set across a save. Reject invalid or duplicate names and locked shortcuts. |
| F128 | A mouse sweep from a radial sector to Clear could cross a different slot. | Mouse Assign and Clear wait for an explicit slot click. Controller selection and keyboard editing remain direct. |
| F129 | The survey sent a pilot 752 m for ice before the miner could extract it. Factory and atlas labels differed. | Use Water ice throughout. Show hand access or the required machine and era before setting out, based on the actual recipe. At machine-only seams, Interact opens equipment and packing. |
| F130 | An expedition could reach a deep seam with two reserve banks but insufficient power to cover peak draw and line losses. | Quote the gallery expedition at 75% drive. Prove both 9.30 kW boring jobs start on two charged banks in shadow. Keep the full 12 kW machine rating visible. |
| F131 | Outbound Terns and Switchbacks always returned empty, even when two sites could supply one another. | Schedule a distinct product to collect at the far stop. Reserve space per vehicle and store the actual cargo separately from the order through recalculation, pause, recall and restart. |
| F132 | A loaded passenger return could show the outbound icon or lead the pilot to the wrong station. | Select the physical load and destination on board, in the local trace, pin action and waybill. Keep both arrows until the final return unloads. |
| F133 | A first-time driver could steer with the stick and see no way to pull away. Secondary controls were tiny at 540 lines. | Show both triggers and steering on board, follow key changes and raise the low-resolution visor scale within the existing fit limits. Verified by drive_labels in both camera views. |
| F134 | Supply trace blamed the last feeder even when the current run was stocked, in progress or finished. | Separate the current run from replenishment, subtract only moving deliveries and expose the remaining shortage. Reproduced and resolved through all three states in Frost Basin. |
| F135 | It was easy to mistake the landing under the pointer for the one chosen and lose track of the selected district during loading. | Separate preview, selection and archive markers and show a measured terrain profile through launch and Continue. Verified at four aspect and size combinations plus a complete save and reload. |
| F136 | A high pipe on a slope could block forward motion while the visor showed no reason. | Inspect the wall and ceiling contacts within each grounded slide. Clear the hint after lowering the suit and distinguish power lines. Replayed in the original Frost Basin workshop. |
| F137 | A furnished berth with low pressure sent the player to a second furniture plan. Gas, oxygen and reservoir stock were easy to confuse. | Use the fitted room’s live circuit, price the missing gas with field recipes and show the reserve or a local marker. Check the same room through pressurisation and a cold restart. |
| F138 | The ten Hearth mounts and six C02 mounts hovered above the hillside in a pilot save. | Extend surveyed anchors to their local terrain or supporting deck. Check physical contact, grade changes, removal and the original colony on Low and High. |
| F139 | Large enclosure estimates repeatedly walked individual square metres and replaced every finished structure when the player fitted a liner. | Solve on the widest safe grid per construction area and reuse aligned panels. Check geometry against existing saved gas regions, including split and merged rooms. A 224-panel transaction still costs tens of milliseconds. |
| F140 | A Kestrel parked above the Frost Basin ice seam could neither right itself over the bank nor reliably keep its tilted pose through a reload. | Validate terrain and obstructions along both possible jack arcs, pause for a person or unloaded terrain and restore the real footing on a return trip. A new attempt costs a new stroke. A patch without firm purchase can still be unsafe. |
| F141 | Stepping out to check a survey or to mine a sample ended the drive. Starting again could erase the recorded road. | Keep the current recording, offer a marker for its endpoint and require either a close rejoin or explicit replacement. Existing freight services retain independent routes. |
| F142 | The laboratory objective suggested any breathable room. Freight listed a target without a qualifying vehicle, terminal or action. | Name the suitable modules and the prefabricated W03 wing. Read the real delivery count. Link to road and rail guides, kit prices and live line control. Distinguish a full unload from a partial transfer. |
| F143 | Inez claimed to stand on an empty ramp, announced a loss of sunlight after nightfall and could cheer a cargo train as a truck. | Use the original greeting up to the natural pause after her name. Trigger observations from confirmed local shade and the first Tern leaving with a load. Check again when the desk closes. |
| F144 | A solar array about to enter shade could keep interrupting a factory with ample stored energy or fission supply. | Keep ordinary shift alerts. Grid watch tests the threatened grid under its present load, revisits sustained shade and stops on a projected shortfall or trip. Forecasts cannot promise future fuel deliveries or unchanged demand. |
| F145 | A 1.197 m sloping pipe caught the crouched pilot at the Frost Basin workshop. Standing up could swing the rucksack through the back of the pipe. | Tuck to 1.12 m only during a crouched crossing. Keep full shoulder width, sweep the pack before both rises, preserve the pose in a save and give a sidestep prompt at a genuinely low joint. |
| F146 | The input trace drew a belt from an unrelated press for reduction drives already made inside the cell. | Only trace incoming routes for unmet or moving inputs. Keep committed parts at their owning machine. Locations opens real stock and active jobs without replacing a pin. |
| F147 | A loaded Tern drove through Kestrel on the real Frost Basin road. The first braking fix allowed creeping and hard stops. | Check both vehicles and drawbar in 3D against the road, refine the first conflict, hold without taking a second load and expose a rover pin in Fleet. |
| F148 | The route graphic hid named exchanges behind generic stop numbers. The schedule said fewer units could go than the minimum shown. | Use each exchange name on the diagram and state the actual outward minimum separately from the return rule. |
| F149 | Subtracting one from All selected 9,998 units even for a stack of 25. A smaller stack moved in full. | Resolve the selected material and current source on the first subtraction. Keep All dynamic while it remains selected. Verify both directions at depot 014 and keyboard, controller and pointer input. |
| F150 | Waiting through the third flight order cost 25 trips to the shift clock. The first automatic watch then flagged a working furnace as stalled when its depot filled. | Follow the selected pad and its live supply chain. Prefer a temporary full store over a closed branch and check the upstream jobs as space frees. Keep the manual launch check and stop for actual hazards. |
| F151 | After spending the tracked gas cartridge on the crew circuit, the visor still asked for that cartridge. A first pass at a one-off trip then sent the collector back for the full reusable list. | Credit successful use at the point of payment. Check both the pin and the collector after changing the template and reloading. Leave the original list available for repeat supply. |
| F152 | The distant camera could show the right hillside and aim through it. At mast 082 the cursor fell to −64 m. The visor still reported the operator’s home position. | Keep separate collision areas around the pilot and the mast. Check both floors when switching, show the actual focus and depot reach, and release the extra tiles on exit. Revalidate stock, research, visit, power and air before building. |
| F153 | An objective could return generic text instead of opening the tools to complete it. The Mars line could suggest the second flight was ready to depart for Mars. | Give each objective a stable topic, link its actions to live equipment and display the current pad's paid flight and holds. Verify the second and third launch reviews on separate unedited saves. |
| F154 | Undoing a boundary from the vacant side could drop the occupied bay from 100% pressure to 50%. Removing the last exit or an intermediate passage could also strand someone. | Evaluate every occupied side and the paths through the complete proposed change, including whole designs. Deny a hazardous change before spending, recovering materials or releasing air. Allow vacant pump-down and safe alterations. |
| F155 | A ramp could be buried with a fill operation. The first repair also blocked recovery on the harmless 7 cm final step. | Share the actual ramp profile between terrain, construction, collision and drawing. Allow the 22 cm grounded step. Check the higher span, powered cuts, lifts, repaired legacy approaches and the first paid commission. |
| F156 | Moving the mouse from Manual 02 to the footer could silently retarget Save to 06. Reproduced on disk with 02 absent and 06 written. | Keep the chosen slot during pointer travel, show its number on the action and compare colonies before overwrite or load. Confirm backup bytes, cancellation and actual restored state. |
| F157 | Nadir appeared to float to a stop. The first live engine test also passed the wrong terrain function to the launch effects. | Align with the four bell lips, query the actual bed surface by horizontal coordinates, and synchronise cutoff, valve lights and the contact pulse on the same contact tick. Exercise the full landing before scanning. |
| F158 | Paid Sandbox retained a full cartridge on the parts receipt after commissioning. A partly used Hearth could vent 236 units and still return the pack. | Retire the bottle when admitting its contents. Repair old receipts on load. Recover one paid unit only from 300 actual units of air and show any venting on all removal paths. |
| F159 | Bindings could obscure a new selection with the previous fixed-control warning. Shared inputs and swaps gave little indication of the resulting layout. | Draw the saved assignments beside the action, keep the fixed reason with its row, and show the resulting swap. Test the remapped input in play and check the scaled 4:3 footer. |
| F160 | At −7,968 m a vertical ray could miss both the floor and the ceiling at a gallery tile join before and after reload. | Overlap the outer collision vertices by a millimetre per tile. Probe the centre of every join and its immediate neighbours at all four corners across streaming and save/load. |
| F161 | The previous 12-second rule emptied a pack carrying 5 kg of cargo 124.81 m above Landing Bench and caused a 20.13 m/s impact. | Compute the reserve from clearance, inertia and available acceleration. Coast to the braking point and limit the final impulse to remaining fuel. Test a quick save during descent, actual deck collision and manual cutoff. |
| F162 | Equipment could select a nearer oxygen tank while a full hydrogen tank was in range. Refuelling from a particular tank could also target a different one. | Respect the selected reservoir. Inventory looks for the nearest stocked hydrogen tank within 12 m. Check the before and after contents of three reservoirs. |
| F163 | Hand tools could bury a recovery case and a working conveyor, cut away the road under a Tern or leave a paid depot suspended above the ground. | Compare actual cuts and fills with cases, machine supports, lines, Switchback legs and live routes. Reject the change before billing spoil. Exercise deep underpasses and excavation of previously buried cases. |
| F164 | An excavation plan near the north survey edge needed a cold restart, loss of power, streamed completion and an out-of-range final stroke in one test. | Reject a three-stroke pass that leaves the map. Save and reload the legal two-stroke pass, interrupt it and verify the completed grade and spoil at the outer edge. |
| F165 | Survey before choosing a port could latch an invisible aim point. It could also place a support beyond reach while the HUD promised a connection. | Require a compatible source and apply the same validation to both support inputs. Show the actual next action and recheck it on commit. |
| F166 | Sloped tunnels projected level boxes. Round dig and fill tools also used boxes. A station compared an adjustable traction limit with the combined draw. | Use the sampler’s orientation and grade in the wireframe, show the true radius, and label drive demand and the station total separately. |
| F167 | Running into a 12 cm stone on the Frost Basin approach could stop an engineer indefinitely. | Sweep the suit and pack up, across and down only on a low walkable clast. Confirm the same contact before moving and damp the camera lift. |
| F168 | The handbook omitted automatic landing and gave the wrong conditions for the faster recovery. The visor key still described the old display. | Index landing terms, explain the reserve and staffed cot at the return site, and describe the current camera and visor modes. |
| F169 | A rebound movement key could open crafting or dismantling. Arrow movement could shift a projection or alter a Mole pass. | Check whether a key already has an action before using it as a field shortcut. Show the active pass adjustment while Precision is held. |
| F170 | Control labels were visible in the manual but missing from search. Jump could open the flight pack while Sprint returned nothing. | Index the printed labels and aliases on each control sheet. Give an exact label priority over an incidental mention. |
| F171 | If only a complete temporary file survived a failed first save, a retry truncated the sole valid copy before verifying the new one. | Identify the generation used by Load. Promote a lone temporary file to the backup before opening the new writer. Fail safely if the move is blocked. |
| F172 | Editing the field guide during an early test export produced different Linux and Windows copies. | Check all shared files across both platforms. Reject changed, missing or added ZIP entries and preserve each platform’s launch instructions. |
| F173 | Terrain geometry overrode the separate rock and gravel detail setting. Applying unrelated preferences rebuilt the ground mesh. | Separate the two controls at initialisation and on Apply. Rebuild only the affected batches. |
| F174 | Kestrel ignored hidden gloves and initial headlamp shadows followed vehicle model detail. | Apply display choices when assembling the rover and in the occupied cockpit. Keep steering and cockpit controls live while hiding the suit. |
| F175 | Remapping Survey to Y could display Hold Y + Y. Binding Survey or Put away to Tab or X could make the seams filter inaccessible while scanning. | Resolve distinct shortcuts for the current device while protecting the hold and cancel actions. Test the resulting input events and on-screen hints. |
| F176 | Low and Medium local lighting rendered identical habitat lamps. High and Ultra had the same limitation. | Set independent fade distances for the four levels. Limit task-light shadows to a short distance near the viewer. |
| F177 | On the Northglass slope, the roll gauge looked level while the chassis pitched 44° and four tyres hung free. | Wait for sustained power with no useful movement. Show total tilt, wheel contact and the current opposite drive binding. Clear the indication when the driver reverses or releases power. |
| F178 | Beyond the tenth expedition record the same field notes repeated. With no finds remaining a note pointed to itself. | Give all eighty serials distinct entries, preserve archived coordinates and mark the nearest matching recovered specimen when necessary. |
| F179 | The native readmes said old slots were removed on first start, even though the game checks every launch. | Correct both readmes and verify restored legacy copies and a backup outside the recognised slots. |
| F180 | At Northglass the pilot could have brought home the full order quantity yet still needed to travel back for an extraction goal. | Show both quantities side by side and warn of unfinished machine output before removing a rig. Already extracted output counts for orders too. |
| F181 | A dismantled tank put water in a case the suit could never empty. Refunded pipe and pad contents had the same risk. | Recover fluid offers compatible reservoirs in reach. Verify the selected quantity, source, destination and committed space again before moving any units. Allow a reviewed drain and retire the empty case. |
| F182 | A purifier with an active queue labelled surplus water as available to take by hand. | Label the amount Unreserved. Check that a solid stack still has the take action and a fluid stack has pipe guidance. |
| F183 | Flight trials implied the player could turn off unlimited materials mid-game. The analysis bench was listed one phase before its processor. | Clarify that sandbox settings are picked at creation. Offer the bench in Connected Settlements and validate standard recipe unlocks against each design bill. |
| F184 | Four finished kits had no customer. A previous surface delivery also left a new open request marked Done. | Add field and shelter orders, preserve earlier part payments and distinguish optional and partly supplied requests. Test the next cycle and earned cabin print. |
| F185 | The night shift saw zero generation and a 33.6 kW shortfall on a 75 kW trial. The screen omitted the installed output already counted. The oxygen guide implied a storage requirement. | Show the connected peak using the same enabled, commissioned sources. Explain the separate storage step. Replay the Frost Basin night shift with 41.4 kW connected. |

## Original campaign archive

| ID | Observation | Next check |
|---|---|---|
| D01 | Xvfb OpenGL backend could not change VSync. Current Display and benchmark reports show the mode returned by the backend | Compare requested and effective modes on physical hardware |
| V01 | Native Windows execution unavailable here | Test the Windows export on Windows |
| V02 | No physical game controller attached | Synthetic settings and archive navigation checked. Repeat on a physical gamepad |
| V03 | Local Vulkan is software rendered | Run the [native benchmarks](BENCHMARK.md) on Fedora RTX 4060 Ti and on Windows |
| A01 | Corrected banding, ridge grid and stretched rock on steep crater walls. Added a separate exposed rock layer | Inspect fine crack stability at speed on hardware |
| A02 | Revised Kestrel number and pressure glass passed the original glare angle, a ±12° sweep and cockpit replay | Recheck in motion under hardware TAA |
| A03 | Main Kestrel service and boarding marks are legible on Low. Secondary barcodes still break up at distance | Preserve redundant visor prompts |
| T01 | Jolt sometimes waits for a free job under accelerated physics, including on a standalone single sphere | [Timing controls](QA.md#t01--isolating-the-jolt-warning) reproduced it only at high simulation rates. Recheck the retail log on both target systems |
| A04 | Ground banding corrected on Low and Medium. Ultra over-darkening corrected in the same survey | Check moving cascade boundaries on the RTX GPU |
| R01 | The verbose Vulkan binding format diagnostic reproduces with TAA on a stock sphere and appeared in a Medium upscaling capture | Check native TAA stability on hardware and retest with future engine patches |
| P07 | A new rig can miss static parts in a capture drawn in the same tick as instantiation | Resolved in the fitting test by waiting for transform submission. Repeat after building in play |
| P06 | Three-person watch sustained through launch in two independently built settlements | [Closed on Low](QA.md#independent-route-from-the-fifth-order-to-mars) |
| T02 | Two Low Vulkan unload tests finished saving but did not exit. A new queue check covers the interval after the last render | [Shutdown evidence](QA.md#quitting-with-work-still-queued). Repeat a cold exit from a busy depot on both target PCs |

### Resolved during the opening replay

* Changing display mode and reverting left a notification over the bottom settings row. Moved the feedback to its own region, cleared it on tab and dialog transitions and revisited the affected rows at 720p.
* Restoring a jump kept position but lost vertical momentum. Restored suit velocity after applying the seat state, then reran the same jump and mid-hoist test.
* Resolving the expedition script and its dependencies on a worker left references after quit. Worker requests now handle assets, with the script resolved on the main thread. Rechecked verbose exits.

### Field equipment review

* Resolved overlapping Harbor side stencils and re-exported with matching pivot positions. Lowered the brightness of disconnected screens, switched the isolated fault bus to a single amber segment and verified the same die view.
* **A05** — Distant line direction is difficult to read on Low. Add an overlay with clear directional markers and inspect during actual building.
* **A06 resolved on the sampled route.** Near Tern, Low could differ from the actual survey triangles by 99 mm. The nearby surface now keeps a one-metre lattice while streaming. Suspension limits can still lift a wheel over a rock or a sharp break.
* **A07** — A lead junction with multiple branches needs a splitter and gradual bends. Revisit the cable harness using real links.

### Physical simulation and habitat integration

* The last fraction of an isolated fuel cell batch could be too short for one complete load step. A resistor now closes the reaction under unmet demand. The end-of-charge test verifies the recovered water and accounts for both useful work and dissipation.
* Candidate Hearth coordinates (17, 1) leave the last room over a boulder. The integrated pressure-string fixture uses (17, −8). Preserve the option to build on tighter ground and show later-room clearance in the placement guide.
* A photo taken immediately after moving the engineer could use the previous camera heading. Allow the camera to settle before aiming and check the actual viewing direction. The first preview pair from the room fixture is excluded from art acceptance.
* **P02** — Initial process selection and field controls verified. Check fuel-cell operation, thermal throttle and the cross-country transmission rig through a live player console.

### Construction and freight

* Canceling the first Hearth preview produced material errors on Vulkan. Copying only the posed surfaces for projection removes the dependency on the live cabin and its glass overrides. The same build, cancel and salvage replay passed again with clean output.
* A merge could spend its transfer time repeatedly reconsidering which queue to serve. Reserving an admission before indexing fixed starvation. Both queues now finish under sustained load.
* The first turnout inspection camera was behind the solar frame. A dedicated inspection view now shows the complete deck, load, branch lights and scene motion through loss and restoration of power. Added local cutting light spill to expose the A02 bed on Low.

### First delivery

* **P01 resolved.** A full order opens the next phase, including after saving in the middle of an incoming supply. The order terminal accepts partial shipments. A disconnected relay blocks completion and local access can resolve the failure.
* An earlier wait notification persisted after starting another shift. Clear it on starting the clock. The second Low run showed a clean display at accelerated time and then stopped automatically.
* The first reload capture occurred during the short fade. Delay the visual sample until after the fade, while keeping the position comparisons at the first live frame.
* Material-handling test setup initially omitted a heading and then tried to install a depot across the lander ramp. The corrected setup leaves the whole ramp free.

### Cold Cut

* **E01 resolved.** The unlit descent was difficult to read. Reviewed the same descent and dismount with automatic illumination on Low. The pilot switch overrides the sensor and that choice is saved.
* **E02 resolved.** The first solar opportunity was too far up the grade. An exposure sweep found no reliable site at arrival among 3,069 gentle samples within 190 m. Added an inverter, a visible service cable and reserve charging for initial outposts. The mine now runs away from direct sunlight on the same campaign and further cable construction keeps it supplied.
* **E03 resolved.** The visible lead crossed the rear tyre and the boarding hint could face empty terrain. Added a service loop around the bogie and a view-cone check on the driver's handle.
* **E04 resolved.** Cold Cut was difficult to distinguish at lamp level. The bed now has exposed frost patches and glints. Matching the other four resource beds to the survey coordinates also makes their boundaries easier to read. The ice directive persists to first placement.
* **U07 resolved.** Moved cockpit hints below the displays and named the empty side of a transfer. Reserved icon space before labelling the zoomed transmission map.


### Depot and workshop

* A grazing placement at the ridge projected a furnace past a visible crest and onto a distant array. Quarter-metre sampling and a small grazing tolerance place it at the intended 5.6 m position. The overlay now shows a clear proposed path or a warning if a boulder blocks the route to a new installation.
* The ice objective could send a player back to Cold Cut after they had unloaded their haul. Include depot, purifier and work-order stock before suggesting a return trip.
* The wait display showed colony seconds as if they were wall time. The revised display shows real seconds at 24×. A stalled conveyor interrupts the clock with the affected machine's name and number.
* A busy inbound mine could crowd out returning components. The control depot now considers demand, current inventory, committed batches, return trays and already dispatched inbound cargo before requesting another load.
* **P04** — Long guideways cross walking and driving routes. A running jump clears an unloaded low rail. A vehicle overpass is in production.
* **P05** — A04 has a tested lifting rig and through lane. The traffic controller, reservations and autonomous deliveries still need their own acceptance run.


### Arrival and first watch

* Fixed a lock that stopped admitting crew when a freshly built Hearth reached breathable pressure just as its inner door opened. The two volumes now track one another while the hatch is open. A test opens the lock while still pressurising, then checks a second occupant travelling in each direction on mains and manual power.
* Fixed a step sideways as the incoming passenger passed the engineer. Passing now eases across and back before the collar. Off-duty crew turn into the room to greet visitors.
* Moved distant waypoints onto the compass inside the habitat. Kept the room action available at the foot of the screen when the player looks at a crew member.
* **P03** closed after an ordinary campaign delivered 596 kg in the second order. The first engineer boarded and her initial stores persisted through a restart.
* Corrected the order-three handoff when the eight landing meals had run out. A powered lab with water and oxygen can take the grow bed under emergency rations. Normal provisions are still mandatory for the launch watch.
* Adjusted the interaction point for seated crew after a chair back intercepted the selection ray. Tested both the crew interaction and the adjacent room controls.
* An isolated backup generator could qualify a crewed station for the Long Shadow order. The test now requires a supply on the occupied lab circuit.
* Walking crew use authored marks and passing lanes. They do not physically shove the player. A player deliberately standing in a narrow passage can still intersect a crew member.


### Field presentation

* Replaced the repeating dark contact pattern on distant slopes at High and Ultra. Inspect temporal stability during real-time driving on the target GPU.
* The survey pulse now opens a gap over the dial using its animated needle pivot. The placement report follows the live lead connection and calls a new building deploying during installation. E can still inspect a deploying station.
* The supplies list identifies the source of meals. When there is no nearby depot the restocking row shows both its off state and its working radius.


### Road service

* A moving Tern tray pulled the lifting jaws away from the cargo. The beam now travels between the rack and the fully extended target irrespective of tray motion. Cut power, observed the load held and restored the same transfer.
* The orange primary lead ran across the open lane under the loaded tyres. The lead now follows a shallow protected trench under the swept road, and exits along its shoulders. The wire view still shows electrical continuity.
* Harbor's extended lift exceeded the time allowed by the archive validator. Each saved transfer now uses its own loading equipment's cycle limit. A recovery at 8.75 s of a 9.5 s Harbor cycle restored the same pallet.
* Independent review found the near column and crossbeam obscured the handoff in the rig study. Moved the comparison camera to the open side of the gantry. Both the gripper and receiving table are visible in transit.


### Supply gaps

* With Kestrel feeding Hearth through an extended trunk, two losses of the same industrial load stopped ordinary waiting within four seconds. Added a targeted sunlight wait. It keeps the warning for essential loads and advances through ordinary industrial interruptions. Verified the recovery during the 69-cycle Tern order.
* Graphs initially averaged a complete Meridian pass before applying the battery limit. This overestimated one bank’s stored energy by about 48%. The projection now runs the actual dispatch against isolated copies at intervals of 1.5 seconds or less on these grids.
* The telescope could show the previous framebuffer on its first redraw. It now primes one frame before exposing the texture and stops updating after leaving the panel.
* An unrestricted merger upstream from a workshop could send excess ore or a product the depot could never request, stalling the other supplier. The depot now reserves the remaining inputs through each merging turnout. It subtracts committed loads and credits offered intermediates before asking for their raw ingredients.
* Placing a turnout near a distant press could pull a deliberately rotated preview back into the row. Explicit rotation takes precedence. The freight map now selects the active truck first, updates its marker during the journey and keeps it readable over a station.
* Before a work order began, the console ignored the incoming stock that the idle tools and tracks would hand back. The review now estimates peak storage and counts those items toward recipe inputs. Moving goods remain on the conveyors until they reach their destination.
* On the first freight build a pallet arriving at a D01 could disappear halfway through the slide. A dedicated roof crane now carries the visible load between the same H8 slot and the depot shutter. A cut in power on either trip preserves the pose. A depot undergoing a conversion also checks its roof before installing the crane.


* A nearly empty campaign bank and the Kestrel inverter were feeding 2.911 kW against 2.907 kW of essential loads. Each trickle let the transmission tower restart for 0.25 s and interrupt waiting again. Relays and industry now rebuild a reserve against the missing generation. Hearth and crew circulation still use whatever is available. New losses interrupt the sunlight or orbital wait. Acknowledged losses rearm after six seconds of stable service.


* A coarse triangle buried 73.7 mm of one road exchange apron on an oblique slope. Occupied terrain tiles now retain one-metre samples at close range, edge stitching and reference counts through construction, streaming and dismantling. The check found 0.010 mm of clearance on the revised edge.


* The T12 status read like one connection after linking two separate spans. It now labels the aggregate length and loss. The F40 heat gauge labels the current percentage and marks the governor limit. Workshop reviews name the finished order quantity separately from incoming raw loads.


* The visor kept asking for silica on a deliberate trip for ilmenite. A selected missing deposit now takes priority. Any missing supply aboard takes precedence on the return leg.
* Route suggestions originally failed to reach the occupied landing pad. Stop short of the footprint, compute guidance using the rover nose and signal when to slow down before a descending corner. Tested on the approach from Far Spur and at the sharp bend north of Glass Flats.
* The player had to scroll past a full workshop inventory to see the receiving action. Put eligible deposits first and show how much will fit. When eight loads arrive at a depot with room for two, offer rack expansion on the Cargo page. A partial transfer leaves the remainder where it was.
* Changing the last input device could cancel the throttle, or vertical steering-stick motion could accelerate the rover. Gear and speed now follow the physical vehicle. Drive controls clear on menu entry, focus loss and controller disconnection.


* A rapid second confirm could claim the next cargo item as Deposit or local service closed its row. Reproduced with Enter after unloading and the controller after reversing the cutter. The console now ignores activation of a different action at the same position for 350 ms. An explicit new selection is immediate.
* During a remote check, a second static countdown became stale. Kept one live timer and labelled the breaker as testing.
* In an unthrottled headless check the audio driver could still hold five voice streams after the last two simulated frames. The test now yields across the final mixer buffers. Application shutdown also clears active watch calls before the audio teardown.


### After departure

* The desk could retain an old objective after the flight flag changed. Invalidated the cached order text when entering free play. Postflight fixtures pass. The handoff from the live launch remains under construction.


### Glass Flats

* Stacked site hints concealed the nearest mining target at the edge of the screen. Construction now indicates the nearest seam. The region map retains every destination.
* The cargo row implied that all ten loads of ilmenite would fit in Kestrel. It now previews the transferable quantity and the exact shortfall for the next load.


* The Freight pin could exhaust the entire map search despite an open approach within unloading range. Added candidate parking poses and clearance checks.
* The course finder could direct a loaded rover over a crater with a moderate centre grade. Verified the new route around it with 13 silica pallets. Driving off route over the same rim can still roll a heavy vehicle.


### The last trip across the yard

* The route to Harbor stayed pinned after unloading. The HUD asked the driver to deliver to W03 while the turn indicator led back to the depot. Stopping within 12 m or walking within 6.5 m of a fixed installation now clears the course. Moving targets and pins placed by hand still persist.
* The chase view made it hard to see the outside of a reversing turn. Hold the normal rear-view control to look over the nose toward the load. Releasing it restores the previous heading. This view uses the main camera.
* Guidance pointed at the entrance while Kestrel was still driving to the lab. The receiving room now owns the marker until the rover is parked. On arrival, the entrance takes over. Inside, the marker leads to the correct console.


## Survey and recipe review

* Reopening Topography on a newly found signal selected a row past the bottom of the panel. The map now scrolls to the selected row on open and when changing layers. A repeat walk from Cold Cut on Low showed H03, the 100 m distance and the on-foot recovery instructions on the first screen.
* The first automated trek to the survey hatches drifted downhill and approached the side of a cabinet. The input driver now steers toward the approach marker as it walks. Verified all three approaches without changing collisions or pickup range.


## Iris power and production

* A dawn test completed after 63.25 seconds with the first light on the mirror, but the shift log said the relay had lost power. Heat first diverted every watt in a narrow sliver of sunlight and also barred discharge. Live loads can now reclaim diverted light and call on the remaining core within the engine rating. The same 140 W relay stayed up through the full 87.25-second advance. The test now checks the stop reason.
* The first parts list reused four cargo stencils and credited a converter with more mass than its inputs. Assigned distinct codes and reduced finished mass to 80 kg from 82 kg of components. Ran the material checks again.
* The original F40 test selected the last row of the power catalogue. Adding the new generators exposed the assumption. The test now uses the controller to select Iris, Helios and the fission lander by name and checks that the F40 parts list returns to the selected kit.


* The first Iris build ghost inherited a surface override from the live panel. Releasing it raised four missing-material errors on software Vulkan. The preview now copies the meshes with their posed transforms and updates two independent axes. The same Low replay exits cleanly.


## Six-tool campaign workshop

* The return from the new cryoplant ran into a rock between the line and the yard. Routed the replay around the north side of the obstruction. The same route worked on Low with the boulder still in place. The operator used the power, supplies and navigation available on the saved campaign.


## Returning to a mine

* Far Spur was easy to reach on first discovery. Returning after setting up the auger introduced a sharp turn near the stop, with insufficient space for the steering lock. Fit a tangent arc to the last corner only when the full swept path clears the terrain and installations. Replayed from the same departure save and stopped 0.66 m from the destination. The advisory, survey, dispatch and map checks passed.
* **Fixed** · Automated incoming stock could occupy an entire expanded Harbor during an expedition. Workshop 22 could receive none of eight ilmenite loads at mission time 16,415 s. Cargo stays aboard. Reproduced on the second return from Far Spur. The depot now meters incoming loads against reserves and counts shipments in transit. Full warehouses in older saves keep their stock. Move a few loads by hand to clear the queue.


## Tool handoff and cabin view

* A remapped confirm could also place the tool on the frame the book closed. A partial trigger could start salvage, and held inputs could keep adjusting the map or projection after leaving the screen. Gate trigger presses and clear held adjustments on context changes. Regression covers 60 input cases.
* Strong horizon stabilisation could point the resting view at cabin fittings on large slopes. Follow the grade near the limits of the physical window. The downhill check exposed a ceiling legend facing away from the driver. Turned the type in the Blender model and rechecked both fields of view.


## Departure Terrace

* The collision ramp descended toward a raised platform. Matched the +Z rotation to the inclined deck, verified the plane against both end edges and walked up to the panel.
* Using the centre of the 26 m slab as a delivery socket made legal truck parking impractical. L01 budgets kits and accepts hardware at the inspection stand. The 12 m limit is tested just inside and outside it.
* Independent kit orders could spend a motor reserved for the tower. The dry consignment requests both kits and all six dry parts together. The combined tanker order previously obscured this option and the quick load omitted the kits. Both work and load screens now lead with separate consignments and recognise split inventories.
* The gallery bore missed at other elevations. Both the barrel and the view now pivot at the optical axis and use the constructed apron as their target.


* The helmet light washed out the tower's gauges near the inspection panel. Reuse the pick ray to reduce lamp intensity at arm's length. Verified the filled cargo scale at 0.87 m on Low and High.
* The input replay paused by pressing Escape after the delivery had already closed the console. Removed this extra input and reloaded the actual receipt. The approach now walks around the rail gate and the truck.


## Display and input fixes

* Previously a rejected or timed-out display change could leave the game on an unwanted monitor or with the wrong sync mode and cap. Reproduced eight display failures. Restore the effective previous window, including its monitor and frame limits. Handle absent displays, oversize modes and failed writes.
* Corrected twenty binding failures, conflicting button assignments, slider capture after cancel and reset access. An overwrite warning could move the selection from slot six to slot two. Cancelling now keeps the chosen slot. Passed controller and pointer replay on 16:9 and 4:3.


* The transfer shutter initially ran into the next cut. It now closes by 12.42 s with the service view starting at 12.60 s. The headless sound test left Vorbis buffers queued by waiting on the accelerated scene clock. It now gives AudioServer real time to release them after stopping playback. Rechecked with the fixed-step test runner.


## Power recovery

* A lone B01 could satisfy the first reserve requirement because it was available on its own isolated bus. First Light now checks for an energised battery on Hearth's bus. The objective distinguishes a missing power lead from a disabled battery.
* During a developing production outage the advice favoured shedding nursery lights and then rover power even when an array turn could recover more energy. The forecast and HUD now compare useful reorientation on that grid. The player retains full control. Rechecking at the station guards against a moving obstruction.

## Launch through return

* The service tower masks Harrier from East Shelf while it is on the ground. The map now labels that sight line. The countdown switches to the lit side of the stand before ignition. Viewed the ship clearing the silhouette at 12 m and fully above it at 31 m.
* Low was losing geology and local shadows in the final view while the player stayed at G01. Reframed the live base inside the short shadow range and refreshed boulders around Hearth. Fine wires and the edge of the shadow remain stepped at reduced resolution.
* A midflight reservation could outlive its controller on load. Snapshots use the last complete ground state until transfer and separation. Archive validation rejects orphaned reservations. The save and reload notices now appear above the flight feed.


* Two lighting gaps surfaced during the High pass. The range work lamps are dim while the ridge shades the deck and the occupied base has few illuminated exteriors in the closing view. Compare new fixtures with the normal camera, including during a power cut.


* Corrected the pre-ignition lighting by bringing the tower's work lights up to tracking intensity and slewing through the first eight metres. The live range test also verifies the original aim and power sequence on cutoff. The distant crewed base still needs exterior fittings.
* The OpenGL startup inherited TAA before the title scene loaded. Select temporal sampling through the Forward+ profile at startup. Compatibility offers only the available MSAA modes and Off. The menu shows the effective setting, leaving the player's native preference available.


* On uneven aprons the first Harbor could lift 23–38 mm above the load. The handler now measures Tern’s fitted tray, follows its pitch and levels the spreader on ascent. The eight independent wheel struts have mechanical limits. An individual tyre can lose contact or sit slightly in the soil over a sharp break on an open road. The precision checks cover loading stops.


* Solving grain flight against an initial tangent plane with three refinements missed three changes in grade in 1,040 launches. The largest error was 166.4 mm near Kiln Quarry. Solving each crossed cell in order reduced the worst measured landing error to 0.024 mm. This is the CPU flight result, independent of rasterisation and the coarser terrain shown at distance.
* Tracks use a finite amount of recent contact history. Close impressions show material changes and relief under the existing light. They do not deform the collision surface. Soil ejection is sparse on Low. The visual history is distinct from the route survey needed for an autonomous service.


### First independent expedition

* The opening prompt showed only the three-frame unlock while Hearth requested twelve. Both stages now appear together and the player can choose either wait target. One replay read the old Stop row between the physics update and the next menu draw. It now verifies the refreshed clock controls on that next frame.
* Tab used to advance pages in the field desk. It now closes it, as does View. Page controls remain available on Q/E and the shoulders. The relay instructions distinguish changing view during construction from toggling the visor.
* The Linux display harness parsed a bare M as a malformed mouse vector. Mouse motion now needs a colon and the M key reaches the game.

### Light at the edge of the bench

* **Fixed at close range.** Distant terrain tiles had disabled shadow casting. The grid could be producing zero solar power while sunlight fell on the array. Re-enabled those casters and corrected the shallow depth used by soft shadows on Ultra.
* **Fixed for installations.** From above the camp, buildings beyond the last directional cascade could still appear in direct sunlight. Distant rigs now use terrain occlusion in addition to the real-time shadows. They keep receiving local light and stay visible in the reversing camera.
* **Fixed.** Sunlit boulders and a change in the colour of the ground at the end of the shadow map. The material now attenuates direct sunlight on terrain and ejecta without changing how the sky or work lamps light them.
* **Remaining.** Long leads and rail runs share one terrain visibility sample each. See A04 for the subsequent ground-shadow test.


### Kestrel entry

* **Fixed.** The right service panel looked enough like a door for an independent player to get stuck looking for an interaction. The visor now points to the steps when the player looks at that panel. Only the driver's side has a boarding prompt.


### Recorder visibility

* **Fixed.** H03 appeared only on Topography after discovery. The survey map now keeps recorders on all terrain layers and preserves the selected recorder by its name when the list changes.
* **Fixed.** The scan could print a deposit name over the recorder transcript. Visor text reserves space in the survey layer. The route lines and outlines are drawn underneath.


### Rollover

* **Fixed.** A player who overturned Kestrel on the return from Cold Cut had a working jack control labelled Dismount. The in-seat prompt, proximity interaction and control now share the same vehicle orientation test.


### Reading the full shift

* **Fixed.** A power trace alone could not explain why a grid with charge remaining shed a furnace. The estimate now records available output at the first cut and compares it with the same circuit at full charge. It also checks for a restart delay or the rover's driving reserve.
* **Model limit.** The 36-minute study samples at three-second intervals, assumes constant equipment demand and no new supplies, and labels its start time. A cut time is an estimate. Use the live grid for individual starts and stops.


### Depot reach

* **Fixed.** Both the engineer and the warehouse could be within reach of a player, while the warehouse lay outside Hearth's transfer radius. The preview draws the receiver's actual radius at the projected height. The terminal points out a loaded depot beyond the circle. Exactly 12 m now qualifies on both sides of the handoff.
* **Fixed.** The shortcut to load outstanding goods previously required Kestrel. The field pack can now collect a partial load. A boundary test caught the preview subtracting previously held frames after applying the stock limit. It subtracts those frames before the limit now.


### Profiling a live colony

* **Fixed.** The original mast sequence stopped after the eighth S01. Its 17 portable frames could only pay for eight builds. The 12-array scenario now takes seven of the nine cassettes on the workshop rack when it stages the operator. Ordinary construction consumes all 24.
* **Fixed.** Clearing the tank-conditioning switch during setup also has to clear the timer. The colony validator now checks both the reference and the adjusted state. A crossing longer than 250 m and a chase camera transition are required for the full driving workload.
* An abbreviated run validates startup, transitions, basic construction and report writing. It deliberately ends before the driving turn, factory delivery and launch. A complete software run also remains a functional check.


### Isolated S13 inspection

* **Fixed.** The optional crossing inspection could write the night image and still time out at engine shutdown. Moving readback and releasing the stage a frame early did not resolve it. The isolated project alone capped Godot's worker pool at four. Removing that override brought the test project in line with the shipping one. Two clean Forward+ runs and one Compatibility run produced all requested frames and exited successfully. The engine-level reason for the stall is unconfirmed.


### Road inspection on a long drive

* **Fixed.** Sixteen waypoints on a drive to Cold Cut collapsed together in the former full-route diagram. The editor now follows the pin nearest the reported obstruction, shows the truck and rover separately, and measures the gap between them. A belt no longer appears as a negative structure number. The message names its source and destination.
* **Fixed.** A shallow boulder was almost invisible at the marker. The visor and reclaim tool now use its persistent collision identity and actual upper vertex. Cutting the rock clears the marker after reload too.
* **Fixed.** Local cropping could duplicate an edge vertex when the diagram crossed a buried rock. The display rebuilds the visible convex outline in screen coordinates and fills only triangulable polygons. The physics shape is unchanged.
* An open approach during placement is not a guarantee that a bend fits. On the observed journey the Kestrel passed west of D01 while the freight alignment swept east. A 2 m edit near the mine at home exposed a second failure 12.9 m off the recorded trip at a 12.0 m limit. Relocating a stop in an isolated diagnostic exposed a separate excessive bank on the same road. The original save and limits were preserved.


### Leaving to clear a road

* **Fixed.** Marking an obstruction could discard earlier successful waypoint changes. The editor can now keep the draft and set the visor pin in one action. Each exchange stores its own copy of the original drive, including after newer driving samples expire. The first phase of commissioning still checks the current ground, loading stops and obstacles.


### Walking away from the Sun

* **Fixed.** The boots left prints but the player cast no shadow. Changed the Traverse rig to follow glove gestures, stride and the position of the head. The suit relaxes its arms in zoom. Boarding removes the standing silhouette. In survey view it stands on the terrain at the actual player position.
* The first survey test used a fixed 3.35 s delay. A different construction tick left the mast unpowered. The replay now checks the mast power indicator with a bounded timeout.


### Delivery tally

* **Fixed after independent play.** Service displayed “1 loads” and mixed completed loads with partly unloaded pallet counts. The receiving stop now counts only landed pallets during the lift sequence. A pallet in the claw belongs in the total without incrementing the landed count. Checked singular and plural labels on dispatch, intake, production orders and inventory.


### Separate grids and time advance

* **Fixed.** At 2,453 seconds the stopped Cold Cut miner lost 47 W of idle power. Its standalone bank was empty. A perfectly supplied workshop on Grid 01 interrupted a wait with four operations still pending. A targeted wait now checks the circuits of the chosen line or the two freight terminals. Essential power cuts still stop the clock across all grids.
* **Replay correction.** Starting the first crew arrival from scratch went straight from the first ice haul to the final walk to Hearth. The replay now builds the workshop and drives the final delivery before that walk. It also reacquires Kestrel after the work-order test reloads the game.


### Heavy reverse stops

* **Fixed.** The independent driver overturned several times hauling thirteen basalt pallets. A 1,066 kg fixture reproduced a 111° pitch even on level ground braking from 5.12 m/s in reverse. Limiting wheel torque by the loaded pitch margin fixed the flat stop. Two measured trail sections still lifted the front wheels until the controller responded to suspension loads as well. Real terrain can still overturn the rover. Low range and a bank indicator help prevent it. Recovery jacks remain available.
* **Fixed.** The old deck meter used 1,600 kg at full scale. It now reaches full scale at the actual 1,100 kg limit. The course prompt accounts for driving backwards.


### Instructions after signing out a completed batch

* **Fixed.** The independent player made five trips with a 15-case Long Road order. After releasing the row the objective still suggested making the order. The field desk now checks free stock, current receipts, the pack and the truck. It skips active machine rows when suggesting stores. It distinguishes a receiving terminal within 12 m from a pack pickup within 10 m.
* **Fixed.** A P06 waiting for excess generation gives the operator the station number and the full-rate override. Its temporary wait keeps the input and work already spent.

* **Fixed.** While Sam was checking in, a tray on standby suggested turning on grow lights that were already on. Life support now explains check-in, room pressure, pantry space, missing ingredients and time to harvest. The simulation passed 68 life-support checks.


### Field controls

* **Fixed.** The additional ice seams could supply the entire second order while leaving the drive to Cold Cut outstanding. A visit in Kestrel now counts at any of the three ice seams. Each visit stays attached to its actual coordinates. Optional guidance follows a chosen deposit through extraction and haulage.
* **Fixed.** A map change initially sent routine utility scans to the Deposits layer. Deliberate wheel selection now offers comparison. The utility scanner leaves the selected map layer alone.
* **Fixed.** The previous mineral notification lingered after changing channels. A new pulse now dismisses only the previous mineral message. Choosing a different site clears the obsolete range report.
* **Fixed.** A survey could clear an explicit mineral marker 20 m before reaching the mining boundary. Resource tracking now survives the approach.
* **Fixed.** Pointer travel across rows could replace a selection on the way to a different control. The long lists now allow deliberate hover, direct clicks, page controls and scrollbar dragging. Wheel movement stops at the ends. In settings, focus the label or adjust the value directly.
* **Changed after player feedback.** The visor lets players choose how much help to receive. After unloading it defaults to the current order. Prospecting works on foot and from the rover. Inventory has independent hold and quantity controls.
* **Test correction.** At 1280 × 720 an input replay sent virtual coordinates as physical pixels. The prospecting and inventory tests now transform pointer positions through the viewport and exercise the clicked item by its identity.

### Field observation

* **Fixed in the observer.** Holding Shift while clicking an inventory slot only selected it. The observer passed the modifier to the keyboard and omitted it from the pointer event. It now sends the window position, held modifiers and button mask on both mouse travel and clicks. The inventory's native Shift-click transfer already passed at both display sizes.
* **Changed after a missed crossing.** A short run-up leaves the suit too low to cross a sled rail. The first collision with a track during a jump gives a one-time tip on speed and takeoff distance when field guidance is enabled. It observes the collision without changing the impulse, steering or gravity.

### After the independent workshop delivery

* **Fixed.** An early jump could leave the engineer fenced out by a long S12. The running jump remains available. Standing next to an ordinary rail and facing it now gives the engineer a push off the lip. Walls and tall spans cannot trigger the manoeuvre.
* **Fixed.** A breakable boulder could pin Kestrel with no visible explanation. Sustained contact against the direction of drive now shows a warning with the actual reverse or forward binding. The splitter prompt appears only after the tool unlocks.
* **Fixed.** The visor paired a delivered-goods count with the power objective even after the supply test finished. It now switches between mined resources, elapsed auxiliary supply and workshop receipts. The remaining road length also differed from transfer distance. Near a marked freight stop the visor uses the bay, and the cargo screen shows the selected hold’s distance and reach separately from the panel.
* **Changed.** The first trip to a distant mine gave no indication of the next order's needs. The miner cargo page now quotes the next order’s gross demand at standard yields. It makes no reservations.

### Kestrel charging at Harbor

* After unloading five lots of ilmenite at D01, the independent player selected **Charge Kestrel**. Inserting **Retract Kestrel lead** above the other rows left **Power from Kestrel** selected. A second press could reverse the connection. The depot replay reproduced this on the original panel. The connected action now changes to Retract in place and ignores a rapid repeat. The Station and Power tabs show the flow direction. The [repeat check](QA.md#reversing-the-kestrel-power-lead) also caught a false charging message at 0 kW. The live status now explains idle connections immediately.

* The cargo view used the same warning color for a transfer receipt and a payload error. A second confirmation could move the item that replaced the emptied stack under the highlight. The [repeated gamepad test](QA.md#moving-the-last-item-in-a-stack) now preserves the receipt and leaves the next stack untouched. Successful transfers name the destination. The next item shows its mass and the actual free space.

### Changing view after installing a relay

* **Fixed.** A player could reduce the suit display and board Kestrel without a way to recover the gauges from inside the cab. The reduced view now identifies the restore button and the nearby survey mast shortcut. Requested scanner returns, transient messages and the driving instruments [stay visible](QA.md#the-visor-the-receiver-and-the-driver). The tool and rover camera controls keep their existing bindings.
* The crane instruction now explains that the winch uses the suit link. Turning away from the load within the control area is allowed.

### The last drive

* **Fixed.** Even with the complete kit in the truck, a launch apron could report a shopping list when its receiving stand was just over 12 m away. Placement now [marks the receiving stand](QA.md#finding-the-still-loaded-apron-kit), measures it from Kestrel and explains when to rotate the platform or park closer. A missing part still appears as a shortage.
* **Fixed.** The order suggested an observation site without offering to mark it. Choose **Track** on the order panel to pin the suggested shelf and select it on the terrain map. Other ridges remain available.
* **Fixed.** At 0.0 m/s on a rock, the visor offered to dismount, then asked the driver to brake. A stationary chassis in sustained contact with fewer than two wheels down now offers the jacks directly. A free fall does not qualify.
* **Fixed.** An idle six-machine line showed **Set up workshop** back at the desk. Both shortcuts give the tool count when connected. Live job status takes precedence.

### Launch review

* **Fixed.** A preflight manual save could reappear as a new confirmation after the flight. Its visible lifetime stopped when the visor was hidden. The flight now ages those notifications. The save itself remains a preflight checkpoint.
* **Changed.** A player missed two minutes on the mission clock between tower clearance and the pitch programme. The telemetry now identifies the two-minute cut and the move to the next orbit.

* **Fixed in the benchmark.** At 960 × 540 the progress strip obscured the order card. It now uses the visor's scale and the lower edge of the measured card. The construction and flight strips retain dedicated positions. The column for the preset and percentage uses the rendered text width.

* **Fixed in the campaign replay.** On the loaded Switchback return the test driver stopped inside a live freight lane. Two wider waypoints keep it on the shoulder as the ice hauler approaches. Tern still stops for obstructions. [Same-save drive checks](CAMPAIGN_QA.md#lessons-from-the-drive) passed on Low and with drawing disabled.

* **Fixed in the campaign replay.** The driver treated a furnace voltage warning as sunrise and then tried to collect an unfinished freight order. It now checks the active fault, uses the field desk to reset the contactor and requires a completed order before the checkpoint can pass. An interrupted batch and its recovery are shown in the [campaign report](CAMPAIGN_QA.md#lessons-from-the-drive).

* **Fixed in the capture camera.** The Tern jumped at 18 seconds and again during the late cutaway. The camera sampled the dispatch schedule at 4 Hz while the truck already moved between updates. Following the rendered chassis removes the periodic jump. The edit retains each captured Tern frame exactly once per shot. The [motion check](../tools/check_tern_motion.py) covers both Ignition cuts, the gameplay trailer and the showcase.

* **Fixed.** In the High countdown capture the eyepiece stayed at the tower angle as the tracking camera tilted up. Part of the scope rim entered near frame 804 and covered the top of Harrier before the cut at frame 835. Both short films omit this range. The tracking change moves the Blender optic on its bearings, follows Harrier from the moving eyepiece and parks the telescope back on the launch pad. All 104 checks passed in a resumed campaign with drawing disabled and again on High. The [61 m frame](../captures/expedition/launch_tracking/high-015_climb.jpg) shows the nose clear of the rim.
