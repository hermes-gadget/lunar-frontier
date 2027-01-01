# Verification ledger

## Test files

`tools/check.sh` and `tools/replay.sh` remove their own disposable profiles and logs after success. Set `LF_KEEP_TEST_FILES=1` to retain them. A failed check prints both paths. Graphical captures and profiles supplied to `tools/replay.sh` via `LF_PROFILE` are retained in either case. Use an isolated copy when supplying a campaign checkpoint. The headless suite always starts with new profiles.

## South Pole 2.2 • integration

**The release gate is open.** A complete fresh keyboard and mouse campaign through the departure, followed by a cold reload into free play, still needs independent evidence on a frozen build. The older chapter replay and component checks cover different questions. No results below establish human play time or target PC performance.

The command `tools/check.sh --frontier` runs the 178 earlier groups and 27 additional groups. Every group receives an isolated temporary profile. A clipped last line, a killed process or a partial batch cannot certify the complete suite. A Godot coroutine can exit early while its caller still prints a successful count. The visual replay launcher fails when the log contains a script or engine error. Check the expected capture list as well.

| Area | Evidence to reproduce |
|---|---|
| Emergency production | `relief_chain` checks the queued ice wash, incompatible coolant pipe, protected nutrient ingredients, a mixed belt, idle power, depot delivery and a manual restart. Two kits arrive, one resident restarts and one kit remains sealed. |
| Suit and return | `return_walk` covers a 2,250 m return with only 50 seconds of space in the tank. `exposure_ui` checks valve and airlock bearings. `district_watch` checks the kit warning across homes, powered dock fitting and the packing examples. |
| Orders and delivery | `mission_orders` checks the current task, partial deliveries and the previous receipt as the campaign advances. `order_routes` follows the selected control to the press, furnace, cryoplant, freight guide and flight checklist. Changing pages must leave the cargo and launch state untouched. |
| Cooling and production | `thermal_plant` compares the same water charge under both priorities. In `industry_automation`, let an input parcel reach a full press, remove one frame and verify the new output. Let a working cryoplant run out of gas while still hot. |
| Interrupted service | `district_watch` starts a shift partway through a dispatch. Check the oxygen refill, remaining kit charge and duty clock. A genuine oxygen outage must still halt time advance. |
| Arrival, pack and oxygen | `frost`, `oxygen_orders`, `oxygen_plant`, `probe_readouts`, `survival`, `service_projection` check real patches, bills, valves, hand filling, powered water, reserves, exposure, death and converted saves. |
| First utilities | `hearth_entry` checks arrival from outside the rail. `service_projection` keeps the first terminal while the player moves. `oxygen_orders` checks an isolated circuit, flat bank, ridge shadow, overload, a second unconnected array and both forecast links. Verify that Right advances the timeline and a fresh visit starts at Now. |
| Dismantling | `pressure_access` checks new hull breaches, immediate loss, stored air, an occupied hall, stale confirmation and cancelling. Compare the warning against measured loss after confirmation. |
| Construction | `staged_plans` and `section_service` pay for sections of a floor, a station with its water hose, an early belt and a named connection. Deferred machines must still fit. |
| Equipment | `miner_instruments` checks the first shipment, hopper, drive, outlet and rear breaker at two text sizes. Test both shortcuts at the actual machine. `power_instrument` checks the network and timeline. |
| Service | `service_routes` exercises physical access, a stale relief estimate, interrupted power, shade and storage limits. `valve_readout` protects the station dial with a scan, low oxygen and large captions during physical coupling. |
| Dismantling | `move_controls`, `pressure_access`, `hearth_ledger` and `field_drawings` check safe defaults, itemised disconnections and the exact gas charge after a changed estimate. Run the receipt test on a graphical display too, to check the pointer targets. |
| Visor | `exposure_ui` places the low oxygen alarm, radio caption, fresh survey result and valve control on one screen. Confirm the contact clears without disturbing the map pin. |
| Living spaces | `air_controls` and `air_transfer` run the same named control helpers used by the quarters and research chapters. The fixtures supply the starting rooms or parts. One tests the missing cartridge and displaced control, the other checks both paid transfers and reload. |
| First workshop | In `forecast_parts`, compare the first furnace and cell with a fitted factory. Include partial aluminium, reserved handover stock, a working press, suit crafting and explicit methods. Use `plan_methods` to check the same selection in the review. |
| Native probes | Run `python3 -B -m unittest discover -s tests/release -p probe_test.py`. Then use a disposable export. Require a fresh save after the handover, a cold reload and a readable colony. An empty Craft panel and an active batch have different controls. Check actual map frames after the scan. |
| Factories | `thermal_plant`, `industry_automation`, `production_meter`, `section_service`, `plan_methods`, `telemetry` check energy, recoverable waste, automated job choice, metering and staged connections. |
| Sites and expeditions | `investigations`, `survey_equipment`, `district_watch`, `freight_policy` cover instruments and evidence, two homes, supply interruptions, recovery and physical freight reservations. |
| Packaged benchmark | `benchmark_reference` restores the actual Flight 03 resource, including crew and launch eligibility. It must start a paid flight on the first frame and advance its clock. The throwaway benchmark never contributes a campaign receipt. |
| Readability | `console_matrix`, `exposure_ui`, `service_manual` check actions and labels. Use real captures for visual acceptance. |

### Reproduce a visual fixture

Set an empty output directory. This example checks the portable instrument layouts in a small window. The optional late half of `console_matrix` needs a **copy** of a late colony in a temporary profile. The release review must keep these arranged scenes separate from the unaided campaign.

```sh
out=$(mktemp -d /tmp/lf-images-XXXXXXXX)
LF_PANEL_METRICS=1 LF_SIZE=960x540 LF_TRIAL=tests/frontier/console_matrix.gd \
    tools/replay.sh "$out" --quality=low --preview
python3 -B tools/check_panels.py --check-png --expect-window 960 540 "$out/measure.jsonl"
```

## South Pole 2.1 • recovery

The December integration ran all 157 groups in the earlier Frontier suite on `4e38c90`. Three headless trials logged Jolt job saturation warnings. The final group reported 28 checks with no failures. The parent process ended before the last group, so this is a review of the individual results, without a suite exit code.

The instrument update adds focused checks for Atlas bearings, construction groups, Craft, Pack, the crew circuit, research, pressure geometry, freight, grid selection, shift alerts, rail holds, launch readiness and menu focus. Run them with `tools/check.sh --frontier`. The new tests also cover two saved-game boundaries. Resuming a mineral survey must retain the original work order and Back path. A saved engineer crossing an open inner hatch on the first tick must earn one receipt. Tests use disposable profiles.

For graphical component captures set `LF_PANEL_METRICS=1` and use `python3 -B tools/check_panels.py --check-png path/to/measure.jsonl` to inspect the recorded target sizes and text bounds. The visor measures text only. Read the actual pictures as well, especially with the UI at 125%.

Two unaided keyboard and mouse trials informed the opening. A new pilot reached the cabin, recovered from a reversed belt, delivered 12 frames and eight tiles and unlocked Heavy Industry. Two errors while inspecting an older site proposal required a fix. A second pilot on a later revision stopped after two frames and two plates. They looked for a scanner in the bill, then missed the recipe selector in Craft. The bill now offers scans for missing minerals and Craft labels the illustrated recipe controls. Both trials used isolated display captures on Low. Simulation stops between input batches, so these observations cannot establish human pacing.

The field replay also found a hatch crossing on the eastern approach to the third district that landed exactly on the cabin boundary. The air model treated it as being inside while the order missed the crossing. `districts` now tests that exact position. `hearth_entry` exercises walking through the commissioned lock. `bill_scanner` checks keyboard and mouse targets, returning to Craft, restoring the bill and keeping the player's own pin.

The command `tools/check.sh --frontier` runs the isolated regression groups. `python3 -B tools/frontier.py --landings --quality headless` exercises the opening from both landing directions in all five districts. These are scripted checks. A fresh independent campaign through Mars, reopening the same colony for free play, native hardware tests and human campaign timing remain separate release checks.

## Expansion 2.0 • first integration

The [release report](RELEASE_QA.md) separates native package checks, the first-play controller run, the Low campaign and the additional paid flights. See the [scope table](RELEASE_SCOPE.md) for tested mechanics, costs and limits.

**5d49d39 release.** All 133 headless Frontier groups and 19 Python tests passed. Three accelerated runs reported Jolt job-capacity warnings. The paced repeats passed 127 checks with no warnings. Extracted Linux binaries covered a new campaign, a campaign before departure, Flight 03 through the autosave and a separate Chapter 001 replay. Each was checked after a second process loaded the profile.

**Frost Basin · two cold loads.** The pilot's 03:55:43 save passed 11 checks on Low with virtual controller input. The 04:05:43 save passed 15, covering a pinned shipment ahead of Programme, the capacity reading, the power forecast and the completed liquid oxygen objective. The first attempt opened the pinned list and toggled tracking in a disposable copy. The repeat selected Programme below it using the original save. Grid 002 had 19 connected Sundials, 87.4 kW of installed peak and no generation until the ridge shadow cleared.

**Power at night.** An independent controller run in Frost Basin showed 0.0 kW of generation and advice to add only 33.6 kW for a 75 kW trial. The two new capacity assertions failed on the previous version. `industrial_power` now passes 140 checks including an isolated source, a disabled tracker, a ridge shadow and an orbital receiver between passes. On Low at 1280 × 720 the operator’s unmodified 03:48:11 save showed Plant 092 on Grid 002, 0.0 kW live, 41.4 kW connected peak and 33.6 kW missing. The oxygen page separates the production target from the optional storage step. The first read before grid dispatch correctly showed Measuring supply. The replay waits for the grid to update.

The blank wall in `survey_prints` expected 14 prints after the fifteenth was added. The corrected fixture checks the title at position 15, the three earned prints and the hint for the first field log separately. It passed 307 checks. The objectives fixture passed 258.

**Salvaged fluid.** A paid sandbox tank holding nine water left an unusable field case on `6c18d1a`. The first reproduction failed on the missing buttons. The updated `case_salvage` passed 40 checks headless and 46 on Low at 960 × 540. These included a real quick save and reload, a full or incompatible tank, an inbound pipe claim, a rejected stale quote, two units accepted out of nine, one drained, the remaining six recovered and removal of the empty case and its pin. `drain` passed 37 on Low including four unreserved water at a purifier with an active queue.

**Surface service.** `surface_service` passed 615 checks on Low at 960 × 540. A staffed sandbox home was put in the free-play state with staged supplies to exercise every customer's handover, partial and complete saves, the six-job rotation and the physical wall print. Prior counters up to 80 still reference their original open orders. The separate [campaign replay](CAMPAIGN_QA.md) manufactured the first two orders. The catalogue check follows input dependencies from hand mining, examines all 89 building bills and checks for a path from all 240 manufactured or extracted items to a customer or an equipment use. Its first version missed hand mining of silica before the miner unlocks. The current check uses the actual hand-mining rule.

**First Breath film.** The local 36.8 s MP4 passed `tools/expedition_reel.py --verify` with 1,104 frames at 30 fps, 28 gameplay shots and no repeated frames across 980 within-shot comparisons. Source clocks advanced by two physics ticks per frame. The largest frame-to-frame change in camera displacement was 2.13 mm in both Kestrel shots and 1.05 mm on the train. Loudness measured −13.7 LUFS with a −1.8 dB true peak. Re-recording just the line via the release CLI produced all 48 exposures and passed 102 checks. Timing verification cannot establish smooth performance on another PC.

**Service trials.** `port` delivered four paid flights using stock fixtures and replayed the fourth without an extra receipt (31 checks). `service_trials` passed 123 headless and 129 on Low at 960 × 540 with 125% UI. Constructed histories exercise the time limits, complete and partial payments, expiry, replay safety, a removed pad, a second pad, overlapping attempts and malformed records. The real paid Mars save passed 84 checks with a controller at 1280 × 720 and the second surface contract passed 82 headless. Reading the trials advanced only the normal port clock. All 128 archived campaign saves still passed 4,980 checks. The two-pad and triple-watch time targets remain provisional until tested in a full production colony.

**Orders and extraction.** A Low gamepad replay at 1280 × 720 on the `drive_test` checkpoint passed 36 checks, including six captures of the haul, borer and removal controls. The `nickel` chapter with completed output passed 30 headless checks. `industry` passed 304. A separate copy of the pilot’s Northglass arrival and the ready site passed 25 checks each. The two-era estimate gives 4 nickel and 2 zircon. Through Mars uses 7 and 3. Both screens show the separate 8 and 6 machine goals at arrival.

**Survey series.** `survey_prints` collected the fixtures in reverse serial order and used a gamepad at every threshold. Low at 1280 × 720 passed 313 checks, including the seven captured proofs, the room mesh, taking prints down and restoring the last one through F9. Headless totals were 306 for the series, 673 for cabin geometry including all separations, 88 at the room desk and 847 at the lab. These fixtures simulate the 80 site visits.

**Packing order.** `collect` now checks One trip, Collect and Load in sequence before operating the rover deck. The 71 checks passed in a clean copy and again in the working tree. The old replay stopped one row early after One trip was added.

**Version boundary.** `frontier/bootstrap` restored format 1 files to a recognised slot and both recovery paths after the initial sweep. A new Archive instance retired those three copies on the next activation. It preserved a separate backup and an unknown format. Both generated desktop readmes describe the repeat behaviour. The same test covers all 27 interrupted layouts of current slots.

`frontier/specimens` passed 847 checks in the integrated tree. It files all 80 serials, checks title and text uniqueness, follows the last lead from search to an actual scientific instrument and exhausts the instrument category. An older archive keeps every surveyed coordinate and only verbatim repeats receive new copy. The test also checks the original input dictionary for mutations.

**Northglass approach.** On the field pilot’s saved slope, 389 ticks at full power moved Kestrel 29 mm. Its roll was 1.2° while total tilt was 44.4°. Two tyres had contact. The same copied colony passed 773 checks at 1280 × 720 Low with controller events. Both views showed the reverse binding and a six-wheel contact diagram. After jacking, all six wheels touched but the climb remained blocked. Reverse cleared more than eight metres and dismissed the warning. All 28 sampled driving measurements on the isolated change matched the previous controller. The integrated clearance, road clearance, jack and low-step tests passed 57, 50, 56 and 44 checks. The accelerated jack run logged a Jolt job pool wait. Both jack and step tests passed again at ordinary physics speed without that warning.

**Raised entry.** Updated the standalone Hearth console to call the shared approach geometry and check the deployed tread is solid and extends beyond the threshold. The clean import passed all 35 panel checks.

**Local light levels.** In a furnished pressure room the task lamp kept the same energy and remained lit across all four tiers. Its visibility range increased at every setting and local shadows appeared on High and Ultra. Room desk passed 88 checks, interior geometry 196, independent graphics 24 and general options 304.

**Transit geometry.** A standalone staging fixture had no road-clearance dimensions. Its first refresh stopped at the docked Tern. Supplying the production road definitions restored the full test. It now asserts that the collision box on the Tern matches the dimensions used for an unloaded district. The clean import reports `Transit staging OK`.

**Remapped scanner.** All 165 `field_shortcuts` checks passed on the merged code. The eight key and gamepad layouts cover held input, cancel, release, key repeat, display hints, seams and the source of a real stock search. `handbook` passed 501, `manual_lookup` 170, `field_dial` 22 and `quick_build` 36. In a separate accelerated run Jolt briefly exhausted its job pool in `ankle_steps`. It waited and passed all 44 checks. The clean import and previous ordinary-time runs had no such warning.

**Independent graphics settings.** The first test failed eight checks. Low and Ultra rock detail both drew 52 batches on Low terrain. With separate controls, the same camera now draws 52 and 382 batches without rebuilding terrain or changing nearby collision bodies. All 24 checks passed, including changing the lighting before Kestrel exists and steering with hidden gloves. The Low rollout replay passed 21 checks with a downward look at the yoke, gloves off, then gloves on. The grip rig passed 1,262 checks. Clasts, ankle steps, geography, caverns, roadheader, clearance and rover order passed 50, 44, 757, 1,743, 145, 45 and 204 checks. The sandbox berth regression now compares each debit with the actual inventory loss and accounts for the cartridge as 300 gas units. It passed all 95 checks in the clean import.

**Depot quote.** The clean suite exposed an obsolete unpadded depot name. Capturing the actual Tern quote showed `Depot 005`, 100 ore and the one drive kit still in stock. The corrected `transit` regression additionally checks the full receipt source and the unchanged pack and depot before commissioning. All 73 checks passed against both the working source and the isolated import.

**Desktop package comparison.** An earlier local test export contained different revisions of the guide in its two ZIPs. Comparing their manifests with the new check rejected that pair and named only `Guide/FRONTIER.md`. All five `tests/release/package_test.py` cases passed, including changed data of equal length, an extra ZIP member, a missing guide and a launcher without execute permission. Both native launchers and startup instructions can differ.

**Interrupted replacement saves.** Before the change, retrying a save recovered solely from `.part` left no fallback. The original assertion fails if the user then loses the replacement. With the change, `frontier/bootstrap` preserved the selected copy byte for byte in all 19 readable layouts out of 27 combinations of missing, truncated and good primary, previous and temporary files. A deliberately obstructed rename returned an error with the temporary file intact. `frontier/manifest` passed 46 checks and `visual/continuity` passed 31, with all 14 jobs dispatched at quit. These are file fault tests in private Linux profiles.

**Control lookup.** The full handbook passed 501 checks, material lookup passed 170 and field shortcuts passed 53. Sixteen searches use the same text input as a player. “Jump” reaches the foot controls, “turn left” reaches projection controls, “back” reaches menu navigation and “hide HUD” reaches the visor.

**Field bindings.** Nine suites passed 876 checks on the merged source, including 53 targeted shortcut checks. A paid Mole, an active construction projection and the walking controls all received real Godot input events. Rebinding walking to C, T, Delete or a number no longer opens a second tool or changes slots. Arrow travel can pass a projection without moving its target. The tests include keyboard repeat, both radial paths, synthetic controller input and the displayed gradient modifier.

- **Ankle-height rocks and suit reference** • `frontier/ankle_steps`, `eva`, `posture`, `clasts`, `handbook`, `flight_pack` and `pack_binding` passed 44, 57, 29, 50, 485, 1,325 and 20 checks. The field pilot’s 12 cm stone at Frost Basin (seed 798855) reproduced the stall from both directions. The same live physics route now clears it. A low beam, pack obstruction, cable and wall still block passage. A second checkout repeated the 180 physics checks without forcing the timestep. The handbook found the reserve instructions using “auto-land”, “autoland” and “flight reserve”.

**Site instruments.** Integrated `site_instruments` passed 92 checks. The Low 960 × 540 run at 125% in the paid `ore_arrival` colony passed 94 on the isolated change. With no source, Survey cannot store an invisible aim lock. Above open ground, an approved support is a support. A reachable port is a connection. Compared 24 grade and orientation combinations with the sampler. Passed 482 field manual, 170 lookup, 89 field drawing and 15 height checks and verified the three-vehicle atlas. Corrected the flight diagram to follow the variable reserve, including unlimited fuel. Offline catalogue regenerated with Water ice and checked against 363 recipes and 244 materials.

**Protected excavation.** Reproduced buried rescue cargo after restore and a paid conveyor, depot and freight route losing clearance. Integrated `earth_access` passed 112 checks covering both case types, tunnel underpasses, elevated Switchback supports, Tern, trailer and spoil accounting. `earth_rim` passed 23 at the far north edge, including a cold load, power loss and finishing outside the streamed area. Passed 145 roadheader, 53 hopper, 1,325 suit flight, 94 pressure access and 45 vehicle clearance checks.

**EVA pack landing.** With 5 kg aboard, 39 seconds in the tank and Jump held, the old fixed trigger emptied the pack at 124.81 m and the suit hit at 20.13 m/s. The same control path now lands at 1.25 m/s with 3.87 seconds left. The headless regression passed 1,325 checks. The 960 × 540 Low run at 125% passed 1,332, including a quick save and reload during descent. Both runs exercised an elevated deck under an overhang, a missing deck, forced drift arrest, reservoir selection, cargo refusal, hover cost and manual cutoff. A 648-case flat-floor sweep covered 30 / 60 / 120 Hz, up to 90 kg, vertical speeds from −6 to +6 m/s, drift to 12 m/s and heights from 2 to 853 m. Maximum contact speed was 5.40 m/s from an already fast fall 2 m off the deck. This cannot guarantee safety across a cliff. Also passed 170 manual, 23 passage and 29 posture checks, with one known Jolt job queue warning. The packing chapter requires the clinic checkpoint. Starting it at First Breath hid the later kits as intended. It passed all 27 checks from the preceding colony.

**Tunnel tile edges.** At the outer four corners, `earth_edges` passed 621 checks through cuts, streaming, restore and repeat excavation. The original dense probe missed floor or ceiling in 308 of 51,040 vertical rays. The repeat missed none. Integrated regressions passed 1,743 cavern checks on 189 paths, 757 terrain checks and 145 powered roadheader checks.

**Control diagrams.** `frontier/settings_readback` on integrated Low, 960 × 540 at 125% passed 3,498 checks. The test remaps a real descent skip, swaps a keyboard and a gamepad binding, exercises fixed controls and the inventory shortcut, checks the visor against a selected colour pair, saves settings and discards another change from pause. The isolated change passed 3,498 at 1280 × 720 and 3,723 at 1024 × 768. `pack_binding` and the options suite passed 20 and 304 checks. These are injected events on Linux Xvfb. Physical gamepad feel is still unverified.

**Hearth material balance.** `hearth_ledger` passed 61 integrated paid-sandbox assertions. A 300-unit cartridge is recovered once, 236 after expanding into a corridor cannot fill a cartridge, and a free build yields none. Coverage includes older receipts, a changed quote between confirmations, repeat installation, Undo and dismantling a selection. Also passed transactions (92), commission and pressure access (94 each), refits (51). In the isolated change, Low 1280 × 720 and 960 × 540 at 125% each passed 79 checks. The ordinary east route passed 49 and the small-screen airlock run passed 69.

**Nadir.** `frontier/touchdown` starts a fresh campaign, watches the entire landing and scans on foot. 5,620 checks cover braking, engine alignment against the four imported bell meshes, cutoff, reduced motion, pressure reserve, the first-person handoff and the 320 / 1,760 particle limits. The full spray ended within 0.33 mm of the sampled terrain on the Landing Bench. A Low 960 × 540 capture sampled 19 frames across the three views, including the skip control, the last metre and the two-second hold. Regression passes included 12,463 launch plume, 217 support, 160 flight view, 94 commission, 18 cold start and 1,837 district checks. The 1600 × 900 Forward+ High approach was also inspected on software Vulkan.

**Archive selection.** Before the fix, a mouse path from Manual 02 through several rows to Save wrote Manual 06. On the integrated source, `archive_targets` passed 269 checks at 1024 × 768 and another 269 at 960 × 540 on Low with 125% interface size. Two new campaigns exercised clicks, a pass over the rows, controller and arrow changes after hover, cancellation, confirmed overwrite and load. Slot 06 remained byte-identical. Slot 02 restored the second seed, district and elapsed time. Its fallback matched the first file byte-for-byte. The isolated 1280 × 720 run also passed 269.

**Exit paths.** A controlled two-bay test first dropped the occupied side from 100% pressure to 50% by undoing its shared wall from the other side. `pressure_access` now denies the removal and checks pressure, paths and stock. `lock_access --large` on Low at 960 × 540 used a paid sandbox fixture with starting stock and a deliberately buried approach. The operator placed the lock by hand, cleared the ramp, entered the filled bay, received a warning on Undo, left, recovered all 300 air units and removed the dry panel (69 checks). The staged 14-case group completed through Upper Deck, including 190 checks from the empty landing to frame delivery. After the last-step adjustment the separate commission, pressure and lock tests passed 94, 94 and 54 checks.

**Programme links.** `objectives --fresh --large --matrix --plates` runs the actions for all ten states of the order book (258 isolated checks) on a disposable colony with each era selected in turn. An independent 4:3 rendering sweep exercised the same screens, including hit areas (366). A new game with changed bindings passed 73 checks. On the unedited Frost Basin save at 7,462 s, `objectives --large` reached both mining kits, crew and shipment from the current jobs (43 on Low at 960 × 540). A separate 30-check Low run from 3,266 s opened the crew circuit and spent the single listed cartridge. `objectives --paid` checked pad 157 with both service and transfer saves. The second launch was clearly identified as a prerequisite. The third was cleared. The keyboard and controller paths stopped on Launch with the tanker and both 24-unit liquids intact (48 and 60 on Low, 36 in the second-flight headless recheck).

**Relay construction.** A paid continuation of the rail colony completed the Robotics job and recorded a mast. On Low at 960 × 540, `relay_field --place` (74 checks) looked down at the ice store 1,064 m from home, then tried two positions at camera 082. The west anchor reached empty depot 161. Its range instrument found the stock at 028. The east anchor spent one frame and two wires there. Operator cargo was unchanged. Saving and reloading kept the new site and returned control to the pilot. A second run at 1280 × 720 passed 74 checks. Companion runs from Landing Bench and Frost Basin covered unresearched, EVA, unpowered and missing-store states. The 12 isolated relay, ground, design and interface cases passed 3,350 checks before the compass. The revised camera cases and stock, console and channel rechecks passed 302.

**One-off loads.** On the independent Frost Basin colony at 3,266 s, `crew_reserve --supply --large` (22 checks) and `field_trip --large` (30) supplied the crew on Low at 960 × 540. The first cleared the cartridge pin. The second left one cell on the visor and requested zero items from the collector. A manual edit to two cartridges stayed on the reusable list across reload. `packing --large` at the standard clinic reviewed all five examples in the same format, changed a quantity with the controller and reopened the 45 kg kit without doubling it (39). Headless manifest, transactions and field console passed 238 checks. The landing-to-Kestrel script first compared the visor name with the serialised row label. It now checks the serial, coordinates and site name separately and passed all 204 checks. The field guide, topic lookup and freight objectives passed 693 checks.

**Spaceport watch.** `service_replay --watch` reuses the standard colony's unedited `transfer_order` checkpoint. The active route was cell 026 to depot 028, with 40 earlier orders. Both the headless run (63 checks) and Low 1280 × 720 (97) installed one paid set after five requests, with two real solar alerts and two 30-minute limits. The original pilot made 25 requests for five minutes on this order. This comparison measures interaction cost, not factory speed. An idle cryogenic line then stopped the watch within 90–95 simulated seconds. `--refill` returned on foot to the purifier, electrolyser and cryogenic plant, queued the two liquids, walked home and interrupted at nine units of oxygen by gamepad. The resumed watch stopped with one paid tanker and 24 units of each liquid. A reload left exactly two flights in history. Headless 83 checks and Low 960 × 540 at 125% UI 118. Loaded-pad navigation at 960 × 540 with 125% UI passed 36 checks. Twelve focused suites passed 3,257 checks in isolation, including a full store competing with a closed branch, the 110 m boundary, an unpowered tank, a hall cut, the 300 s crew boundary, a dry line, preloaded automatic inspection and sandbox refunds.

**Cargo quantities.** At the Frost Basin pilot’s 5,730 s checkpoint, X → down → A at depot 014, right stick then left trigger gave 9,998 for 25 basalt. `stack_step` now reads 24, distinguishes the eight that actually fit, and moves three of four plates out, then two of three back. One remains in the depot through the final save check. Headless 18 checks and Low 1280 × 720 at 110% 22 checks. Six separate suites passed 380 checks covering controller, mouse, Ctrl+A, minus, coarse step, numeric entry, reserved stock and queue changes.

**Road clearance.** The independent Frost Basin 4,680 s checkpoint left Kestrel 0.1 m off the centreline, 15 m from the first bay. `road_apron` held one paid basalt parcel, checked the named exchanges, pinned the rover, saved and cold loaded, then backed the rover off the road and saw the original Tern complete the 334 m run without a second debit. Headless 24 checks, Low 1280 × 720 and 960 × 540 each 31. The isolated 50-check yard covers bay occupancy, safe shoulder, separate levels, diagonal cab, blocked outbound and loaded return, a trailer, save boundaries and exact receipts. Sampling without refinement failed three checks, including forward creep. Refinement reduced the largest measured speed drop from 0.818 to 0.218 m/s per 0.2 s step from a 13.5 m/s cruise. A 1,382.6 m ice service then delivered 48 ice. The scripted pilot initially drove at the oncoming Tern. Waiting for the single lane and approaching the parked rover on foot cleared it. The next run reached the lab (43 + 38 checks). A separate 52-check return run brought two frames back after unloading the ice. Twelve focused suites passed in a separate checkout, including the service diagram, freight return, block signalling and route recorder. The road check covers Kestrel and its trailer on Tern roads. Moving pedestrians and other autonomous lines are outside its scope.

**Launch and Mars transfer.** Isolated staged source passed 160 camera and clock, 23 spaceport, 35 live factory and 28 facility access checks. The third paid flight from `transfer_fuel` passed 128 more on Low at 1280 × 720 and 125% (`orbital-cam01`). Reviewed 17 frames including ignition, ascent, capture hardware, both LOX and hydrogen counters, the live gallery, engine burn and the current colony. In the separate camera checkout, all three paid services and a fourth supply run were exercised. The 720p Low fixture passed 169 checks, including abort, retry, hidden layers and restoration of a nondefault mask. An artificial abort before either exposure was rendered left two GL warnings on exit. Rendering both exposures and the ordinary paid paths closed cleanly. The three Vulkan High frames (`flight_high2`, 27 checks) predate the final culling and tail falloff adjustments.

**Frost Basin workshop and service crossing.** Reopened the 3,987 s colony and walked north under line 041, then saved while tucked, reloaded and looked down from the mast (`pipe_span --under`, Low 1280 × 720, 24 checks). The saved 1.12 m posture reopened within 1.4 mm of its old height. Headless `suit_span` with shadows sampled 2,698,909 posed vertices going north and 6,812,780 at the obstructed elbow (`--east`). Closest sampled gaps for helmet and rucksack were 140 and 135 mm northbound, 21 and 182 mm at the blocked joint. This is discrete sampling of this route. The two fixtures passed 8 and 7 checks. The supporting posture, gear, manifest, radio and first landing tests passed 29, 23, 20, 14 and 18 checks. The accelerated gear case emitted the existing Jolt job warning. At ordinary speed all 23 passed with no warning.

The original 4,445 s Tern kit save reproduces the misleading 011 → 022 trace. On Low, `oxygen_trace --tern --large` confirmed all four active parts belong to 022 and the primary action preserves the old pin (18 checks). The oxygen order covered buffer, delivery, active batch and completion (21). Supply and reordering regressions passed 54 and 50 checks.

**Grid watch and shift timeline.** `grid_watch.gd` reopens the standard `transfer_order` checkpoint and walks back to Hearth. An ordinary 30-minute shift (`--standard`, headless, 47 checks) took five requests to reach the next solar warning. The controller chose Grid watch from the same save on Low (960 × 540 at 125%, 42 checks). One request, 30 circuit projections. Both reached 51,421.1 seconds on the mission clock after 1,547.8 seconds and 11 completed jobs. Both accepted an early stop. No materials or time added by the fixture. The 1,569 daylight checks include depleted storage before and during shade, adequate storage, missing forecasts, a heat trip with and without a powered radiator and a 3,600-second comparison of the chart against production rays. On the same external EVA save, `watch_console.gd` passed 18 checks at 960 × 540 and 125% using mouse, keyboard and controller events. Three panels including a 60-minute interval fit without paging. Related suites passed 94 commissioning, 1,055 load control, 62 return walk and 14 field radio checks.

**Continuous standard campaign, Low.** [Recorded route and timings](CAMPAIGN_QA.md). A 128-chapter clean run on a097b7a reached the Mars transfer at 15:57:40 colony time and ended two surface contracts later at 16:23:03. 5,580 replay assertions and 672 images. The separate reader on the later tree (`audit-steady02`) passed 4,980 checks and rejected three negative cases. All 127 save handoffs matched. The replay used accelerated time. It does not predict unaided play time.

**Low tyre contact.** Compared the same Kestrel at rest, on the jack pivot, under a lamp and moving. The vehicle checkout recorded 26 live checks (`shade-a`) and 76 on rendered transforms (`tyre-render-b`). In the integrated project, `tyres-inc01` passed 56 contact, 56 jack and 45 clearance checks. The unthrottled jack case emitted one [Jolt job wait](#t01--isolating-the-jolt-warning). Repeating all 56 jack checks with the real-time clock capped at 60 fps (`jack-real01`) passed without that warning. The shaded contact is cosmetic and the physics tests run independently of it.

### The first freight run and the crew channel

From the independent pilot's unedited Frost Basin save at 3,391 s, open the objective with a controller, read both guides, compare road and rail, add only the Tern kit twice, then save and reload. The list contains two depots, two exchanges and one drive kit. The pack is unchanged. `freight-view02` passed 47 checks in 960 × 540 Low at 125% UI. `freight-serv02` opened Line 73 directly from a completed objective at 1280 × 720 Low (12 checks). Review caught a reversed arrow on empty returns. `freight-check04` follows a paid Tern through a blocked 2/7 delivery, reload, unloading and the empty return. It also checks a passenger-only train and exact bills for the route kits (41 checks plus 20 packing archive checks). The gallery packing test requires Beneath the Surface. An initial run from an empty profile stopped at its locked gallery row. Replayed with the unchanged clinic checkpoint at 15,044 s, `freight-list01` passed all 21 checks. The complete manual and lookup suites passed 482 and 170 checks respectively (`service-book01`). `freight-goal03` included return cargo (236), route records (373) and rail interlocking (153).

At 3,266 s in a second pilot save, `crew-hear01` supplied the last cartridge using a gamepad and recorded both calls and the first subtitle at 960 × 540 Low (21 checks). `sun-radio02` exercised local shadow rays (1,553), observations (14), audio playback and timing (129), the three stations (36), lifts (487) and the mess (337). The first isolated radio test left buffers active on exit. The corrected test stands down the mixer and lets the real audio clock release them. Output used the dummy driver.

**Kestrel, interrupted survey and rim recovery.** Replayed two unmodified Frost Basin saves in separate profiles against the integrated tree. At 1,943 s (`bank-integrate01`, 48 checks) stopped the pump, cancelled, retried, righted from 54.5° to 10.7° and drove 12.01 m with the full 90 kg. Measured 0.337 m of lateral settlement and at most 11.6 mm per step in the controlled lift. At 1,682 s (`drive-extend01`, 40 checks) dismounted, rejoined the drive and extended 60 points to 63, 353.29 m to 371.31 m. These runs were headless. The vehicle worktree also exercised the same incidents on Low with both 960 × 540 and 1280 × 720 layouts, 69 and 59 checks respectively. A separately paid service run kept the original 683 timetable path points through an edited survey and reload, delivering 48 ice and 2 return frames (67 checks). The nine integrated `rock-bank01` regressions cover a live obstruction at 44.7% lift, ice grades, route records, driving, collisions, clearance, manifest, hitch and towing (775 checks). A support sensor can read one contact during the pivot. This does not imply all six wheels stay down throughout the lift.

### Large-shell cost and archive equivalence

Replayed 420 seeded layouts against the enclosure solver in `9331ee7`, including 1, 2 and 4 m edges, shifted origins, partly open roofs, shared partitions, stacked storeys and distant sites. 44,520 comparisons agreed for cell membership, ownership, shared sides, which rooms leaked, exact volumes and point lookups. A leak marker may move along the same opening to the centre of an unsealed span. `pressure_grids` adds 546 checks including gas and temperature through subdivision, recombination, venting and save/restore.

The 64 × 64 × 12 m fixture now visits 768 blocks and keeps all 12,288 original atmospheric records. The crew can keep 223 ordinary panels seated while converting one into a docking wall. All 224 seals and their removal were checked. Low 960×540 with 125% interface passed 78 checks through survey, purchase, lock installation, refill and gas recovery. The headless runs passed pressure 87, layout 72, refit 261, console 51 and scale 45.

A second comparison used the same timed fixture on both revisions, with the empty shed already visible in both. Three runs each in interleaved order. Fresh quote plus confirmation fell from a median 276.1 ms (196.3–372.7) to 55.0 ms (54.3–81.8). Confirmation, stock exchange and model refresh alone fell from 209.0 to 38.4 ms median. All six passed 45 checks each. These are CPU wall times under concurrent development loads in the headless engine. A short hitch remains possible on a very large refit.

### Landing piles in Frost Basin

A pilot landed Hearth on rising ground. Its ten pads sat 0.45–1.75 m clear, and all six C02 pads sat 0.59–2.09 m clear. Reused the GLB contact survey in `assets/footings/contacts.json`. `landing_piles` passed 217 placement checks including a collision ray under each seat, all four yaws, changing terrain, a bearing deck and removal. Habitat model and collision 288, commissioning 94 and furnished room 76 also passed. Replayed the pilot’s gas refill and crew arrival after fitting the legs (12 headless checks). Captured the unmodified 3,167 s colony on Low at 960×540 with `bearing_view` (26 checks), and the same three views at 2560×1440 High on software Vulkan with a separate review harness (six checks before the per-foot assertions were added).

### First crew pressure diagnosis

`crew_reserve` replays two separate field saves. At 3,167 s the furnished annex held 138 of 200 units and the old menu offered a second bed. Three assertions failed. Low 1280×720 passed 22 checks showing the missing 62, one Gas cartridge, the field method, a jump to Air reserve and a second path from the empty station. A 540p run at 125% passed 21 checks before the default recipe switch. At 3,266 s, `--supply` passed 12 headless and 18 graphical checks. The operator spent the newly made cartridge, admitted Inez and kept the watch, cargo and roster over a cold reload. The independent pilot also solved the shortage with the field recipe and reached Connected Settlements.

The controlled `crew_dispatch` fixture passed 24 checks including remote marking, a 224 unit shortfall, two and three tank parcels, a spare oxygen cartridge left untouched, live pressurisation and staff returning to duty. Housing, crew lifts, pressure, commissioning and return walk reported 36, 487, 87, 94 and 62 checks.

### Crouch at a high service crossing

In a 3,015 s Frost Basin save, Jolt classified the contact 1.87 m above the pilot as a ceiling and produced a simultaneous terrain contact. The old wall-only branch missed it. The initial `pipe_outlet` replay failed both obstruction assertions. At Low 720p the correction passed all 12, from holding the stick into the hidden pipe through a jump attempt, LT and a 2.49 m walk into the clear. A stand-alone 2.004 m centreline fixture also failed the hint before the fix and now passes 20 checks including the reverse cable and rescue controls in three runs. Clearance (45) and line fitting (38) passed. The fixed-clock posture reruns intermittently reported the Jolt worker wait already reproduced in T01. It did not appear in the Low game replay.

### District comparison and archive continuity

`tools/lf --headless -s art/ui/landing_sections.gd -- --check` confirmed five sets of 201 samples taken at 20 m intervals across each original landing. Low 1280×720 `front_panel --archive` passed 1,987 checks after integration. Confirmed Hollow Highlands, seed 885564, on the landing and warm Continue screens. The isolated graphics pass also verified 668 checks per configuration on Low 960×540, 960×720 at 125%, 2560×1080 and High 2560×1440 Forward+ on llvmpipe. Checks include stale profile rejection and moving the preview without moving the committed landing.

### Supply trace through one complete oxygen order

The independent Frost Basin pilot supplied the unedited 2,909 s Manual 06. A new `oxygen_trace` replay first failed six checks. Machine 022 had both seals, waited for one oxygen and ran once. The trace blamed first an empty press then an electrolyser and eventually reported a shortage after completion. Replayed through the console with pad events, watching two seals and one oxygen enter the batch and four cartridges arrive without a stock grant. The corrected trace passed 18 headless, 27 at Low 1280×720 with 110% UI and 27 at Low 960×540 with 125% UI. Rechecked 27 at 540 after final label casing. The five standard groups for supply tracing, finite orders, reordering, buffer relief and initial recipes passed 54, 516, 50, 36 and 32 checks. Includes partial delivery, paused parcel, blackout, cancellation and continuous mode.

### Boarding Kestrel on a small screen

`drive_labels` boarded an existing Kestrel in campaign, used both analogue triggers and the steering axis, verified that stick Y gives no throttle, changed camera, rebound the four directional keys, tried 125% interface size and dismounted. Local runs passed 17 headless checks and 80 each at 960×540 and 1280×720 Low. The 540-line visor now draws secondary text at approximately 0.583 of design size, up from 0.5. The 720-line default remains 0.667. Verified the cockpit, chase and restored survey mark at 540 lines with `ride_pin` (40 checks) and a 100 m recording with a restart in motion (20 headless). These are injected game events on Linux. Physical controller feel still needs target hardware.

### Two-way freight

The isolated snapshot `backhaul-ledger03` passed 11 test groups with 792 numbered checks. Compared with the committed files, only three documentation files changed after staging the snapshot. This rerun supersedes a Bash error from editing the active runner and a temporary visor parsing error during the next change.

- `backhaul-tern02` passed 57 checks on Low using the unmodified resupply save from the ongoing standard route. Set the ice limit to 238/240, spend the driven route's one hauler kit, send 48 ice and collect two existing frames. Pause departures and save with both aboard. After restore, both frames reached the mine. The 1,382.6 m route logged 0.544 t and 859.55 kJ across the two legs.
- `backhaul-rider01` passed 126 checks on Low with a controlled construction inventory, live traction and a seated passenger. The train moved 14 wire, returned 12 ice and left three at pickup. Metered work was 278.4 kJ. A second Godot process (`backhaul-resume01`) passed 11 checks from the paused mid-trip checkpoint, including the actual passenger destination.
- `return_freight` covers two simultaneous Terns, metered limits, mixed rail loads, wrong-fluid tanks, mid-route edits, recall, corrupt manifests and a blocked home station. One separate drawbar stress trial reported a non-fatal Jolt job-queue warning.

### Equipment before departure

- After the pilot advanced to Water and Air, `seam-ship04` repeated 71 checks at Low 960 × 720 with 125% type. The same seam was now usable. The kit combined with an existing list, stayed idempotent on a second visit, equipped the miner and restored with the map pin. The suit workshop's ongoing field-frame order was accounted for in the inventory comparison.

- The independent Frost Basin pilot drove 752 m for water ice before its extraction era. The original Manual 06 at 1,943 s now opens a kit at that same seam. Low `seam-lock03` passed 71 checks, including the price, active unlock, real pulse, map, key and controller paths, and mouse hit areas with extra rare returns.
- Low `ice-outing02` at 1280 × 720 passed 38 checks. Starting with the pilot's unmodified 2,438 s return, the player installed a miner on natural ice, a bank, one power line and one cell via normal controls. Its 37 kg debit matched exactly. One batch took 14 seconds at 1.42 kW. The player collected 11 kg of water ice, then saved and reloaded with 0.934 kWh left before the reload.
- `miner-gallery02` passed 226 checks on a new paid sandbox, including mouse access on all eight materials, dual-bank pricing, a tracked order and cold restore. `industry` passed 291 checks including all eight first batches powered in darkness. Other merged coverage includes Survey, the full field opening, manual, material lookups, transfers, manifest, field dial and accountancy.

### Named hotbars and quick selection

- Merged Low replay `dial-projection01` at 1280 × 720 with 125% type passed 283 checks. It covers a ten-piece set, a new projection, trigger changes, a rebound key, controller assignment, direct mouse selection and clearing without changing a crossed slot.
- `dial-label01` at 960 × 720 with 125% type passed 115 campaign checks including empty and duplicate names, a locked reactor, a retired design and a replacement. The normal walkthrough and practice dial passed 482 headless checks. Material lookups passed 170.
- `hotbar_records` passed 42 archive tests. The earlier Frost Basin save retained the pilot's inventory, tracked parts and line upgrades over two new saves and reloads in `post-dial-belt` (32 checks). Keyboard and gamepad tests use injected events. Physical controller verification remains open.

### In-place line upgrades

The independent Frost Basin Manual 06 at 1,110 s had four loose wire in Precision cell 022 and none in local construction stock. `cost-belt06` at Low 960 × 720 and 125% and `cost-belt07` at Low 1280 × 720 and 110% each passed 49 checks. Follow the controller from Network to Belt 025, compare ratings up to tier five, open the wire locations, jump to the correct unlock and pin the bill. After a reload the player collected one wire using Cargo access, fitted tier two by mouse, then reloaded again. No stock grants. The rating changed from 15 to 30 per minute. The receiver still could not use pressed plate.

`line_fit` passed 38 checks with controlled stock. Coverage includes remote sources, a swapped payer, locked tiers, a four-tier jump with two parcels in flight, a free lower tier, disconnect recovery, motor wire and pipe speed. The 55 route-change checks and the industry screen passed alongside it.

### Home activities and workstation inventory

The merged `watch-meal02` scene passed 348 checks on High with Forward+ at 2560 × 1440. The staged three-person meal includes the physical print, label, crop, dishes and poses, with a 0.706 m minimum spacing between seated specialists. This is an isolated room render on software Vulkan. `rooms-live01` ran the interactive floor plan, lighting, nutrition, drawer and power transitions on Low at 1152 × 740 with 94 checks. `living-manual01` exercised seven Home topics at 960 × 540, 125% scale, with 258 checks. The operator manual now has 28 articles.

The paid berth, paused conveyor, crew lift and habitat tests passed on the merged build. The drawer test stales the stock preview, leaves the room, restarts with work in progress and exercises a full pack during a blackout. The saved drawer, ingredients, paid freight and public construction stock stay separate. The room tests include a pressure breach and a dry factory. The archive checks run under `frontier/bootstrap` and `frontier/manifest`. The separate commissioning, handbook, receipts and material lookup reruns also passed.

### Illustrated field manual

The merged manual passed 451 navigation and example checks, including the 64 × 64 m pressure calculation, and 170 campaign lookup checks. `guide-house03` ran all six Home topics through their three figures at 1152 × 740, 125% type, with 223 checks. `guide-demo01` exercised the seven adjustable examples at 960 × 540, 125% type, with 237 checks. `guide-products01` exercised all eligible designs including the new pressure kit, local and remote stores, specialist freight, raw materials, established lines and launch supplies in the Low sandbox at 1152 × 740. All 3,991 checks passed. The original freight plate atlas is reproducible from `tests/frontier/freight_prints.gd`.

### Working factory pressure conversions

- `refit` passed 261 checks on paid and unlimited stock, old receipts, missing material, a shutter, two adjoining 4 m bays, a live pressure boundary, cable crossings, hand-cranked access and the recovery pump. The test changes stock deliberately, including overfilling the available recovery capacity, then adds a reservoir. It checks gas conservation on every step through a partial save and restore.
- `liner-low03` ran the paid `refit_station` fixture at 960 × 540 with 125% type. 78 checks and 18 frames covered pad and mouse use, a shortfall, a pinned parts list, depot debit, retaining an installed live power cable, filling a 256 m³ bay from outside and restoring during recovery. The pump returned all 300 units to the plant. The fixture seeds the original structure, position, parts and battery charge.
- `press-factory04` passed 42 checks on a synthetic 224-panel shed. It used five stocked depots, rejected a missing plate despite a sixth distant store, measured 49,152 m³ and a 12,288-unit reserve, and verified 344.814 kW during pumping and 197.108 kW after filling. Simulated power and a pre-existing shell isolate the capacity case. On this shared CPU the first estimate took 82 ms, subsequent price refreshes averaged 3.3 ms and a full exchange and view rebuild took 383 ms. This is a synchronous construction cost, separate from frame throughput.

### Interruptible production and the Frost Basin handoff

- `control-low02` opened the live Service panel at 960 × 540, 125% UI. A press drawing from two unequal banks paused at a 75% floor. Saving and loading preserved its two ore. Lowering the setting to 50% by mouse exposed 0.238 kWh at the higher bank and the press made one frame. 58 checks passed.
- `guard-live02` used the normal campaign from `steady-run/drive_test`. With the deep bore at 90%, the unguarded projection warned of a trip. The guarded projection showed a rest in 72 s. The actual 10.92 kW drive paused in 69.4 s. Restoring partway through a batch kept 42.63% progress and the energy balance. A separate real outage still stopped the shift. Eight nickel reached the operator. 49 checks passed at 1280 × 720 Low.
- `frost-report03` replayed an independent controller pilot’s fifth manual slot at 110% scale. Both atlas filters and Field stations showed the same 2.91 kWh of isolated Hearth backup. The pilot had to gather basalt and make the remaining tiles. The last delivery opened Heavy Industry immediately and issued one receipt across reload. 40 checks passed. `finder-field02` also passed 47 Low checks locating and approaching distributed stock.

**Frost Basin, first power line.** The controller pilot reported two different countdowns above a Sundial, 0.00 kW and a production cycle on its Operation page, and an orange rejection ghost covering the miner immediately after a successful placement. Replayed on Low with a fresh sandbox and UI at 110%. `tests/frontier/array_station.gd` uses catalogue and movement input, the right trigger and X to place and inspect an array, turn to another site, come back to a real conflict, then survey ore, reach a seam on foot and place a miner. The first graphical run caught a one-second difference between the cached row and live forecast. The inspector now samples the current forecast on draw. `build/frontier/solar-field02` passed 40 checks with 9 captures. The Sun produced 2.85 of 4.60 kW on the isolated panel, and the display named the missing cable. The real ridge test covered the alarm and countdown between samples in 1,549 checks.

**Native preflight, 27 December.** `dist/south-preflight01` was a test snapshot of bc0eb36 with uncommitted work. Both 64-bit launchers passed structure checks. Both audited packs contained the same 999 entries, 784,146,460 bytes and SHA-256 `605aa21766d14d63b64ac3bf46ef8da5912b3f7f7eccf729e7cef87c9e608bec`. The editor loaded game and benchmark resources from each pack. Windows execution and GPU timing remain open. See [build and replay commands](PACKAGING.md).

* Linux release binary, 960 × 540 Low, compatibility renderer, dummy audio, private X11 desktop. An early input probe captured a blank first frame and measured only 0.09 m of movement. It now waits for the title pixels and two separate saves during movement. `build/frontier/native-game02` walked 9.59 m from a new landing, seed 251459. The second process restored position and an empty world. Reviewed the scanner, map, inventory, fabricator, Build, pause, quit and restart captures.
* `native-mature01` loaded `low-service/transfer_order` and restored 71 sites, 92 links and three crew. `native-flight01` opened the spaceport from the desk at `transfer_fuel`, authorised the third flight and ran through docking and departure without a skip. Reviewed the captured views. The native game saved free play, quit through its menu and continued from 57,768.9 to 57,771.9 seconds in a second process with all three receipts and the same site, link and crew counts.
* `native-meter01` exercised the exported benchmark at a fixed clock and verified 9,059 raw samples across all five scenes. Settings and saves survived unchanged. This exercise measures scenario coverage only.
* Earlier Low campaign continuation, seed 115810. `low-service` ran nine chapters ending at free play with 511 checks. `low-after` on a097b7a ran four follow-up chapters through shield handover with 216 checks and 26 frames. These are automated runs using the expedition’s normal controls and clock advances.

**Field drawings and elevation • 27 Dec.** In a separate checkout the 197-check field tool suite passed at 1280 × 720, with enlarged text at that size, at 1152 × 864 and at 1152 × 740. The integrated minimum-canvas run at 125% passed all 197 checks. Additional drawing board and powered roadheader suites passed 146 and 145 checks. An independent pad-only Frost Basin landing exposed the incorrect rotation prompt with LT down. A new fresh campaign lowered Hearth six 25 cm steps, measured its burial, raised it, released Precision and rotated it. It passed 15 headless checks and 22 Low graphical checks. Reviewed sections, support height, cable removal and the buried and recovered previews.

**Expansion benchmark • 27 Dec.** `python3 tests/profiling/campaign.py --full` passed the five real scenes on an isolated fixed clock. It measured 9,059 samples. The workshop made ten parcels. The player installed eight Sundials and rode 1,113 m. The third-flight clock reached 40 seconds, beyond ignition at 21.79. Pre-existing 1.x headers, backups, unknown files and settings stayed unchanged. In the first 1280 × 720 graphical Low smoke pass the indicator covered a tracked shipment and the first workshop view faced a pipe. Moved the indicator around the real visor panels and the operator to the service lane. Inspected the new five-scene output. A separate original-route smoke run passed. The recorder passed 42 checks and host sampling passed three tests. Software and fixed-clock timings are validation only.

**Shared controller button • 27 Dec.** An independent Frost Basin pilot on Low found a dash and a false analogue warning for Inventory in Settings. A clean input run rebound the pack to right-stick click, tested the displaced lamp, opened Inventory on foot and turned Hearth during placement. The keyboard retained separate keys. The headless run passed 20 checks and the 1280 × 720 Low run passed 28 with captures of the binding, swap dialog, inventory and projection. All 304 preference checks passed. Controller events here were injected. A physical device remains a separate check.

**Kestrel instruments • 27 Dec.** In the Low 1024 × 768 cockpit, tracking a survey fix, changing to aft camera and returning to chase passed 40 checks. A 2560 × 1440 Forward+ still showed the live contour chart, heading and six wheel glyphs in the cabin. The instrument rig passed 1,071 checks, the recorder 356, terrain 757 and route edits 55. These are instrument and framing checks. Neither a still nor running with a fixed clock measures GPU frame rate.

**Reading a route** — `rail_review.gd` passed 36 Low checks at 1280 × 720. After commissioning a 2,628 m line, the test typed both station names into Dispatch, selected the service with the controller, checked both unpowered feeds, tracked the origin and renamed it again. The map pin and dispatch record agreed. A 1024 × 768 run passed 35 checks before the shorter outage warning was added. The independent yard passed 68 checks. The shared text-entry suite passed 35. The original pilot’s pipe checkpoint passed another 22 checks in `reroute.gd`.

**Kestrel controls** — On Low at 1280 × 720 and 1024 × 768, `ride_pin.gd` passed 29 checks at each size. The water-ice pulse retired on opening the atlas, unrelated notices survived the same action and the selected ice deposit stayed fixed on switching cameras and reloading. The mounted display converted +4 and −2 m/s to +14.4 and −7.2 km/h. An unmounted rover keeps its etched SI scale.

**Service to departure** — The resumed Low journey at 7b662b1 went from the first western delivery to the third docking, departure and independent Free play. Nine chapters passed 511 checks. The route used the workshop, a second lift for filters, real water and gas storage and a working ore line. The campaign clock at the end was 57,763 seconds, including shift advances. That is simulated time.

**Free play • surface service** — `tests/frontier/after_mars.gd` continues the same 115810 automated campaign with no grants. Four headless chapters passed 190 checks. The first delivered 20 steel billets and a rover chassis. The second delivered six compressor blades and four radiation shields after the operator collected split output from the upper depot and brought it to the smelter’s deck. Each handover closed the pinned order. Two contracts, a fresh third request and all three original flight records survived the final reload at 59,305.5 seconds of colony time. Run the campaign through `shield_handover` to include both surface jobs.

**Reading a blockage and riding the ore train** — On Low at 1024 × 768, `gas_relief.gd` passed 72 checks on a separate branch of the third tanker order. Hydrogen stopped at 21 of 24 with 47 units of oxygen filling the electrolyser. The queue identified order 02. The right-stick shortcut opened that order without changing either job. Promoting it let all 48 parcels reach the pad, with two flights still on record after reload. Six headless suites passed including 245 numbered assertions across queue relief, order moves, supply traces, the field console and dial. The Hearth screen reported zero failures. `west_line.gd --arrive` passed 24 checks at each of 1280 × 720 and 1024 × 768. Both restored in motion on the 2,628.9 m line, showed 192 ilmenite on board, held the passenger at the right platform, cleared the passenger sign on exit and recorded all 192 delivered.

**Repeat service and Mars departure** — Extend the ore delivery save with `tools/frontier.py --resume <journey> --through mars_departure`. Nine new stages put the second and third Harriers through the same two-storey factory and pad. The development chain passed 451 headless checks including nine cold starts, hot reloads, automatic refill, both unskipped flights and the first Free play order. Recorded time was 57,763.5 s on the colony clock with 32.65 km travelled on foot. This is simulated time including long advances between production steps. It does not measure a human playthrough. The two flight loads spent two tanker sets and 48 parcels each of liquid oxygen and hydrogen in total.

**A construction debit against live demand** — The second flight needed 64 wire at Precision cell 026. The press owed 56 and two connected depots held 8. Placing a supply lift with stock from the nearer depot stopped the order with exactly one wire outstanding. The preview now identifies the risk before payment. The live Low branch passed 31 checks at 1280 × 720, including undo without spending. The alternate branch passed 37 at 1024 × 768, including fabrication of spare wire and an unobstructed return lift. Eight headless suites passed 344 checks on directed supply, construction receipts, routing, recipes, shortcuts and job scheduling.

**Workshop to orbit • Low, two campaign saves** — `tests/frontier/campaign_book.gd` reads real flight and production records with pointer and injected controller events. At 1280 × 720, 466 checks pass on a paid manifest before departure, including the launch pad bill, processes, capacity, archive, carried stacks, stock bearings, marking and Back. At 1024 × 768, 353 checks pass on a separate Free play colony with three flights, a partial contract and an isolated pad. Check hold selects the open breaker. Follow the fault to the correct switch, choose oxygen from the complete checklist, open the empty stores and inspect the three processes. Returning to launch preserves the selection and spends nothing. `operations_ui` passed 228 and 144 checks with supplied and short workshop saves. `field_console` passed 109 checks plus 21 from a new campaign. `collect` passed 80 and `rail_review` passed 25 on Low. Port, flight views, flight shift, port access, collection, transactions, supply tracing and the opening interface passed 384 further headless checks, including a hold that clears between drawing the warning and accepting the command. These checks use simulated controller input.

**Purifier surplus.** The second tanker stalled on titanium because the electrolyser lacked a single water parcel. The purifier had six but was waiting for a filter, so its active process withheld every unit. A reproduction on connected machines first failed two checks. After the fix, three units stayed for two sterile water runs and a later resin run while the other three supplied electrolysis. A save partway through the third cycle resumed without duplicating products. Finite orders, queue movement, industry, industrial power, drain, supply trace, collection and transaction suites passed 1,098 checks. The full colony resumed making titanium and steel from the same pre-stall save.

**Mine express.** The Low route from `harrier` through `ore_arrival` passed 483 checks across twelve new chapters on seed 115810. The operator built the receiving conveyor and intake limits, carried the station and train components to the western mine and set the summit signal. Twelve manual cable supports carried the first 1,306 m feed. A second 1,313 m span showed 3.68% loss under load. The 2,629 m rail journey resumed from a cold save as a passenger over the crest, with a maximum 0.415 m step during the descent. All 192 units arrived. After the first conveyor deliveries the receiving yard held 186 and the workshop held six. In a separate 4:3 Low run with inbound ice occupying the last 48 spaces, the survey warned before payment, the passenger still travelled and the ore stayed at the mine (19 checks). The rail, freight and cable model suites passed 2,590 checks and the transit staging check.

**Front-end integration.** `tests/frontier/front_panel.gd` on Low passed 1,728 checks at 1280 × 720 and 1,999 at 1024 × 768 with `--archive`. Checks include the edges and centre of pointer targets, controller and keyboard focus, renderer settings, landing choice, nested pause and restoration of the original construction selection, save and overwrite, recovery and loading. The 1280 × 720 archive variant passed 1,984 checks in the UI worktree before the insignia change. On the software renderer VSync could not be applied. Inputs include simulated pad events.

**Independent campaign to Free play.** A second player-input run on Low, seed 307387, finished the three real tanker deliveries at campaign minutes 586, 655 and 707. The first and third transfers played in full and the second used Skip. The colony clock reached 11 h 47 min 32 s. About 11 h 58 min elapsed from the first pod capture to Free play including investigation, reloads and build changes. This run used several revisions, ending on `65eae90`. It demonstrates reachability, not a clean timing sample for a new player. After reloading, replay cost no cargo or flight and a partial steel order still showed 1/20 after another save and load. The pilot reported the most friction when freeing machine buffers for overlapping orders.

**Departure archive.** `tests/frontier/departure.gd` resumes an isolated copy of the same preflight. Full departure on Low passed 48 checks. Skipping the film in headless mode passed 18. Both measured era 9, Free play, three receipts in the flight history and no active voyage in the immediate autosave. The first postflight visit to the pad now describes the next orbital contract.

**Field desk, pack and drafting table.** The Low sandbox run in `tests/frontier/drawing_board.gd` passed 146 checks at 1280 × 720, including layout extents, paint, floor height, section cut, line placement and network controls. `field_console.gd` passed 109 at 1152 × 864 and another 109 at 1280 × 720 in a clean export of the Git index with the new 256-pixel item plates. Check both the empty and reserved capacities of an active press. Mouse, keyboard and injected pad events must all reach the spare-stock action. The independent standard recipe journey from `bits` through `harrier` passed 1,404 checks across 34 Low sections in a separate checkout.

**Research notebook.** On the same live campaign save, `tests/frontier/lab_notebook.gd` passed 364 checks on Low at 1024 × 768 and 366 at 1280 × 720. It walks all 45 method IDs and verifies 38 product drawings against the ordinary recipe, crosses five tabs with the pointer, empties and clears a search, and navigates technology by controller events. Reviewed representative pages at 150% interface scale including a three-input order and a byproduct. This is software rendering and simulated gamepad input.

**Running the standard route again.** Use `tools/frontier.py --standard --resume <journey> --after bits --through twin_cores` to revisit the reactor order. This checks the saved chapter digest before copying it. The standard press turned out four tubes and four blocks while the receiving depot held 240 of 240. Metering the mine to 24 at the start of the order freed the belt. Power parts, cooling loop, first core and final pair passed 40, 28, 22 and 39 checks with those player inputs.

**Freight, dispatch and workshop pages.** `operations_ui` on Low passed 232 checks on a working campaign save and 136 on a queue stalled by input space (`--blocked`). Checked a working line, route and fleet, forecast, equipment roster, alternate methods, a reversible cancellation and the route to a transfer preview by pressing the right stick. `rail_review` passed 25 Low checks at 1280 × 720 including the 150% setting. At the same pair of stations a bend 10 m further south struck a bank 1.19 km from the mine. We pinned that obstruction, reviewed an alternate 2.628 km line with two blocks and commissioned the exact path shown. In a separate sandbox `rail_ride` passed 38 checks and its `--resume` continuation passed 16, including a seated cold restart.

**Campaign title.** Two 2560 × 1440 Forward+ High photographs (llvmpipe) from one ordinary Ground Crew save passed all six wheel-contact checks at each site. `front_panel --archive` passed 860 checks at 1280 × 720 on Low. `cover_formats` passed 52 fresh and 60 returning checks at 1024 × 768, 1280 × 800, 1680 × 720 and 1920 × 540, covering a reduced-motion presentation and the full zoom excursion. Use `--harrier` with a Gateway or later save. A displayed colony clock includes advanced shifts.

**Qualification flight on Low.** `tools/frontier.py --quality low --through harrier` extends the route from the launch bench. Three production chapters passed 179 checks and the final two passed 76. The engineer reconnected the upper store, ordered a tanker, sent 48 liquid parcels to pad 157 and watched the launch and docking. The colony returned in the Mars era with one receipt and automatic resupply still enabled after a restart. At 37,035.8 seconds the colony clock included accelerated shifts. This figure does not measure player hours.

**Expedition and settings screens.** At 1280×720, 859 checks on Low went from an empty title screen through mode and site selection, settings, landing, pause, saving and returning to the colony. The interface worktree also passed the 1024×768 route, 44 display recovery checks and two 12-check restart paths. In the integrated tree 304 preference and binding checks, 28 display checks, 133 access checks and 135 field checks passed. Xvfb cannot stand in for a physical display or a controller.

**Gateway logistics.** The production, transfer and reservation tests passed 975 checks. In a stopped colony, a saved manifest held one tanker, 22 liquid oxygen and 23 liquid hydrogen. Both reservoirs held only vapour. On Low the new build filled and reloaded the paid manifest without draining either gas, passing 18 checks. The spaceport panel identified a thermal hold at 86 °C and the automatic reset below 45 °C, then ran the launch, archive and replay for 41 checks. A separate Low flight from a manually supplied colony passed 55 camera and replay checks.

**Polar atlas and reversing camera.** Two Low sessions passed 154 checks in a working colony and 130 in a new district at 1280×720. These covered direct hits on the numbered returns, anchored zoom, pan without moving the active pin, pagination, gamepad selection, scaling and six overlays. A separate cave crossing passed 281 checks. Returning from a fully laden turn, the Low towing run passed 90 checks. The High rear view passed 17 after moving the cockpit hints away from the physical monitor. These runs used software rendering and synthetic gamepad events.

**Field desk.** On Low, 102 checks covered the inventory grid, material uses, search, filters, sorting, numeric quantities, reserved cargo, keyboard input, loss of a selected stack, the order queue and a full drive-speed cycle. The inventory retained its material ID while changing order and the press accepted Faster from 25% by key, controller event and click. The pilot’s actual blocked press also passed a 19-check replay at 1280 × 720. A separate campaign fixture checked locked designs and the controller keyboard.

**Operating the launch site.** The Low replay resumed from the northern silica line and used the original yard stores. The first 135 checks cover a five-station parts order, the ice overflow belt and a working return shift. The next 101 cover the walk to the new bench, hall, control room, apron, grid connection and saved commissioning state. The heavier walk carried 123.9 kg in a 135 kg pack. Three facilities drew 26.8 kW in total. The launch checklist detected two dewars, a depot and all three powered buildings within range. This checkpoint ends before loading the rocket.

**Visor and construction shortcuts.** On Low, 192 checks covered the field instruments, scan, enlarged subtitles, packing list, projection, contrast mode and input changes. A second pass covered a pressurised room in 29 checks. At each capture the test compares visible instrument bounds against the screen and each other. A separate 46-check session bound ten designs, saved and restored the wheel, switched between keys, mouse and synthetic controller events and cleared a slot on release.

**At the press.** The component and design sheets passed 966 checks. A full input bin and transfers into a limited pack passed 36 checks. In the independent pilot’s own colony, 19 more checks confirmed that the queued press resumed after the operator freed slots and loaded fibre.

**Northern glass line.** The Low run from Gateway to `glass_delivery` passed 155 checks. Three conveyor runs carried silica across 419.17 m in 233.50 s. The power feed delivered 92.07% of its input. The standard route separately verifies counts and clock on the first restored frame so an active conveyor cannot move cargo during comparison.

**Field wheels.** The new campaign on Low passed 30 checks on the three-material dial. A Low continuation at Gateway passed 27 on the eight-material dial. Each switched between mouse, number keys, right stick and D-pad, cancelled a selection, confirmed a tool, toggled seams and checked the threshold at the edge of a sector. A D-pad selection persisted with the stick held down. Hardware input remains a separate check.

**Flight electronics.** The Low campaign continued from cold storage through `polymer`, `film_stock`, `avionics` and `flight_racks`. All 172 input and save checks passed. The crew delivered two flight racks and a guidance unit from the original yard to open Gateway. The on-site run ended at 26,188 seconds of colony time including accelerated shifts. First-time player duration still needs separate measurement.

A separate 31-check placement scenario selected a recipe, adjusted and reset its production limit, placed two chemical works in succession, reloaded and sampled a station. The copy inherited the process. The original stations alone had orders. A sight line exactly on a shared terrain edge placed the second machine at the intended grid point.

**Outrider R2.** In the Low sandbox with material costs on, the engineer fitted a chassis, loaded 250 iron parcels, drove through a 25° turn, restored in motion and reversed under the aft camera. The 84 checks include unloading, returning a single paid kit, free fitting, a 430 m return and recovering a save without a trailer. Controller events were synthetic. The fixture seeded the rover and cargo.

The separate drawbar rig passed 47 checks including joint error, grounded wheels, folding, hill starts and a blocked reverse. A ballistic drop measured 1.620 m/s². Motor work to reach 2.5 m/s was 10.16 kJ solo, 11.23 kJ towing empty and 14.71 kJ with 900 kg on the axle. These are simulation measurements.

**Industrial Independence.** The Low route from `dewar` to `cold_storage` passed 211 checks. Four hundred and eighty-eight finite order checks include 232 mixed catalogue orders. A six-billet fixture previously ran out of iron before it could smelt titanium. The revised batch order shipped four steel and two titanium for the quoted inputs.

At 240 parcels, the yard depot stopped taking plates. **Trace inputs** traced the route from press 004 through depot 028 to the precision cell. The controller could select the blocked ingredient, see stock, return and mark the depot. This Low run passed 33 checks. Additional cases cover loops, disabled lines, parallel stocks, a live parcel and a pipe with insufficient head.

In a second run the engineer set ore and ice intake to 24 each. The crew kept the workshop powered while the engineer rested at Hearth. The 71.4 kg cold plant kit came from the workshop. Two 40 kW reactors sustained the full 60 s load test. Nine oxygen and eight hydrogen parcels reached the correct powered reservoirs. The first oxygen batch was running before the finite orders went in.

**Quarry line.** Five Low chapters from `quarry_kit` through `stone_delivery` passed 166 checks. At the workshop the player set the intake to 16 basalt, carried a 99 kg kit to a new pit, built two splitters and a miner, and walked out the belt and power lines. A packet already moving at save time covered 367.75 m in 205.5 s. The depot took exactly 16. The product of the three electrical transmission factors was 92.92%. The EVA collision suite passed 57 checks, including a belt just above the ground.

**Airside service.** At the independent pilot’s hall, the Low run found unit 215, isolated and restored its supply, switched to Network and began a cable there. All 15 checks passed. The Low sandbox case passed 37 including the pad commissioning interlock. The pilot’s fourth save also exposed a mast in the ground camera sight line. Checked the new position against that site.

**Flight cameras.** A staged 106 s departure on Low passed 98 checks covering four views, the live monitor, 19 sound cues, four calls, saved camera choice and a flight-log replay after the original pad was dismantled. Audio used the dummy driver. The separate live shift test uses the mapped camera key while the press is making frames. A seeded qualification is still needed to check the full production chain.

**Loading and access.** The standard-recipe run had 60 ice at a depot with a 60-unit ice limit and 40 free spaces after unloading the ilmenite. Raising that limit to 70 from the transfer screen allowed the last ten units aboard to move. The resumed Low departure passed 54 checks. The independent pilot’s open assembly bay had no aim target between its uprights. The pilot save now passed nine Low checks for inspection and starting a power cable, and another 28 passed at a test hall and launch pad. Seven headless groups passed 457 checks.

**Two-core district.** Five Low chapters from `bits` through `intertie` passed 182 checks. The team made the parts for two reactors and two radiator fields, piped purifier output to the precision cell and carried one reactor kit per trip beyond the depot radius. The first core passed commissioning, then the paired circuit delivered 91.408 kW with some sunlight and 80 kW in shade. A long feeder from the factory charged the habitat bank to 0.94 kWh while the crew reached 599 seconds of stable service. Each chapter checked a save and reload.

**Live flight and replay.** A sandbox pad and a local press shared a reactor. After 19.5 seconds of the first countdown, the press had delivered a frame and started its next batch. The suit reserve held while movement was locked. Skipping confirmed the manifest once. Replaying the film changed neither shift time, network time, local stock nor delivery history. The Low session passed 37 checks. Its 32 headless checks and 16 port checks also passed.

**G12 gallery borer.** The Northglass campaign save passed 16 checks on Low and 15 on High. Both views used the same nickel cycle with no accelerated clock. The work lights illuminate the face with the suit lamp off. High preceded a change to the small secondary inscription and the rake angle on the cutters. The completed revision passed the Low test, 204 borer checks, 2,349 detail checks and 202 network checks. The original footprint and port locations remain available to existing galleries.

**Tank handling.** A local reservoir passed 28 checks headless and 33 at Low. The controller preview showed 8.00 kg at risk for two units of liquid oxygen. Keeping the stock, receiving another unit before confirmation and walking away each prevented any loss. The tank accepted hydrogen only after the final drain. Checks cover duplicate confirmation, untouched batches and dispatch quantities.

**Unfinished orders.** A Low run passed 80 checks, including an empty water supply for an electrolyser. The engineer found the working purifier, marked it on the visor, disabled it and later found the same product second in its queue. The missing count stayed at two throughout. The corresponding headless run passed 69 checks.

**Northglass round trip.** From the packed rover, 24 linked Low chapters passed 508 checks and captured 68 images through Industrial Independence. Two charged banks supplied eight nickel and six zircon. The rover arrived at the eastern gallery at 72.45% and returned with 156 kg at 62.14%. The driver slowed down on the cross slopes after an earlier rollover. At home the engineer vaulted a belt over a dip, built a separator with both outlets and shipped six superalloy and two drill bits. Run `tools/frontier.py --quality low --through bits` to include this route. The locomotion and logistics suites added 303 successful checks.

**Repeated power losses.** On the Low nickel route the same regulator near the landing bench interrupted one batch eleven times while the engineer was over 7 km away. Replaying the same starting save with grouped alerts brought that down to one interruption. The Low replay passed 33 checks and the clock named the affected site. Four regression groups passed 282 checks, including first failure, manual rearming, the two-minute boundary, local loss and life-support reserve.

**Drive and batch forecasts.** A Low expedition started the Northglass borer on two emergency cells, saw a thermal trip predicted at 90% and cut eight nickel at 75%. The menu showed 25.5 s per unit, 9.30 kW and 0.527 kWh per batch before cable losses. The four counted test groups passed 566 checks and the machine screen test passed. At constant power the drive matched the 85 °C forecast to within 0.1 °C after 475.5 s. Raising the setting caused a thermal trip. A powered radiator restored operation and the drive settled at the predicted 32 °C.

**Industrial sunlight.** The pilot's second manual save from seed 307387 showed zero output from 23 panels. On Low, the same cryoplant now reports ridge shadow, a brief window in 3m 03s and sustained Sun in 11m 19s. The replay passed nine checks. The industrial, grid and daylight groups passed 1,659 checks including disabled generators, receiver passes, solar events and a half-second loss of power. The forecast never advances the 60-second qualification clock.

**Finding queue inputs.** The staged inventory fixture passed 60 headless checks and 70 with Low captures. Its controller path followed five outstanding wires to three cases, checked wire recipes, selected the nearest stack and returned to the machine. It also marked an upstream pipe, scanned an ice seam, and credited two loose frames against production while keeping them out of the building budget. The queue, machine UI, interface and route groups passed separately. To run `staging`, continue `assembly --through-home` from `workcell` in a disposable profile, then open that save in `staging`. The replay passed 56 checks through sunrise and 23 more on the trip to the furnace.

**Eastbound preparations.** Continue from `packing` through `pack_rover` to visit two permanent seams, split the work between field gear and three factories, then exchange the loads at the western gate. On Low, the engineer harvested nine silica and six basalt, manufactured a borer, fitted two spare cartridges to the list and loaded the 45 kg order. Three hand carries returned 16 ilmenite and ten ice to storage. An eastern nickel reading more than 7 km away remained pinned after boarding and saving. The four additional chapters passed 170 Low checks. The standard branch repeated `packing` through `borer` with 127 headless checks.

**Backup during a shift.** A commissioned regulator switched to a local cell during a simulated wait, warned below two minutes of remaining charge, then stopped on actual service loss when the pilot resumed. Five groups passed 428 checks. In the gallery production replay, the same packing order that was still incomplete after eight interruptions now finished in two waits. The shift clock still pauses for approaching shadow.

**Grid dispatch.** The isolated 500- and 2,000-machine capacity runs reduced median power evaluation from 7.92 to 4.29 ms and from 31.87 to 20.36 ms respectively. The first evaluation after loading fell from 72.63 to 36.77 ms and from 223.76 to 176.96 ms. These timings include the first local sunlight samples. Cold dispatch remains a source of hitches. The comparison covered 1,728 matching dispatch states across 72 networks. Ten integrated groups passed 704 checks, including shared branches, equal routes, priority changes, breakers, fuel accounting, train signals, shore charging and the Mole.

**Pipe crossings.** The staged suite passed 249 checks across posture, the first landing, first home, clearance, rescue, manifests and reserve recovery. A further 17 checks on an isolated Low copy of the pilot's settlement covered 16 dropped cases and a real pipe on the route south. The engineer hit the line standing, crouched with LT, released the trigger, saved and reloaded beneath the line, continued south and stood automatically. The keyboard check used Ctrl. The small repeatable `frontier/posture` rig also checks a line too low to cross, shoulder clearance, rescue and separate recovery labels.

**Rover clearance.** Six groups passed 1,062 checks on the staged build. They include two crossings that previously left almost no weight on the wheels, two rocks that require a detour and a rock inside a turning arc. The Low `guided` replay passed nine checks using the same isolated gate checkpoint as `breakaway`. It reversed from a safety stop, steered to the displayed 2.2 m shoulder and passed the rock without grounding or a second stop. The steering, throttle and brake use ordinary key events.

**Expedition supplies.** The Low route from `clinic` through `packing` passed 27 checks. The gallery list weighed 45 kg. Editing the cell count, adapting the example again and reopening the plan after a save preserved the eight material totals and the field recipe preference. The list itself never moved any stock. The headless groups passed 505 numbered checks plus bootstrap. Those checks include an old save without a list, malformed counts, stale deck loads, mixed local sources and a nearly full rover that accepted just one more parcel.

**Tracked pickups.** The new `frontier/collect` sandbox fixture passed 35 checks with Low rendering. It collected nine plates from three sources, refused a stale quote, left a distant case intact, searched a recovery case by contents and reserved space for an unfinished hand batch. A full 80-slot precision cell accepted no wire, then took exactly three units once three slots were free. A staged headless run passed 535 checks and the industry view test. The revised two-chapter infirmary journey passed 128 Low checks and 129 on the standard headless route. The first packed 15 parts in one visit. The second collected the outstanding frame from the upstairs depot.

**Low industrial detail.** The 2,000-machine capacity yard went from 37,151 to 8,510 median draw calls near the machinery, 33,260 to 8,122 in the remote view and 16,723 to 3,051 in Hearth. These same-scene comparisons used GL software rendering. Timings varied and the 500-machine remote view was slower on this host. Check hardware separately. The staged import passed 2,478 assembly checks plus the industrial view, interior visibility, transit and port tests. A further Low pass compared five pairs of window and hatch views with the cabin occluder on and off. No sampled pixels changed. Rebuild instructions live in `art/plant_lod/README.md`.

**Medical wing.** From `shields`, the Low replay passed 136 checks across `medical` and `clinic`. The standard recipe branch passed 137 without rendering, including a trip upstairs for the final frame. Both engineers priced the infirmary from the crew page, shared the ice line with a purifier, queued medical supplies, walked the kit home and added a fourth pressurised space. Noor joined the other two specialists and all three remained on duty after a cold start. Pack mass on departure was 68.3 kg with the unused inclusion and 67.3 kg without it.

**Industrial supply.** A two-core grid held 80 kW through a half-minute save and reload. Qualification stayed open at 59.5 seconds and closed at 60. A separate interruption run shed one lower-priority consumer for just one dispatch and correctly restarted the test. The 52 checks also include an empty cryoplant, an isolated 40 kW reactor, a disabled plant, bad saved durations and mast separation. A copy of the independent pilot's settlement opened the missing plant's bill from Programme and showed both remaining uses of zircon in the next two eras. The Low controller replay passed 11 checks.

**Western haul.** From the reclaimed press through `shields` the Low route passed 329 checks across 11 cold-start chapters. A separate `--standard` branch from `optics` skipped every specimen and passed 304 checks with rendering off through the same delivery. Each used ordinary controls and unmodified saves, across development revisions. A dedicated ice store freed the hub, two masts ran at different sites, and queued assembly supplied four controllers while Kestrel crossed the ridge. The miner used a belt, depot, reserve, cartridge cell and Sundial. The return load of 288 kg of ilmenite and 110 kg of ice survived three cold starts. Two radiation shields and the four controllers unlocked Beneath the Surface.

Run `tools/frontier.py --standard --quality low --through shields` for the route without optional finds. To inspect the comparison at a working mine, run `tools/frontier.py --branches PATH --quality low` on a journey containing `ilmenite`. A staged import passed 815 checks across seven groups, plus the process catalogue audit, and a further 24 Low checks in the haul comparison. The latter includes a controller tab switch, the two zircon costs, current stock, a future bill, the pad buildings and three tanker flights, and a real industrial seam pulse.

**EVA and Kestrel contact.** In the staged import the 27 contact, 161 lithology and 1,545 daylight checks passed. The Low OpenGL run passed 18 render checks. A 27.35 m drive put down 250 tread strips, and the tunnel imprint changed 9,395 centre pixels in the tunnel and zero on the ground above. The isolated High Forward+ run passed the same 18 checks. A separate seven-check live session switched the particle setting through Off, High and Low. Tracks are local visual history, excluded from the save.

**Ridge forecasts.** A fresh staged import passed 6,110 checks across sunlight, terrain, all five districts, industry and reserve power. This includes 1,500 full-march comparisons plus a new obstruction, a cut and a narrow edited shadow. Low reloaded Kestrel at the west seam and passed 10 checks in cockpit and chase views. On the same 2,000-machine headless workload the largest post-warmup interval fell from 4,377 to 525 ms. The forecast share fell from 3,969 to 86 ms and the interval traced 149 new rays instead of 2,993. The initial power dispatch still took 340 ms and grid p95 measured 156 ms. The workload still delivered 1,664 units. These are separate runs on shared CPUs. The direct grid and district-entry stalls remain open.

**Large settlement baseline.** The headless runner used Godot 4.8, three logical CPUs on the shared development host and a fresh process for each scale. All three archives preserved production, cargo, air, trains and clock. The 2,000-machine yard had 1,945 powered machines, 1,000 actively processing, 1,664 belt and pipe deliveries in 12 simulated seconds, two trains, 15 lit fixtures and 102 terrain edits. The 254.2 KiB file saved in 492 ms and reloaded in 4.31 s. The largest subsequent stall was 4,377 ms, including 3,969 ms checking sunlight. Grid-step p95 was 6.14 / 27.66 / 116.28 ms at 100 / 500 / 2,000 machines. These measurements isolate CPU costs. Fedora GPU and Windows results are pending.

**Exposures and survey equipment.** A fresh import of the staged sources passed 4,630 checks across rock contact, geometry, galleries, grades, editable terrain and five districts. The Low inspection passed 37 checks at 1920 × 1080, including field records, exposed ice, silica, inclusions and lamps. Matching isolated Low and High inspections each passed 37 checks. A separate 1,363.9 m ice drive passed another 16. The isolated three-core grade harness reported a Jolt queue warning with both the previous and new art. Measurements across the six climbs were unchanged. Verify on the target CPU.

**Field discoveries.** A continuation from `remodel` passed 32 Low checks in `study` and 44 in `reclamation`. The player stored instrument 005 at bench 078, reloaded, cancelled a confirmation by navigating away, compared the regular press with Compacted beam, and confirmed once. The planner kept the method preference. Inclusion 038 returned to the pack after four full cycles. Twelve 8 kg ore parcels yielded eight 8 kg frames plus one recovered frame, accounting for 72 of 96 kg. The press retained no residue. Separate fixtures cover 160 specimen checks including full packs, power loss, serial number checks, an exhausted repeat budget and invalid saved ownership. The 183 industry checks include a halfway installation, a reload and a halfway removal.

**Independent pilot.** The Low player crossed the Connected Settlements and Beneath the Surface milestones, supplied two shields and four controllers, then brought home nickel and zircon from Northglass and saved in Industrial Independence. The era 07 slot reloaded. These input-driven sessions included reloads and pauses for inspection. Human pacing still needs verification. The next objectives are flight hardware, qualification and repeat dispatch.

**Skipjack.** A clean export of the staged sources passed 422 checks across launch physics, freight, rail, exchange charging and construction, then 59 in a Low pilot replay. In a sandbox yard the engineer set a 2.4 kW charging limit, commissioned a shipment with a controller and watched eight frames travel 262 m. The trip took 19.28 s each way, used one propellant pair and drew 32.65 kJ through the charger. A mid-coast save resumed the same vehicle with both pads reserved. After loading, a building, a wire and a terrain fill that intersected the approach were refused. A diagonal crossing only the bounding rectangle and an offset rounded fill remained legal. Both reservations cleared at touchdown. The separate terrain and Mole suites passed 902 checks.

The clean Low journey resumed at `shore` and passed 849 checks through `optics`. Two further Low stages used its save and passed 40 checks on the basalt expedition and 43 in the occupied lab. The engineer tracked two finds with the map, collected them once, reloaded with both originals, and walked back to the active lab. The room itself was protected from demolition. The engineer dismantled the analysis bench, checked an invalid placement at the pressure collar and held a new projection until a specialist walked clear. The same glass and processor went back into the relocated bench. A specialist returned to work there after a save and reload. The housing, lift, transaction and layout groups passed 36, 487, 74 and 72 checks.

The Low stock finder side trip passed 46 checks after the optics upgrade. The engineer found 16 iron at a miner 192 m away and 112 at a depot 196 m away. The next natural deposit was nearly 5 km away. The trip covered the radial shortcut with controller and keyboard, distance order, a pin across reload, local pickup, a search from Inventory, a parts bill and recovery of a dropped case. The first run logged a draw error when a case marker and a geological scan overlapped. After correcting identifier comparisons the same run finished without script errors.

The independent player also reproduced an interrupted refund at Northglass. The removal log in the previous build stopped on a mineral identifier comparison after the borer had been removed. An isolated copy immediately before removal passed 15 Low checks in `tests/frontier/recover_borer.gd`. The rig returned a truss, motor, controller and both wires. Pack mass rose from 116 to 126 kg. The nickel marker stayed active and a reload retained the recovered parts. The normal transactions group includes a group undo with a mineral pinned.

The articulated Mole passed 149 model checks. The complete Low assembly uses 30,324 triangles and High uses 90,256. The operator and excavation group passed 145 checks again after integration, with the independent Low extended cut passing 150. A powered daylight capture in Forward+ at 1920 × 1080 passed 42 checks on software Vulkan. The blade guard, exposed picks, cable path, contact shadows and retraction were reviewed in the stills. Measure actual frame times on the target PC.

The Switchback group passed 124 checks for crossings, block and path signals, tail clearance, direction changes, passenger protection, supply losses and save restoration. The general freight and Tern energy groups passed 61 and 27 checks. The staging smoke test also passed. `tests/frontier/rail_ride.gd` uses sandbox placement for a 1,409 m test alignment, then ordinary controls to commission and board. Low passed 38 checks before saving 646 m into the journey and 16 more with `--resume` in a second process. Occupied trains wait for dismount. Parked trains use virtual sidings and a traction outage still applies an immediate stop. This fixture does not validate the cost of building rail in a campaign.

An isolated copy of the independent pilot’s fifth manual save in Northglass passed 15 headless and 19 Low checks in `tests/frontier/northglass.gd`. Two 6 kW banks carried 1.88 kWh. The two links left 14.992 W undelivered in the failed start. After adjusting the drive on the controller, the borer ran at 90% with 10.92 kW of load. Reloading preserved the partly completed batch. One nickel arrived with another 13.41 W being dissipated in the wires under load. The reserve group passed 45 checks including all five speed settings and old and invalid save fields.

The optional Geology route (`optics`) passed 51 checks on Low starting from the staffed research wing. The engineer priced an upgrade with the portable recipe preference, mined iron and silica, made the components, returned to the original workbench and installed the optics. Exactly three glass and two wire left the pack. Trying again cost nothing. The upgrade and cleared parts list survived reload. The industry and crew groups passed 175 and 36 checks.

In one clean replay the operator sighted through the open centre of the Tern exchange. The test now also aims at the near deck. From the same `shore` checkpoint, `provisions` passed 75 headless and 79 Low checks with 131.5 kg of supplies and the kit estimate available. The input path still needs a physical hit on the exchange.

The obstacle camera passed 13 checks on Low using an independent player's Manual 03 copy. The camera climbed to 11.10 m above the rover datum on approach and settled to 5.35 m in reverse. The adjusted cockpit viewpoint remained within 17 cm of the seat reference. The new laboratory's 1920 × 1080 High capture shows the remote exchange marker below the compass with the centre aisle and crop bench clear.

On Low, `cultivation` and `research` added 92 and 74 checks. A shadow warning interrupted the first recharge, so the operator stayed inside and checked the gauge again. Two furnace orders, four press orders, three purifier orders and six precision orders converted local stock and incoming ice into electronics, propagation equipment and growth media. The engineer brought 76.6 kg back to Hearth and connected a second living module behind the first. A cartridge covered the 74-unit air shortfall and reserve. Sam arrived only after the bench and crop rack were accessible. Two specialists, their stations and the completed order survived reload at 12,073 seconds on the accelerated campaign clock.

The assisted drive test repeated the opening steering and range inputs from the pilot's third manual save. The original headless drive stopped five times. A matching headless replay using wheel-path clearance stopped twice, with 34.45° peak roll. The Low replay travelled 961 m from its start and stopped twice with 30.09° peak roll. Different braking changes the route taken after the first shoulder. Neither replay proves a safe speed on an arbitrary hillside. The loaded test at the larger rock still stopped 5.42 m from its centre and reversed clear. The 50 hull and 82 grade checks passed. The survey lap that stalled 8 m from its turning point on the clean pre-change revision passed 18 Low checks on the updated vehicle.

The independent engineer also recorded a boulder holding up the rover even after both jacks had reached full extension. The engineer was able to reach through a gap between the front wheels. With `tests/frontier/jack_port.gd` an isolated copy of the same save passed 21 headless and 26 Low checks. Starting from full lift, the operator tried both drive directions, stepped out, confirmed the cut through the jack carriage, recovered 0.81 m³ of loose material for 3% cutter charge, saved, reloaded, drove 15 m and verified the cargo. The nearby surface and seam were untouched.

The Low replay from `shadow` through `roster` passed 177 checks in four stages. After the first automatic freight delivery the engineer boarded Kestrel and followed the return trace while the Tern continued hauling. Depot ice reached 52, the home stayed safe and the driver pinned a three-piece laboratory order with the controller. The complete bill remained after reloading. The housing group passed 36 checks including partial credit across two laboratories, a recovery room, and a previously pinned crew order.

The miner test simulates all 14 legal machine and deposit pairings at all four boost levels and compares the actual first batch with the indicated rate. It includes the half-second production tick. The industry group passed 175 checks. The independent engineer’s Manual 02 copy passed 12 Low checks in `tests/frontier/mine_rates.gd`. Searching for ilmenite picked the correct miner among three, showing a full 16-unit outlet, 22 seconds per unit and a potential 2.73 per minute. The pin retained the mineral identity.

The Era 06 Mole fixture presses the same catalogue, projection and inspector controls as a field operator. It provides test materials and checks the bill on installation. The 145-check run covered a seven-stroke cut, fill from the resulting spoil, blocked and interrupted work, power and heat, reloading, walking across tile boundaries and collision after a conflicting edit. The optional `--long` run passed 150 checks including a 192 m drive, cutting 8,594.7 m³ for 4.57 kWh. Local commits have taken 19–33 ms in a headless sample. Test frame-time spikes under load. `tests/frontier/mole_view.gd` captures the powered crawler at two distances when given an isolated profile and absolute `LF_FRAMES` directory.

An accelerated trip alongside the first Tern ended in a segmentation fault. Matching Godot 4.8 Linux symbols put the fault in the audio thread while copying playback bus details. The driver [copies this record when mixing](https://github.com/godotengine/godot/blob/4.8-stable/servers/audio/audio_server.cpp#L209-L213). Frequent playback volume changes were a suspected contributor. Two unchanged repetitions already passed, so the triggering condition remains uncertain.

Cabin, motor, machinery, suit and music now fade on individual buses under their original settings categories. Twelve independent runs of `tools/check.sh frontier/mix_stress` each exercised at least 100,000 changing envelopes, checked a non-silent engine peak on the real mixer clock, and checked interrupted fades, voice priority, settings and shutdown. The recorder and settings groups passed 161 and 304 checks respectively. The return to Hearth passed again headless and on Low with the new mix. These tests use the dummy audio driver and do not assess physical speakers or headphones.

The first automated delivery extends `shadow` through `service`. The Low replay recorded 134 checks in the three stages. The kit took three furnace orders, seven press orders and fourteen assembly orders. Kestrel followed the recorded drive back to the ice mine with the kit. The exchange then secured 48 units of ice and charged at a player-selected 2.4 kW. Reloads during charge and in transit preserved the full load. Depot stock rose from 4 to 52. A repeat after the checklist and camera corrections passed 43 Low checks for the service stage alone.

The Tern fixture uses two genuinely separate battery circuits. It passed 27 checks covering feeder losses, 1.8 kW shares of a 3.6 kW charger, no charging during a power cut, a restored mid-charge save, haul mass, uphill work, receiving limits and changing the recorded route. Both vehicles delivered 48 units. The 61 dispatch checks include a powered recall with cargo, controls, rail signals, depleted rocket fuel and a blocked receiver.

Use `--through shadow` for a working night shift. This follows the real water order, queues five purifier batches with all four yard panels dark, and reloads during the brine run. The Low run produced eight salts, four resin, two spare carbon and three clean water. The two banks discharged from 2.786 to 2.589 kWh during the work. After a walk back through the airlock, steady sunlight restored 2.235 to 2.312 kWh. The home stayed breathable. The shift passed 78 Low and 72 headless checks. The complete Low extension from `shore` through `shadow` passed 455 checks in eight stages.

Run concurrent graphical replays on separate displays with `env -u DISPLAY -u WAYLAND_DISPLAY tools/frontier.py --quality low` on a system with Xvfb. Sharing a display can cause a focus-loss pause. For long replays use a dedicated checkout so the next chapter cannot load code under active development.

Kestrel's loaded turning trial drives at a 3.75 m boulder with 72 kg of frames on board. With just the ground probes it reached 104.77° of roll. On Low the new preview started braking 36.77 m from the centre, stopped 5.26 m from it and limited peak roll to 2.43° on this approach. The driver reversed away. This passed 27 Low checks. On a second road the driver deliberately selected low range, made contact, backed out, split the obstruction and drove through after saving and reloading. That passed 34 Low checks.

The ordinary 1,364 m route now gives a second boulder five more metres of clearance. From `provisions` through `water`, six headless chapters passed 262 checks. The separate 82-check grade test covers disabling the brake while retaining hazard readings. The instrument rig passed 1,071 checks, including the forward display staying in Drive during suspension rebound. The accelerated load and grade trials printed the [T01 job wait](#t01--isolating-the-jolt-warning) and completed.

The district matrix runs all five starts with seeds 115810, 7118 and 601531. It passed 1,837 checks, including paid Hearth parts, breathing, solar mining and 120 sampled paths to the eight primary resources. The longest path measured 7,922 m. The terrain check samples traversability along a route. Extraction at the later seams uses isolated powered test rigs. It does not prove all 120 journeys by rover.

The separate opening replay drove ordinary game controls to a breathable home in all 15 cases, with 742 checks. In Hollow Highlands on seed 601531 the straight walk to the north site ran into a boulder. The eastern site and a detour to the north site both worked.

The two stages between `return` and `water` passed 142 Low and 138 headless checks. During workshop fabrication the suit warning interrupted the shift at 30%. The engineer walked back, cycled through H01 and topped up before returning to connect the purifier and electrolyser. Two ice made four water. Two went into the six sterile water packs and one into electrolysis. One water and one hydrogen remained. The depot supplied the exact programme order and retained one spare oxygen cartridge. The receipt and Connected Settlements objective survived reload.

The shipment page replay uses the independent pilot's Era 05 manual save at the ilmenite seam and quicksave at depot 014. At 2,515 m from the nearest handover it offered a pin and left cargo alone. At the depot the page showed four carried controllers and two shields, with zero sent. The two controller-driven Low replays passed 13 and 20 checks including a reload into Beneath the Surface. The 73-check transaction suite covers the exact 13 m boundary, partial deliveries from two stores, pack-first spending, excess return and duplicate handovers.

Use `--through return` to bring the first shipment home under manual steering. Kestrel backed clear of the newly built mine, switched between map and vehicle direction controls and used the recorded trail to navigate home in both camera views. In the Low replay its peak lateral separation from the survey after the turn was 2.30 m. The deck held 220 kg on arrival. This passed 33 Low checks, 24 headless checks and 356 geometry checks including crossings, altitude changes, reacquisition and travel in both directions.

The freight suite passed 50 checks. With the operator away, the commissioning screen counted the origin's stocked drive kit and excluded the remote backpack. Returning to the exchange and authorising service debited one kit. Check both the initial route and the additional vehicle screen when changing the supply rules.

The independent pilot's Precision cell had two coils queued behind the winding that needed them. In the Low replay of a copied manual save, moving order 14 to the front consumed four wire, finished both coils and the stalled winding, then started Reduction drive. Both reloads passed, with 33 checks overall. The queue fixture covers another 50 cases including a partly processed order, lost power and cancellation.

Resume a `shore` replay with `--through haul` for the four stages of the ice expedition. The Low run passed 192 checks from pressing the frames to loading 220 kg in the rover. The recorded drive was 1.36 km. The gear aboard and in the backpack paid for a surface miner, depot, belt, reserve, two arrays, relay and second exchange on virgin ground. The line accepted a return service proposal requiring a Tern drive kit. During the three interrupted shifts the crew stayed safe when the home grid lost power and H01 took over on internal reserves. The remote plant kept cutting and the depot held 28 ice before transfer. This test ends before the return trip or automated deliveries.

Manual 04 in that colony exposed a power pole in the H01 aisle. After moving the termination into the roof, the Low replay measured its lowest vertex at 3.21 m above the deck and confirmed both paid spans reached it before and after reload. The replay passed 17 graphical and 15 headless checks. The industry view fixture also restores the mount orientation for drive-through exchanges, stations and open flight pads. The High cargo screen replay from the earlier colony passed 71 checks at 1920 × 1080 on software Vulkan, including a 33 kg load and a mixed crate.

Run `tools/check.sh --frontier` from the project root after importing with Godot 4.8. The suite uses isolated profiles. It includes terrain, habitation, the catalogue audit (244 items, 363 processes, 45 alternatives), production, freight, port, profile reset and input replays. System tests use controlled fixtures. They do not establish campaign completion.

Five furnished stations use the current habitat circuit and the galley adds a place for Inez. The chart faces are illustrative. The fit and operation fixture passed 196 checks and the catalogue passed 24 headless checks. Low and High room replays passed 204 each, with clear approach space, distinct tools and a legible deck in each. The Low set uses 12,992 triangles against 69,981 at full detail. The test room is staged. Verify a player-built home through the crew arrival separately.

```sh
export LF_PROFILE="$(mktemp -d /tmp/lf-field-XXXXXXXX)"
export LF_FRAMES="$PWD/build/frontier/opening"
tools/lf --single-threaded-scene --fixed-fps 60 --rendering-method gl_compatibility \
  -s tests/frontier/field_run.gd -- --preview --quality=low
```

The Low replay uses Godot input events, a fresh save and normal inventory rules. It reads player and world state for aim and assertions. It renders selected frames to keep software rendering manageable. At Landing Bench, seed 115810, it passed 66 checks through the first save. The route gathers 10 iron breccia, four basalt and two silica, makes all four construction materials, places Hearth, fits the liner and regulator, tests the atmosphere and enters through both lock doors. This rehearsed route takes about 179 simulation seconds. It gives no estimate of a human first playthrough. A separate 18-check replay covers keyboard and synthetic controller navigation, map, crafting, inventory and quick restore before construction.

### Shelter and rescue

Run `tools/frontier.py --landings` to play the opening twice per district. All ten starts passed 502 headless checks on seeds 115810 and 451118. Each run begins from a fresh campaign and keeps its own log and save. The second route uses a different world seed, a site 30 m farther east, a steep aiming angle and a locked projection. Add `--quality low` for graphical checkpoints. The test walker steers around the descent pod if the next survey reading lies beyond its landing legs.

The [pressure station checks](../art/seal_test/README.md) cover both levels of detail, elevated mounting, the clear ramp and the illuminated changes in each stage. To inspect an ordinary installation at High, use `tests/frontier/proof_stills.gd` headless with `--preview --east-site` to save midway through pumping. Run the same script in a copy of that temporary profile with Forward+ and `--quality=high`. A complete High trek is impractically slow on the software renderer.

`tools/check.sh frontier/commission frontier/return_walk` covers 137 controlled checks. These inject faults including a power loss during the hold, oxygen exhaustion before and after the first home, a dropped liner, and loss of gas. The tests also reload partially fitted and half-filled modules, check the recovery of every paid item and verify the full replacement chains from the initial minerals.

In a separate clean checkout of `526879e`, all 28 groups then present passed. The ten-chapter Low route through Heavy Industry passed 611 checks and produced 107 images on one connected save chain. This run predates manual installation at the ramp.

### Crossing floors

`tools/check.sh frontier/crew_lift` exercises crew routes through two consecutive pressure lifts, shared calls, interrupted trips, blocked doors, removal of a destination, both pilot rides and two mid-journey reloads. The [visual route](../art/lift/README.md) uses an instrumented two-level settlement. Check the passenger's feet against the moving platform, the sill interlock and the landing indicators. The initial Low and High passes cover a crew ride. A full campaign with this arrangement remains a separate check.

### From home to the first depot order

Run `tools/frontier.py --quality low` to replay the opening chapters. The script starts each chapter in a new process with an isolated profile and carries forward just the previous chapter’s unmodified quick save. Look in `build/frontier/journey-*` for the logs, stills, save files and a report of checks and SHA-256 digests. The headless option omits screenshots. High uses Forward+. To examine the same colony at 1600 × 900 on High without replaying every step, use `tools/frontier.py --review build/frontier/journey-NAME --through storey` with your Low output folder. The review checks the digests before and after each load.

The four-stage Low run passed 255 checks and produced 48 review images, with 1,097.5 metres walked and 966.9 simulation seconds elapsed at the end. The uninterrupted headless replay passed 167 checks at Landing Bench, covering hand fabrication, seam search, a solar-powered mine and press, pausing a belt to cause starvation, recovery, constructing and climbing two decks, moving production upstairs, delivering twelve frames and eight tiles and reloading into Heavy Industry. It travelled about 1.1 km on foot. The construction catalogue replay exercises all 79 preview models. The interface trial covers pointer focus, synthetic controller selection, pack capacity during crafting and restore.

A separate player used only screenshots and normal input commands to land on seed 307387, gather materials, build Hearth and reach the breathable cabin. This exposed a confusing lock prompt after the outer door opened. The prompt now distinguishes door movement from waiting for the next cycle.

### Construction, work clothes and local planning

* `frontier/transactions` uses a controlled sandbox fixture. Its 51 checks cover the full connection bill, invalid cables, anchor order, saved filters and rotation, duplicate prevention, refunding cargo in transit, occupied and unsupported group removal and powered remote stock.
* `frontier/daywear` plays through both sides of the lock. Low passed 73 checks with seven review frames. `frontier/specialist_station` checks three crew schedules, clearance, room changes, safe routing, emergency suits and restore in controlled rooms. A separate High stills test uses Continue on the campaign save from the first home.
* The Low terminal replay continued an ordinary colony and verified live loads, rates, pressure, map paging and controller/keyboard navigation. The rover order test covered a combined 31-process calculation, pinning, reloading and reopening from Construction.
* An independent screen-only player on seed 307387 completed Foundations in a different layout with one solar array. After a manual save and reload, three more frames reached the depot in 39 simulation seconds. Their feedback led to port labels during placement, line pricing before installation, a distinction between waiting and blocked belts, and network-specific map rows. This remains a small sample of accelerated play.

### Gallery routes and atlas

The 1,743-check cavern fixture sampled 189 paths over four seeds, including 100 Jolt contact probes in Frost Columns. The narrowest sampled headroom was 3.37 m. The dedicated terrain and clast tests passed 757 and 38 checks. The Low atlas replay passed 280 checks for endpoints, connected branches, clear survey posts, keyboard and simulated controller selection, slice height and a saved exit pin. We viewed a natural entrance, a lit underground branch and its directions panel in Low and at 1920 × 1080 using High Forward+ on the software renderer. These measurements establish capsule clearance at the samples. A vehicle needs its own route.

### Fitting a route through a working yard

Run `tools/check.sh frontier/route_changes frontier/transactions frontier/industry eva`. The controlled rework test uses a solar array in the middle of a 23.85 m belt. The bypass extends to 25.48 m and costs two plates. The 55 checks cover a short payment, a disabled belt with cargo already moving, fractional progress, a reversal, blueprint reuse, an elevated crossing, refunded material and an unpaid sandbox build. The walking test includes a standing jump at two overlapping guideways.

An independent pilot's oxygen line crossed a depot and a battery. In a disposable copy, `tests/frontier/reroute.gd` opens the electrolyser's network tab, selects that line and reviews the replacement before fitting it. The 22.16 m run became 23.22 m with 11.3 m of head left. Both lengths fit within one tube. All 21 Low checks passed, including persistence after quickload. This optional replay needs the original pilot checkpoint. The geometry and stock tests above generate their own plants.

The revised campaign replay accounts for different belt costs and transit times. It checks the actual iron count after assembling the vehicle parts. If necessary it orders the remaining batch at the furnace. At the suit warning it returns to the airlock to refill before resuming the shift.

### Recover a stalled electrolyser

The independent pilot found a 10.49 kW load during ridge shade, a single available 6 kW bank and a remote store on another circuit. Replaying that save, then adding an empty second bank in memory, passed 16 headless checks and 21 graphical checks. Both power panels switched from suggesting more available output to identifying bank 040 for a charge. The pilot recovered independently by fitting a cell. The 19-check reserve fixture also exercises isolation, a constrained cable, priorities and conservation during diagnosis.

### Housing and crew admission

Continue a Heavy Industry journey with `tools/frontier.py --quality low --resume PATH --through quarters`. The 97-check Low route took four frames out of upstairs storage, crafted and carried the rest in two loads, snapped a Living module to H01, entered using the protected lock air and fitted one cartridge. It then placed a berth and galley, verified the first crew arrival, saved, loaded and maintained a watch through a requested five-minute shift. A copy of a separately played colony with a different room layout qualified immediately on restore. The 30-check housing fixture exercises pressure, loss of supply, separate residences, obstructed approaches and both forms of accommodation.

### Copy a production cell

Run `tools/frontier.py --branches PATH --quality low` against a journey containing the line and rollout saves. Fresh copies test a second production cell, the in-cab waypoint, a moving restore and roadside cutting. The primary campaign stays untouched.

The Low duplicate line replay from Foundations passed 65 checks. It saved the east press and solar panel, inspected a two-piece diagram, pinned a load of 3 frames, 2 tiles, 4 wire and 1 glass, and failed placement with stock missing. After supplying the parts it built the copy, checked the internal lead, verified that the original stock stayed in place and reloaded. It reconnected the two external sockets, added two waypoints to clear the old press and made seven frames in the copy. The 65 transaction checks also cover top-first recording, rotating a filtered belt, restoring load priorities, local and remote debits, blocked undo and template deletion. The lettering replay uses real UI inputs including simulated controller buttons.

### From ore to the first Kestrel

Run `tools/frontier.py --quality low --through rollout`. To split the route, stop at `--through assembly` and use `--resume PATH --through rollout` in a fresh output directory. The runner verifies the previous save's digest before copying it to another disposable profile. The report identifies the input and output digests for each leg.

The eight-stage Low replay from a new landing passed 505 checks with 83 frames and matching save digests across all seven handoffs. The engineer walked 2,196 m. At the driver seat the colony clock read 3,294 seconds, including accelerated shifts. This is a rehearsed input route. It does not measure first-time campaign duration.

* The site had a working press, mine, elevated store and two solar arrays. The engineer isolated the original feed, gathered supplies, then built a smelter, precision cell, reserve bank, two more panels and a second depot.
* A portable cell restarted the grid in shadow. The engineer ran separate feed and return belts, queued work at three stations, carried basalt and silica, entered Hearth, acknowledged the storm warning and advanced to steady sunlight. Two of four panels were lit when the clock stopped.
* The depot received a chassis, two hub motors and a rim upgrade. All three machines completed their queues. The engineer collected those parts, placed the rover and boarded it. The console replay also covers cancellation, controller quantities, filtered recipe replacement and the field substitution estimate.
* The standalone workshop trial passed 190 checks. It reproduced a deadlock with two spare wires and two spare plates before the ordering fix. The case now finishes on the same raw quote, including through reload. A late packet can reach a station after cancellation without blocking the next order.
* The separate shadow trial reproduces the ridge above a second pilot's four actual arrays, including a brief gap before sustained Sun. The Low recovery replay used that pilot's manual save, with a rim at 79.5%. The bank retained 0.93 kWh after completion.
* A separate drive from a Kestrel checkpoint reproduced a 120.91 m chase-camera error. After the fix, the first switch put the camera 12 m from the chassis. A quickload at 8.45 m/s resumed at 8.42 m/s. The Low drive passed 26 checks using keyboard and controller events. This short route encounters a boulder after 117 m. Reloading the original Low rollout checkpoint in Forward+ at High passed ten checks. The 1600 × 900 cockpit and exterior frames show the same colony and the save digest was preserved.
* The control room fixture checks shared electrical circuits, air readings, control desks, emergency lighting and nearby display allocation. Low and High are separate tests with a fixed colony.

Review hardware uses Xvfb and Mesa llvmpipe. VSync cannot be changed here. The native Windows runtime, physical controller and target GPU remain open. See [defects](DEFECTS.md).

### From rollout to the first survey

At E −576, N +804 the pilot stopped on a 3.47 m boulder with only about 2.5% of vehicle weight on the wheels. A second attempt from an unmodified copy in Low confirmed the warning, jacks and reload partway through the stroke. The replay covered 14 m, topping out at 1.76 m/s during the crawl. The pilot recovered independently. From another copy, the reverse run passed 29 checks. The forward continuation passed 30 and stopped within 2 m of the pinned ice seam. The standard ice grade fixture reconstructs the contact on surveyed geometry with empty, standard and upgraded loads. Use `--incident` only with a disposable copy of the saved incident. It quicksaves over the copy.

Run `tests/frontier/ride_pin.gd` in a disposable copy of the seated rollout checkpoint. The Low replay passed 22 checks including dismount, ice scan, selecting the deposit with a controller, reboarding, both cameras, closing the chart, loading from the seat and clearing the pin. The second pilot verified the bearing and marker in both views on their own route. The range is measured from the rover even in chase view.

Extend the same Low campaign with `tools/frontier.py --quality low --resume PATH --through survey`. The ninth chapter passed 18 checks and captured six frames. The route drove 422.8 m at up to 11.2 m/s. It started in the cockpit, used low range and chase view for the turnaround, selected high range from a controller event and returned to the workshop. The traction pack drew 132.73 Wh and gained 25.70 Wh on braking. Acceleration, contact and electrical losses are simulated. These figures describe this route in the game.

* On a fork of the same rollout save, `roadside.gd` passed 29 checks at Low. A 3.1 m stone blocked the chassis. The operator backed up, stepped out, cancelled one cut, split the rock with 4% charge, recovered 6.72 m³ of loose fill, reloaded, checked the parked vehicle settings and drove through the opening.
* On a copy of the independent pilot's fourth manual save, `hatch.gd` passed 17 checks at Low. It walked back to Hearth and tested the real outer door by pressing against it. The ramp was clear and the operator entered breathable air without backing up.
* The electrical test passed 25 checks. It verifies a 6.1 kW demand on a charged 6 kW bank, shared discharge, wire losses, interruption, full charge, isolation and the energy cost of charging cabin reserves. The 55 construction transaction checks include local stock and in-flight parcels. Clast and pressure suites passed 38 and 87 checks respectively.
* Legacy vehicle physics tests covered normal driving, payload braking, obstructions, switchbacks and the polar route. Native hardware validation remains open.

### Reading a Kestrel load

Run `tools/check.sh frontier/rack weighbridge/reading weighbridge/transfer frontier/transit`. The controlled rack fixture passed 96 checks. It fills the original chassis to 1,100 kg, fits cargo suspension, takes the load to 1,600 kg and spends the material at a nearby construction site. Seven further product types test small weights and packaging after the deck empties. Allow one 10 Hz freight tick for the three real-world gauges to catch up.

An optional independent save replay in `tests/frontier/cargo_deck.gd` passed 71 checks on Low. The operator opened a Tern drive kit plan from the recorder on a controller without changing the saved trail, transferred three units of ice, loaded a 0.4 kg tube and checked a mixed hold before reloading 33 kg of ice. The labels on both sides and at the tailgate follow the same mass as the manifest and suspension.

### Heavy Industry and power limits

The tenth Low chapter, `tools/frontier.py --quality low --resume PATH --through heavy`, passed 88 checks with 18 frames on the saved survey. Across the ten connected chapters, 611 checks and 107 selected frames cover landing to the first Water and Air objective. The colony clock reached 4,046 seconds including accelerated shifts. The ten chapters were recorded across several development revisions. They establish continuity of the unmodified save files, not single-revision timing.

The operator capped a 197-parcel ore stock at 60 without discarding it, requested the steel, gear and motor shipment, placed 13 local process orders and collected basalt. The clock stopped when the 6 kW bank could not carry 6.28 kW in shade. Fabricated plates and wire, gathered silica and commissioned a second bank. The two banks supplied the full load. Time advance stopped again for a storm warning and then for local delivery. The eight steel billets, two hub motors and two gears were accepted. A cold reload verified the new era.

* An independent Low player continued their fourth manual save with a different layout. They completed Kestrel, drove 567 m, used recovery jacks after a rollover, delivered Heavy Industry and saved Water and Air at 41:03 on the in-game clock. Their test used normal controls and screenshots. Their choices prompted changes to buffer accounting, the 6 kW warning and the airlock threshold.
* The controller staging replay passed 28 checks, including unloading six basalt for later orders while a different recipe ran. The power screen replay passed 20 checks across the short and full-cycle forecasts, equipment filters and the cabin backup.
* 240 workshop checks include two parallel intakes, preloading, in-flight claims and releasing the last spare plate. 36 daylight checks verify read-only grid simulation, priority shedding, the horizon, battery service and finite reactants. 58 construction checks cover limits copied into a blueprint.

### Shore power for the first resident

The clean Low replay of `8f7daa4` passed 726 checks and produced 122 review frames from landing to the furnished quarters over 11 cold launches. The separate regression run found a teardown error in the H01 test. Keeping the ramp view alive through deck removal fixed the error on ten consecutive launches.

Use `tools/frontier.py --quality low --through shore` to extend the route with local power for Hearth. The engineer refills at H01, mines hand samples on opposite sides of the home and builds a dedicated bank and two arrays. The independent chapter passed 67 Low checks with six frames. Grid 002 supplied 3.09 kW with Inez present. The pilot waited for both the internal reserve and the bank to charge before saving and reloading.

## Original campaign archive

## Release checks

The clean GitHub checkout at `6bfff9e` passed **131 of 131 cases**, each in a separate profile. This includes 42 scene replays with drawing disabled. The [campaign report](CAMPAIGN_QA.md) covers a second clean run from landing to free play with 2,658 input checks at 48 stops. There is separate [independent player evidence](#independent-route-from-the-fifth-order-to-mars) and a [gallery](GALLERY.md) from the actual game.

Three cases logged the [Jolt job wait](#t01--isolating-the-jolt-warning) under accelerated fixed steps. Repeated the same three in isolated profiles on the ordinary clock, capped at 60 Hz with drawing disabled. All three exited normally without warnings.

| Case | Ordinary-clock result |
|---|---|
| EVA | 37 checks. Standing jump airborne for 2.133 s with a 0.913 m apex. Running jump reached 1.387 m. |
| Loaded braking | 242 checks over 24,408 samples. At 1,100 kg on an 18% climb in low range, peak speed was 2.18 m/s against a 2.2 m/s target. |
| Polar road | 927 m each way. Outbound empty in 122.2 s and back with 1,100 kg in 133.3 s. No airborne time recorded in either crossing. |

```sh
for trial in eva vehicles/payload vehicles/polar; do
    LF_PROFILE="$(mktemp -d /tmp/lf-replay-clock-XXXXXXXX)" \
        tools/lf --headless --disable-render-loop --max-fps 60 -s "tests/$trial.gd" -- --preview || break
done
```

These physics checks do not measure graphics performance. For native Windows execution, physical controller tests, hardware antialiasing, the audible mix and Fedora frame times, follow the [target-hardware plan](BENCHMARK.md) and the [open items](DEFECTS.md).

## Foundations

* Godot 4.8.stable.official.6b1d9928d and Blender 4.5.18 LTS are installed. Original empty scaffold started in X11 via isolated Xvfb at 1280×720 Compatibility and 1920×1080 Forward+ with Mesa llvmpipe. This confirms renderer startup only. The OpenGL driver rejected a VSync change.
* Verified official Godot 4.8 template archive against the published SHA-512 digest and extracted Linux and Windows x86-64 release and debug templates outside the repository.

## Acceptance matrix

Track cold starts, controls on both devices, EVA and loaded vehicles, construction and refunds, power failures, logistics jams, campaign reachability, interrupted saves, menu recovery and long runs. Inspect each feature using player inputs and then retest fixes. Record evidence and the build used. Keep accelerated scenario tests distinct from fresh-play evidence.

## Hardware pass still required

Use a Fedora RTX 4060 Ti computer and record CPU, driver, RAM, VRAM, resolution, build and operating system. Run the same fixed route three times at each preset. Include arrival, the airlock, vehicle traversal, a busy construction site, an advanced settlement and launch. Record CPU and GPU times, frame-time percentiles, memory and hitches. Validate a native Windows run and physical gamepad separately. Development-machine timings provide no target performance guarantee.

## Surface study

* The first arrival time left Landing Bench in terrain shadow. Adjusted the projected local azimuth to 107.5° and tested the revised district. All eight site centres have valid normals and accessible level pads. Earth and Sun are above the hatch horizon. Cold Cut is shaded.
* Captured 960 × 540 Forward+ ground, overhead, ice-basin and long-lens Earth views in Godot on software Vulkan. First visual pass reveals excessive fine noise, shadow banding on slopes and missing exposed bedrock. The fine surface needs another pass before art acceptance.
* Terrain-only native development export succeeded with Godot 4.8 templates for Linux and Windows x86-64. Checked all four relief strips were in the pack, launched the Linux executable headlessly, and inspected the Windows PE32+ header. No Windows execution or packaged gameplay claim.
* Independently inspected cabin framing, access ramps, rover silhouette and initial exterior habitat render. First rover required a mechanical wheel and bumper redesign. First rock models had regular rippling, replaced with irregular fracture fields. In-game asset review remains open.

### Landing vehicles

* Blender prototype → revised master → GLB → Godot 4.8. Corrected overly smooth wheel guards and solid road tyres, a crossbar obstructing the cockpit readout, a label buried by a side console, and a collision between the crane load and rear starboard gear. The Blender sweep covers 63 discrete poses. Run `tools/lf --headless -s tests/structures.gd` for 237 additional game-side crane samples, the hatch endpoints, correct staging, cargo visibility, instrument text and six wheel contact datums.
* Captured Forward+ 960 × 540 and 1280 × 720 game views of the hatch, landing gear, cockpit and vehicle. The first interior blew out the plated labels. Reduced local energy and specularity. An A/B sequence isolating shadows, ambient occlusion, microdetail and caster bias traced the lines across the landing bed to grazing self-shadow. Shifted the height field in the shadow pass while keeping vehicle and gear bias low. Rechecked the near terrain and wheel contact at High.
* Independent High review confirms the view through the hatch, driver instrumentation and revised geometry. Track the distant terrain pattern and reflected glare separately. These are staged in-engine views. Actual walking and driving acceptance is outstanding.

### Cabin, relief and suited traversal

* Compared five 1280 × 720 Forward+ High views of Hearth H01 on the landing bed. An independent review found bright disks reflected over the workstation in the initial rig. Reproduced with `hab_bench`, applied an anti-glare finish, reduced overhead specular energy, and rechecked the identical desk and corridor cameras. Tiny cabinet labels still lose detail at 720p.
* Verified both authored vessels. The game collision test now covers 18 ramp heights, 12 interlock rays through a rotated installation, emergency light restoration, compartment boundaries and crew labels. `tools/lf --headless --fixed-fps 60 -s tests/eva.gd` walks a real suit capsule up and down the lander and habitat, through operating doors and across both surfaces. Measured 2.133 s flight and 0.913 m apex from a 1.72 m/s boot impulse, with no in-flight acceleration other than gravity. This is a scripted component test.
* A diagnostic isolation of albedo, horizon and surface normals traced the four-metre ridge grid to cubic image resampling. On a plane, four successive one-metre rises measured 0.95, 0.77, 0.95, 1.33 m. Catmull–Rom interpolation at the survey vertices restores a constant gradient without lowering sample density. Rechecked site normals, opening sightlines and the High exterior view after regenerating the district.
* Two unthrottled physics tests printed a transient Jolt job-system wait. Both completed. Retest under real-time input on the primary machine.

### Vehicle dynamics and operator controls

* [Kestrel driving notes](DRIVING.md) include the physics assumptions and sample route. Reran the 69 flat-bed, grade, barrier, payload, assist and speed controls checks in Godot using the real body. Also reran the two 927 m polar traversals on the corrected terrain. The first straight-line trial rolled on the oblique rim. The route via (−368, −335) kept wheel contact both ways. Scattered boulders and player construction are deliberately absent from this isolated route test.
* Run `LF_CACHE="$(mktemp -d /tmp/lf-option-test-XXXXXXXX)" tools/lf --headless -s tests/options.gd -- --scratch-options`. The test refuses a regular profile. It currently checks 218 option, display rollback, persistent remap, audio and simulated input expectations. This is separate from graphical settings interaction and physical controller acceptance.
* Checked all original foley edits, head and tail crossfades and Vorbis loop import flags. A rapid test quit sometimes left playing audio streams held by the driver. Reproduced with verbose output, stopped the mix before freeing the players and allowed the driver to process the last buffers. Both accelerated headless repeats exited cleanly.

### Arrival, title and restoration

* The start scene now loads the playable expedition through the title, mode picker and loading screen. The graphical replay uses ordinary keyboard and mouse events from the menu through hatch, ramp, crane controls and both pallets. Verified that opening the second pallet twice still leaves exactly 18 frames. Captured the opening in Forward+ preview and separate 1920 × 1080 High views through the real helmet. Reviewed lighting, ground shadows, Earth, prompts, cargo and reach.
* The 1280 × 720 menu replay exercises simulated controller input across six settings tabs, display rollback, a button swap, discard, unlimited sandbox selection and pause. It then walks, saves, walks farther and reloads through the confirmation menu. The suit returns to within 5 cm of the recorded point. Independent review caught the overlapping display notification, ambiguous stick directions and empty help panels. Rechecked the affected views after revision.
* On Low, saved during crane travel, let the first load land and reloaded the original suspended pose. Unpacked the manifest and repeated the interruption during a jump. Also exercised repeated overwrites, invalid state rejection, interrupted first write, damaged primary, last valid fallback and protection of future-version files. A fail on the first airborne test exposed a seat reset overwriting the saved velocity. The retest passed. Process relaunch, physical hardware and a complete independent campaign are still open.
* Use the following commands from the project root. A separate scratch directory keeps test saves isolated. The graphical tests run at fixed physics intervals, submitting only selected views to the software renderer. These are deterministic input replays, not performance samples.

```sh
tools/check.sh
tools/replay.sh "$PWD/captures/opening" --preview
LF_TRIAL=tests/visual/panels.gd tools/replay.sh "$PWD/captures/panels" --preview
LF_TRIAL=tests/visual/continuity.gd tools/replay.sh "$PWD/captures/restore" --quality=low --select=turn,interrupted,hold_b,resumed
LF_SIZE=1920x1080 tools/replay.sh "$PWD/captures/high" --quality=high --select=earth,threshold,turn,hold_b
```

### Field works review

* Ran the nine powered rigs over 17 articulation samples each, tested rail-head alignment and through-track height at both sockets, and moved six loaded carrier types over three physical spans. Checked light state independence and power isolation. Checked that a Tern table extends 3.692 m and the umbilical can reach a physical depot socket. The final stage has 2,951 assertions. Repeat using `tools/check.sh visual/works`.
* Inspected staged Godot 4.8 Forward+ Low at 1152 × 648 and High at 1440 × 810. Reviewers caught a header and side decal conflict at Harbor, an apparent contact gap under a Tern wheel on Low and the press retaining its illuminated panel without power. The Low repeat at 1280 × 720 shows blanked controls, a single amber lamp and cold dies during a fault. Recheck the separate Low tyre contact concern during travel.
* Reproduce using `LF_TRIAL=tests/visual/works.gd LF_SIZE=1440x810 tools/replay.sh "$PWD/captures/works" --quality=high --select=line,die,works,plug,volatile,haul,tray,no_power`. These are inspection views at Departure Terrace. Production, construction and driven convoy acceptance are independent.
* `tools/check.sh sim/grid` breaks a wire, isolates a battery, starves a line, adds a second source and verifies forecasts and actual terrain shadow. It checks conservation at each of 4,320 one-second samples over two compressed days. Increasing the restart reserve reduced press shutdown and restart transitions from 94 to 29 under the same marginal installation. This is a simulation test.

### Freight corridors

* [Driving and timing measurements](ROUTES.md) cover all eight destinations. The initial simplification of the recorded tracks failed at Far Spur with a turn that was too tight and at Departure Terrace with a boulder on the line. Retried different waypoint densities on the measured trip before proposing pins. No clearance, terrain or steering limit changed. The next run passed both locations and stopped short of the last site. A fresh full regional drive completed with zero failures.
* Reran the independent Cold Cut drive with two retrospective loading faces, ten survey checks and twelve evidence checks. A gap in a trip survives a save, a new partial drive preserves older complete trips, old wheel tracks expire, accepted routes retain proof and a later building is detected. Still pending is play through the actual dispatch controls.

### Field simulation, pressure chain and materials

* The full headless regression now includes 17 fixtures. Reproduce the new industrial checks with `tools/check.sh sim/recipes sim/yard sim/grid sim/generators`. In the starter fixture 18 initial frames cover H01, two arrays, a bank, a mast, a depot, a miner, a press and one rail span. At 302.75 seconds the press had made 15 frames from 33 delivered pallets, leaving one unprocessed. Cutting the feed stops the carrier. A snapshot mid-span, subsequent restoration and deconstruction keep stock balanced. Picking up or spending distant stock fails.
* The [process index](ORIGINAL_RECIPES.md) describes 113 rules across 103 products. The graph checks cover phase reachability, data integrity, alternate processes, and mass limits. Seventy-one rules need multiple inputs. The deepest dependency spans ten steps. This test does not establish campaign pacing or player availability.
* Three pairs of gas lots returned three lots of water and 595.20 kW·s of simulated electrical energy. The test exercises a link failure, save and restoration, filling and emptying the water tray and cancelling a part-used batch. A separate two-span transmission fixture connected 1.60 km of cable. Saturation reduced available baseload. After a cooling upgrade and a reduction in demand, the thermal indicator fell from 0.76 to 0.32. The industrial clocks and load limits are game abstractions.
* `LF_TRIAL=tests/visual/quarters.gd tools/replay.sh "$PWD/captures/interiors" --preview` assembles an H01, C02 and W03 in a sandbox fixture, walks the suit in and out through interlocked doors, pauses inside the airlock, tests priority power and a pressurised suit refill, and restores from the lab. Keyboard and mouse drive the walk. The initial assembly and room population are scripted. The first graphical replay completed 642 checks with no errors. Rechecked the exterior camera target in a subsequent test.

### Field construction and finishing line

* Replayed the pressure chain at High in a 1440 × 810 window and repeated the 642 checks. The second run also exited cleanly.
* `LF_TRIAL=tests/visual/first_light.gd tools/replay.sh "$PWD/captures/first-light" --preview` uses controller, keyboard and mouse events from a new campaign. The first 63 checks include locking advanced equipment, invalid dig sites and overlaps, projection rotation, construction from eighteen supplied frames, an automatic grid, a relay camera, partial and complete salvage and a replacement mast. Six frames remain for the mining line.
* `tools/check.sh sim/turnout visual/finish_line` exercises a two-way junction with a retained reservation, filters, power cut and resumed loaded turn. The 1,957 simulation checks are separate from the 337 checks of the assembled machinery. Reviewed the close turn on Low in the main Godot scene. The latter uses scripted placement and initial material, with a separate camera for inspection.

### First Light to Beneath the Ice

* `LF_TRIAL=tests/visual/first_order.gd tools/replay.sh "$PWD/captures/order" --quality=low` starts with an empty player profile and the normal title menu. All movement uses window input events. No warp, scripted construction or inventory grants. The first run completed 157 checks. The second entered Hearth on foot and delivered inside, also 157 with zero errors. Physical controller and real-time hardware response remain open checks.
* The player crossed 80.1 m by power lead, aligned miner and press at Kiln Quarry and spent the last frame on a sled line. The replay opened a breaker, cut a conveyor, recovered both, switched tools, rejected a locked process, followed an ingredient to its source and pinned it. Reloading mid-delivery kept the travelling load, its distance along the rail and the pin. A remote session could read the order but could not deliver. Interrupted time advance manually, waited to the third and twelfth printed frames, collected twelve, walked back through the airlock, delivered and confirmed the new order and unlocked driver seat.
* `tools/check.sh sim/receipts sim/bill` covers material calculations and relay loss, local operation, partial order receipts, power failure and recovery. Each planned process list was replayed against actual input and output bins in the test, including excess batches and by-products. The default empty-stock orders require 36, 51, 78, 121 and 444 machine cycles. These are production estimates. They exclude equipment, transport, staffing and all construction beyond the goods listed in the order.
* `tools/check.sh visual/parcels` checks the cargo cache, automatic near and far scene changes, marker text, colour bands and loaded mass. In a scripted sandbox the depot loaded and unloaded each of six products into Kestrel. Reviewed the parked rack and a row of sample packages on Low. The first 719 checks passed. The samples were inside the lander shadow, so the follow-up switches on the engineer’s work light.
* Repeated the rack inspection at High with the lamp on. 720 checks passed. Reviewed ingredient counts, phase locks and the complete delivery panel in the 1280 × 800 window after adjusting the language.

### High country

* `tools/check.sh visual/map` uses the field kit, maps the landing station, selects Cold Cut, switches between terrain, slope, shade, cable and freight layers, pans and zooms from a simulated controller, saves an arbitrary marker, reloads and exercises tap and hold on the tool wheel. Reviewed rendered samples and repeated with 80 checks and zero errors.
* `tools/check.sh visual/ice_road` includes First Light. The optional test argument `--resume` loads the latest save through the title menu. The test uses controller axis events and brake presses against the simulated six-wheel vehicle. Its pilot follows landmarks by steering toward the next bend. No direct velocity or transform writes. The first drive from a seated save covered 922.5 m with a maximum deviation of 1.24 m, ending on foot in Cold Cut. Dedicated route simulations and this campaign run use separate drivers.
* Repeated at 1280 × 720 Low. Continued the first campaign in Hearth, aligned both arrays, advanced 180 s and collected 13 frames on foot. Boarded the driver’s side and exercised both camera views and wheel controls. Stopped and dismounted at the trench on the first attempt. Reviewed eleven captures and all 24 checks passed. Substantial terrain shadow at the ice seam prompts a follow-up test with the headlamps.

### First ice haul

* Continued from the cab at Low and compared five shots after adding automatic headlights. The repeated input run included the manual override and dismount with the helmet lamp. Nine checks passed. Manual switch settings are recorded alongside the traction pack.
* `tools/check.sh sim/shore` passed 3,571 checks. The inverter and the drive use one charge value. Tested local priority, wire and conversion losses, storage pickup after departure, charge saturation, forecast, isolation, removal of the socket and the driving reserve. One vehicle can be connected to only one station at a time.
* `tests/visual/frozen_feed.gd` placed the extractor and bank from the rover's landing position, deployed the service lead through the local menu, waited, saved and restored under load, then transferred ten frozen loads into Kestrel. The repeat on Low passed all 34 checks and ten captures were reviewed. Both cable endpoints and the mass readout are visible during the run.
* `tools/check.sh visual/haul` covers the complete sequence from the lander. The separate return leg from a seated quick save passed eight checks. The laden rover turned within the seam, climbed back under its own power and stopped within transfer range at Harbor. Its odometer recorded 1.863 km in total. The outpost finished ten more loads while the rover was away and retained 0.099 kWh.
* Repeated the complete haul from a fresh profile through the title screen, the first order, both legs of the journey, a loaded save and a dismount at Harbor in a single input replay. All 221 checks passed. The scripted driver recorded a 1.863 km round trip using 48,041 engine steps. This is evidence for continuity, separate from measuring first-time campaign length.

### Auxiliary power in operation

* `tools/check.sh sim/generators` now includes incomplete towers, an open isolator and restoration. All 9,367 checks passed. The fixture ran an industrial demand over two spans totalling 1.60 km. Sustained heat reached 0.76 before a cooling upgrade and dropped to 0.32 under the second load. The fuel test checked the conserved reaction budget through isolation and save/restore.
* `LF_TRIAL=tests/visual/power.gd tools/replay.sh "$PWD/captures/power" --quality=low` uses a controlled sandbox scene with an independent fuel cell, press test load, two pylons, a storage bank and an unfolding power lander. The initial check wrongly expected the other end of a broken link to go dark while still connected to a charged bank. The revised check verifies battery pickup and then loss of supply on isolating storage. Reviewed the gauges, mast contacts, deployment animation, mechanical isolator and separate heat signals. All 430 checks passed on Low. Five further checks use a virtual controller to open the parts list from the selected build, inspect its dependencies and return to the catalogue.
* Repeated the six operational views at High, 1920 × 1080 in Forward+ on the development software renderer. The 430 checks passed. The verbose texture-format diagnostic tracked as R01 remains under investigation.
* Repeated the first mine assembly and save/load at Low after the terrain and rig review. Reviewed seven views including the unoccupied seam, restored miner, angled lead, cargo readout and both sides of the door. All 34 checks passed. Compared the same zoomed power map before and after reserving space around the nodes (80 checks). Reviewed three 1280 × 720 panels for the F40 parts and work list from a gamepad selection (435 checks).


### Workshop, second shift and advanced freight

* `tools/check.sh sim/work_orders` ran 2,345 checks. Reversing trays, missing tools, live extension, recipe and pickup interlocks, switching, save and restore, invalid references, material recovery after disassembly and automatic restocking are covered. With all feed present and external power from charged test banks, the second order reached its depot after 35 operations and 281 transfers. Later orders finished from their quoted inputs, including the 370 operations and 4,297 transfers used for the initial flight bill. Peak load on that isolated line was 35.4 kW. These are component tests with controlled supplies.
* Rechecked local industry (651), relay and receipt accounting (29), bills (6,066), turnouts (1,957), auxiliary generation (9,367), vehicle supply (3,571), process data (1,423) and a clean campaign through First Light (157).
* Low graphical replay, 1280 × 720, continued the actual returned ice haul. The operator unloaded ten frozen loads, walked to Kiln Quarry, installed a second miner, ran a 47.7 m conveyor and connected the depot to four tools. `tests/visual/workshop.gd` passed 79 checks. The terrain rejected one mining site and a boulder prevented the first furnace link. The updated layout uses a clear route and checks the revised preview.
* `tests/visual/work_order.gd` continued from that layout. Reviewed the products, controller tab changes, replenishment toggle, whole order, supply bill, movement and stopped machinery. The revised Low replay passed 20 checks, interrupted the clock during a stall and restored the order at the same stage after quick load. The visible shortage names the material, load count and quarry.
* `tests/visual/recovery.gd` restored the workshop at zero solar input. An actual parked rover supplied the grid. Switching off some loads allowed other work to continue through the shadow. The return of sunlight and manual array alignment recovered the network. The 29 Low checks include two reviewed power views.
* `tests/visual/daylight.gd` crossed an empty low conveyor with a running stride, went back to Kiln Quarry and collected more frames. Nineteen Low checks passed. `tools/check.sh eva` also passed 19 checks. Sprint takeoff at full speed gives a 2.633 s flight and 1.387 m apex under the same gravity as the ordinary jump. The transient job-pool warning T01 recurred in the accelerated component test.
* `tests/visual/freight.gd` runs a separate controlled sandbox. Verified A04 road clearance from 0.34 m to 3.9 m, crane reach, operating indicators, P09 electrical load, power trip and switching propellant without losing feed. Rechecked after allowing for the six-second industrial restart delay. The 243 checks passed at High with four 1920 × 1080 stills. R01 is still present in verbose output.


A continuous input run of `tools/check.sh visual/work_order` from a new profile also passed 316 checks through the two surface drives, workshop commissioning and saving the scheduled job. Light and power timing can differ from segmented runs. The first pause on this pass was a shed load while one array still had light.


### Beneath the Ice delivery

Continued the saved first expedition by keyboard, mouse and simulated gamepad events. Resumed from the earned power recovery. Crossed the feed track, collected the next 12 pressed frames, put up two more S01 arrays, a second reserve bank and C02 at the rear of Hearth. The pressurised room restored suit oxygen. Completed all 35 operations with 281 conveyor transfers. The four arrays together produced only 1.4 kW at that point. Re-aiming them raised the available solar output while the depot's vehicle service cable kept the critical circuit running.

The manifest loaded 14 pieces weighing 596 kg. Moved one 105 kg ice load into the pack and returned it. Drove between the habitat ramp and the array field, parked 6.8 m from Hearth, dismounted, entered H01 and signed off the order. Confirmed empty truck, two receipts, one resident slot and phase three. The first Low graphical capture was interrupted at the final turn. A relaunch from the loaded vehicle save completed the drive and delivery. The invitation and staff routines are separate checks.

* `tests/visual/quarters_order.gd` exercises the wing and shift clock. `tests/visual/second_order.gd` covers the end-to-end sequence or resumes a campaign at the workshop.
* `tests/sim/receipts.gd` checks 42 transfer and radio conditions including partial shipment, repeated action, excessive mass, loading distance and portable frame conservation.


Repeated the entire loaded trip on Low at 1280 × 720 after revising the parking guidance. All 39 checks passed including the hand transfer, the route, dismount, fourteen-piece delivery and unlock. The related yard, automatic row, relay and fresh First Light runs passed 651, 2,345, 42 and 157 checks respectively.


### Field kit and first watch

The High replay drove the loaded Kestrel from the workshop to Hearth at 1600 × 900. All 12 checks passed. The first specialist arrived at the ramp after the second delivery, cycled the working pressure lock, changed out of the EVA layers, crossed the linked room, unpacked and sat at the power console. The High run passed 433 checks, including save and reload in the chair. A later headless run also verified her attention to a visitor. Its longer observation of that turn shifted the sampling times, giving 429 checks. The seated pose shows a supported boot and clear chair back. Final contact between hand and keyboard still needs a side view.

* `tools/check.sh hands/rig crew/rig sim/airlock visual/reader visual/quarters visual/panels visual/continuity visual/watch_floor` passed all eight trials. The two skeleton tests cover 3,167 and 4,590 measurements. The pressure tests cover 250 relative arrival times and supply combinations plus startup during the pressure cycle.
* `tests/visual/reader.gd` sends a survey pulse, confirms a habitat, hides the hands in the pause menu using controller events and verifies that surveying remains available.
* The first accelerated three-specialist run stopped in the airlock on initial pressurisation. After the fix, the 515-second simulated watch passed. At least two specialists worked together in W03. Inez, Sam and Noor began eight, six and six work periods. The closest observed separation of their rig origins was 0.72 m. Each occupied doorway was fully open, and the largest change of position in one 60 Hz step was 30.3 mm.

High stills are actual Godot Forward+ views from the development machine. No target performance or Windows runtime results are implied.


### Engineering channel

Auditioned the seventeen processed lines over suit, cabin, factory and vehicle ambience. Eight offline listening mixes peaked below 0.71 on a linear scale. In Godot, `tests/crew/channel.gd` passed 85 checks including bus selection, line duration, pause and resume, subtitle and conversation order, save validation and the ignition override. A campaign replay from the parked truck heard Inez at the ramp and when the pressure lock opened. Both lines stayed marked complete after quickload. This test exercised the events and the playback clock under the dummy audio driver. Physical speakers and a controller remain target-machine checks.

### Provisions

The board replay in `tests/visual/provision_board.gd` resumes the save after the first shift. On Low, 18 checks passed. The engineer looked at Inez and pressed X, changed pages with the shoulder button, selected a batch with the D-pad and tried to transfer water from an empty pack. The six water pallets stayed in the store. Tab and the room console reached the same panel. A quickload preserved fractional consumption.

The headless provisions, three-person work and room tests passed 50, 17 and 669 checks respectively. Three further checks cover emergency rations before the first planting. Scenarios included an empty oxygen store, a dark nursery, a full pantry, a depot with an active order, recovery and a crop across a save. Repeating the watch in the commissioned test base gave 0.745 m minimum separation between crew origins.


### Close shadows and visor

Comparisons on the same landing slope showed a repeated dark grid across the horizon when full-range contact shadows were active. The new Forward+ pass reads resolved reverse-Z depth, follows the Sun for up to 32 cm at the receiver and fades from 6.2 to 16 m. The directional cascades and terrain horizon still handle long shadows. Screenshots with the pass enabled and disabled show the pad edge and individual rocks darkening at close range. The repetitive pattern is gone in the grazing view. The game keeps contact shadows optional.

* High at 1440 × 810 passed 15 checks including two controller changes to Contact shadows. A second pass verified the scan pulse clears the animated dial and the placement message reports the cable state at the time of installation.
* Ultra at 1920 × 1080 passed 14 checks with the full reader and placement sequence. Two extra diagnostic frames froze simulation and temporarily disabled TAA jitter to compare the landing foot. The survey and placement frames used the normal Ultra preset.
* R01 reproduces with a lone moving sphere in a new scene on software Vulkan. It occurs with the TAA setting enabled at both native and reduced resolution. In the same test it did not appear with TAA off, individual SSAO, SSIL or SSR passes, bloom, MSAA 2× or 4× or FSR 2. It also appeared before introducing the close shadow pass. Keep the target-PC temporal stability check open.
* Regression runs passed all 222 settings checks, 157 fresh first-order checks and 42 receipt and relay checks.


### Departure fitting

Rebuilt the measured interface checks against the published GLBs. The oxygen and hydrogen couplings meet the east tower. The two spacecraft share the same docking radii. Four landing shoes settle at deck height. S13 has a measured 11.666 m opening and 4.853 m overhead. At 10 mm sampling intervals the largest wheel-to-tangent discrepancy on the crossing was 0.23 mm.

`tests/visual/flight_deck.gd` runs 1,022 fitting checks in a controlled sandbox at Departure Terrace. It exercises the tank bands, shutter, heat doors, capture ring, latches, camera mounts and pad sockets. Early captures omitted static meshes because the test requested a frame immediately after changing scene parents. The repeat waits for the scene to submit those transforms. Low and High (1920 × 1080) show the complete launch deck, rail span and spacecraft together. The close view checks the cargo mouth from inside the spacing between lift and shutter. This is a rig test. The campaign departure requires a separate acceptance run.


### Tern dispatch

* The controlled site in `tests/visual/roadboard.gd` uses two powered stops at Departure Terrace. Low at 1280 × 720 and High at 1600 × 900 both passed 41 checks. Opened the exchange with E, rejected commissioning without a drive, armed a new survey and reopened the terminal. The fixture recorded a 35 m straight-line approach. Used the D-pad, face buttons and Enter to select cargo, alter the minimum and limit charging to 1.35 kW. Checked Freight, paused a transfer with its pallet held, resumed and waited for a three-pallet delivery. Recovery needed a second confirmation.
* The separate controlled cycle in `tests/visual/tern.gd` took water out and brought ice back. High at 1600 × 900 showed the hoist lifting from its sled and the return load on the extended table. The camera moved outside the two columns after independent review. This is a mechanical inspection. The Harbor drive-in handler and real expedition review follow separately.
* The headless dispatch run passed 5,224 checks including cargo accounting, interrupted transfers, blocked approaches, charging, a full receiving depot, a changed manifest and the position of the recovery case. History, validation, regional routing, placement, production, provision, receipt, restoration and map regressions also passed.
* In the earned campaign the engineer chose **Road exchange and Tern** at the existing workshop. The job reused material remaining after the second order and requested 13 quarry loads and two fresh ice loads. Walked out through the working airlock and collected 16 frames. A first proposed tower location was correctly rejected due to relief. Placed a tower beside the quarry and built the field lab on the rear collar of the inhabited wing. Both were powered while the workshop ran.


### Grid operations in shadow

* On Low at 1280 × 720 the second 1,050 kg ice run reached a working depot and a new 826 m high voltage link. Continued in the input replay without rendering to drive back uphill, deliver the stock and attach Kestrel. Returned to Low for the walk into Hearth and the overnight shift. All four arrays went dark. The first supply alarm at 3,553.75 s interrupted work on the Tern. Isolated the lab, waited through shadow, turned the arrays and reopened the lab. The order finished at 4,912.75 s after 69 machine cycles and 845 pallet transfers.
* Exercised two independent Meridian sites in the controlled sandbox at Cold Cut and Landing Bench. Contact began at about 81 s. Viewed a pass, changed the remote share with the controller, isolated the receiver, reacquired the link and checked storage after set. The Low and High camera checks each passed 21 assertions. The separate mechanism sweep passed 1,551 checks.
* The orbital and storage tests passed 5,544 checks. An uninterrupted contact delivered 0.2233 kWh to the remote circuit. A single B01 there stored 0.073316 kWh. The revised projection matched this within 0.001 kWh without changing either bank. Tested a priority reserve, an isolated bank, recovery, a save between acquisition and link, blocked apertures and one shared transmitter over independent grids. Solar, rover service and auxiliary supply regressions also passed.

### Cold Cut in service

* Continued the first campaign with the manufactured exchange and Tern. The operator placed the station, selected the surveyed 921.67 m road, assigned an empty outward leg, chose ice for the return and tracked the first customer trip on the map. The signing replay passed 41 checks on each of Low and High. Local stills are under `captures/expedition/tern`.
* From the Service page, stopped accelerated time with the truck loading at Cold Cut and then waited for its arrival. The manifest showed nine ice pallets delivered, 1.84 km travelled and 4.13 kWh remaining. Repeated on Low with the keyboard (5 checks).
* Retired the previous intake, installed a 30° turnout and remade ore and ice approaches into one workshop supply line (47 checks on Low). Loaded the save, jumped the new operating rail, walked to the processing row, built thermal storage, put it first in the charge queue, connected an electrolyser and opened the actual third order (35 checks). Five tools, 49 planned cycles and just one outstanding load from Switchback Pass. The two replays and their saves use normal game controls. Local stills are in `captures/expedition/merge` and `captures/expedition/oxygen`.
* The intake test reproduces mixed feed, a manual delivery during transit, a filter conflict and a finished item offered in place of ingredients. 291 checks. Simulated high-volume turnout and workshop runs are separate from the campaign replay.

### Preparing a crowded row

The live third order halted at operation 17. The shelf count showed 72 / 72 despite the original review showing only 51. The sintering press and its incoming belt were holding materials from an earlier shift. The return loads went to the depot when it took control. Collecting twelve build frames through Cargo let work resume. Replaying the review now credits the 32 returning loads and warns about the 107-pallet estimated peak before a player starts the work. Storage requirements depend on timing. In the running test the operator needed fewer spaces because the machines worked in parallel.

The workshop tests passed 2,351 checks including the new mixed stock, open batch, moving load and inventory comparison. The planner passed 6,066. A separate Low campaign run passed 35 with the revised preview. Local views are under `captures/expedition/warehouse`.

### Handling on the road

* The D01 roof conversion uses a real H8 at the surveyed side berth in a sandbox. The operator sends water out with the truck and brings ice back. Paused handling twice by cutting power over the bed. At each stop checked for load duplication, drift, clearance of the loading shelf, correct labels on handoff and physical stowage when the service ends. 2,762 checks each on Low at 1280 × 720 and High at 1920 × 1080. Six frames from each are under `captures/benchmark/harbor`.
* `python3 -B tests/harbor/check.py` generated its private comparison poses from the Blender rig. Godot matched 1,188 samples in 30,945 checks. Use the Python runner for the comparison because the reference poses are generated at run time. `tools/check.sh routes/dispatch visual/tern visual/harbor` covers the in-game service. The dispatch simulation passed 5,331 checks including an obstructed roof, a boot below an outrigger and a rover entering the working area.


### Switchback and the third order

* Followed the paid freight build with the Low renderer. Drove a curved track past the rear of the field lab to Switchback Pass and installed an independent miner, bank and array. Took three loads of basalt into Kestrel. The return brought the odometer to 7.115 km. Increased capacity at the full workshop, deposited 246 kg, connected the traction battery and realigned the arrays. Outward, extraction and return legs passed 3, 27 and 24 checks.
* The Low run met the same shadow that first stopped the input replay. The shift clock acknowledged a loss of service, followed short openings in the terrain shadow and gave control back in sustained sunlight. The workshop completed 49 operations and 516 transfers. The power and production leg passed 33 checks. The regression run passed 488 outage checks plus the grid, orbital, generation, inverter, provisions, receipts, dispatch and guide-camera suites.
* Loaded 15 units totalling 502 kg into Kestrel, drove backwards through the service lane, parked 7.72 m from C02 and walked through Hearth to admit Sam. Long Shadow opened with both inhabitants booked, all three signed receipts and an empty cargo bay. 23 checks on Low. Captures are under `captures/expedition`. The 39 min 05 s on the production display includes a field trip and supply stops. It measures simulation time, not a real-time playthrough.


### Clearing loose rock

`tools/check.sh visual/splitter` starts at a clast that blocked a real storage expansion north of Hearth. A short hold leaves the rock in place. A full hold removes the targeted shape and its clearance record, with charge and neighbouring rocks checked after save and restore. Placed a reserve bank on the same spot. Low and High passed 33 checks each, with the fracture, ballistic debris, recovered pad and installation captured in `captures/benchmark/splitter`. The High run still reproduces R01 in the verbose Vulkan output.


### The second shift and its power kit

* In quarters, watched Sam enter the lock, cycle pressure, cross the internal hatch, unpack and check in. Requested the 23-operation F40 installation kit with the nursery lamps drawing their full load. By the end of the wait Sam had harvested the first tray. 138 checks at each of Low and High. The ongoing work order lost power to furnace 33. At C02, connected Kestrel, switched off the grow lights after the harvest and realigned the arrays. Completed all 260 pallet transfers. 20 Low checks on recovery.
* Drove back to the depot, released the finished row and selected the new F40 kit by gamepad. The hold, visible freight and driving mass changed together. Two radiators, a truss and a breaker weighed 95 kg. A separate pickup on foot refused a transfer beyond 10 m. Walked to the loading point, collected all five frames and saved. 23 Low checks. The 61-check receipt trial repeats the transaction limits, partial orders, ownership, exactly 12 m, missing parts, pack and truck overload and spending from mixed sources. The field delivery replay continues at Switchback. See `captures/expedition/sam` and `captures/expedition/field_kit` locally.


### Contact with the ground

* Reviewed the before and after of the angled A04 deck, the underside of Harbor on 277 mm of relief and a press on 431 mm. The survey test passed 680,354 checks across ground contacts, edge masks, quality switches, removal and streaming. See [reproduction](../art/footings/README.md).
* Entered a sandbox on the uphill side of the road exchange. Selected A04 in the construction book, placed it, inspected and dismantled it, repeated placement and used F5 and F9 on the second deck. Confirmed the soil is never drawn with the deployment overlay, the reference counts return to baseline after removal and a reload creates only one set of live contacts. Each of Low and High passed 33 checks. `captures/benchmark/footings` contains both. The initial camera placement uses a test-only starting position. The lander prompt is still present because the normal ramp traversal is skipped.


### Long Shadow in the campaign

* Continued the earned 95 kg kit pickup on Low. Collected 32 frames across two stops and drove Kestrel to Switchback. The approach and loaded outbound leg passed 21 checks. The campaign odometer read 8.87 km.
* Placed F40 from Kestrel and 18 frames. Verified zero credit while isolated. Built T12 and closed a 1.19 km link to the bench. Both powered trunks totalled 2,011.55 m at 13.04% grid loss. The unserved field operator needed an R01 to reach home. The relay reached 35 contacts. Verified a full minute on the inhabited circuit. The Low and High runs passed 33 checks apiece. At the end of each run the plant supplied 25.28 and 25.37 kW respectively after grid losses. The crew were on watch and no requests were shed.
* Used the relay to inspect the installation from above, resumed the original quarry and frame line, then booked the fourth production order at Harbor. The remaining bill was three silica, three ilmenite and eight quarry loads. The two runs had different existing stock. Each passed 22 checks. Replays in sequence are `tests/visual/fission_route.gd`, `reactor.gd` and `long_shadow.gd`. The 48 guidance checks join the default suite. These are input replays and snapshots using software Vulkan.


### Road crossing

* Ran `python3 -B tests/overpass/check.py --drive`. This runner generates the 1,641 manufacturing reference poses used by the geometry check. The largest wheel contact discrepancy was 0.0018 mm. A second run drove an empty Kestrel and one carrying 1,100 kg through opposite lanes with throttle, brake and steering. Both 36.04 m tracks passed freight validation. Checked 6,936 geometric conditions and 597 during driving. Camera plates are described in the [crossing notes](../art/overpass/README.md).
* `tools/check.sh sim/overpass visual/overpass routes/dispatch sim/turnout visual/harbor` passed. The 2,732 crossing assertions include separation at each transfer, exit filters, blocked receivers, powered restart and corrupt archives. Checked intake reservations and the five-order workshop regression separately.
* At Low and High, set up powered depots and mixed freight in sandbox. Used catalogue and build controls for S13 and both S12 leads. Isolated the cabinet with ice on the rising rail, saved, loaded, and restarted via the local console. All eight pallets arrived once. Each run passed 40 checks.


### Across the basin

* Ran `tools/check.sh routes/recon instruments/rig visual/mixed_input visual/mirrors visual/map visual/panels sim/long_shadow`. The route test now includes the loaded approach to Landing Bench, the east gate start, six landmark charts and braking checks at every sample. It passed 20,876 checks. The driver rig passed 1,069, mixed input 15, cockpit 14, map 80, guidance 56. Low and High graphical replays of the campaign cab passed 20 each, including a 56° view.
* In the paid campaign, plotted Switchback to Far Spur using the map controls. This alone added no driven distance. Checked the slope overlay, turn card and visor in two presets. Drove the suggested trail using throttle, brake and steering. Parked at Far Spur, built an M01, B01 and S01 with six frames and aligned the array. Ten loads produced. Eight went on Kestrel and two stayed at the mine. Repeated the extraction and loading on Low and High, 34 checks per run.
* Returned along the marked trail and approached the workshop from the south. The odometer passed 15.6 km. Parked within the 12 m transfer radius. The 144-slot depot had only two free places. Expanded the racks with three frames, deposited all eight loads and checked the new shortage at the workshop. Low and High passed 12 checks each from the parked save. Local captures live under `captures/expedition/{cockpit,atlas,far_spur,unload}`.
* The full eastbound input replay went through the press, east apron, map and first descent. The initial test overshot a steep bend. Replayed from the apron with grade and bend speed advice. It finished the 2.28 km approach within 0.63 m of Glass Flats with 28.31 kWh remaining. A separate run resumed in motion from the autosave above the turn and finished within 0.63 m. These are fixed-step input tests, separate from a blind playthrough. Scripts in order are `spur`, `ilmenite`, `return_spur`, `glass` in `tests/visual`.
* Reran `sim/yard sim/work_orders sim/overpass visual/first_order visual/panels visual/harbor visual/tern visual/works`. All passed, including the five-order production simulation, the campaign through First Light and the truck handling tests.


### Cutter screen, ice inlet and low voltage

* `tools/check.sh condition/monitor condition/workshop` passed 129 condition checks and 85 yard checks. Tested a commission in flight, revision-compatible saves, manual isolation and real grid exhaustion. The paused furnace turned six ore into exactly three iron. The serviced ice process returned 16 water.
* `tests/visual/inspection.gd` branches from the paid Far Spur delivery. Walk back to the press, take the output and wait for the resumed cutter. M01 14 called for service after 90 s of mining and interrupted a longer shift with 90 s left before the protective trip. Inez called on the working relay. Opened the warning with the controller. On Low the remote test held the cutter at 28%, then released it and made seven loads in the next minute. On High we walked around the clast, reversed the cutter at the panel and observed six further loads on that branch. No inventory injection or forced incident.
* Exercised the 21 radio streams, subtitle handoff, pause, resume and flight precedence. Repeated the mixer test three times after separating test teardown from simulated time. Reran the map, controls, First Light and save continuity tests. The clips use generated synthetic voices.


### Engineering commissions

* Tested an isolated postflight fixture in the main scene. Ran 3,068 monitor checks, 72 checks against the working yard and 32 through the field desk. Seven local captures in `captures/expedition/postflight` include controller activation, pause, resume, two receivers 2,491 m apart, the 25.15 → 27.47 kW redistribution, F5 and F9. This fixture supplies the completed departure. A full campaign must still confirm the transition.
* Replayed a 918 m two-way run with hardware and returned minerals. Upgraded A04 loading took 6 s. Verified equal tray progress at 4.50 and 3.90 kW and a second pair of optics at 25.33 and 28 kW with matching predictions. Rechecked 5,544 downlink, 53 provisions, 5,331 route, 669 habitat, 490 truck and 30 interrupted session assertions against the integration.
* `python3 -B tests/commissions/check.py --panel` covers the isolated instrument with mouse and navigation inputs down to 800 × 600.


### East and west pits

* At Far Spur the installed M01 called for service during collection. Reversed the screen and filled the hold. Tested stock previews with ten 126 kg loads, took eight and deliberately attempted a ninth. The terminal displayed a 34 kg shortage and retained both spare pallets. Passed 40 checks in the session at High.
* Used a 1,280 × 720 Low replay of **Glass Flats** to identify stacked bearings from distant seams on the edge of the screen. Replaced these with the nearest working face and checked the new placement preview. Plot and grade overlays also ran at Low. At High and Low the field engineer built a miner in terrain shadow with a reserve bank, connected Kestrel's inverter and loaded 13 pallets of sand. The earlier 10-pallet limit was the size of the miner hopper. Filling the final three required a second transfer.
* Local captures in `captures/expedition/pits` cover the live weight display, visor, map, placement preview, rover and terminal. The reported energy remaining and the rover cargo are from a paying campaign.


### A loaded return from Glass Flats

* The original straight segment past (44, −54) crosses a narrow off-centre crater. Recorded 1.10 m relief between neighbouring samples 2 m apart. At the rollout the keel touched the west rim and all six wheels left the ground. Reproduced without buildings or rock collision. Reducing speed alone proved unreliable.
* Tested 21,025 advisory map checks including both resolutions over the broken ground and the final approach to depot 22. Re-ran 69 driving checks, both 927 m Cold Cut trials, and the actual 1,092 kg delivery from Glass Flats twice. Tightened the guide's track checks and the brake assist's clearance checks. A too-conservative intermediate brake setting slowed the unloaded return. Both timed trials pass with the final setting. Jolt warning T01 recurred under accelerated simulation.
* With the final brakes the campaign load reached (0.26, −40.86) and unloaded into the workshop. Odometer 20.331 km, battery 25.98 kWh. The telemetered replay uses ordinary steering and brake inputs. Optional `--drive-log` writes per-wheel forces to the log and takes an approach save. It is isolated from default gameplay and live profiles.


### Polar archive fittings

* Verified shipped archive GLBs with `OPENBLAS_NUM_THREADS=1 python3 -B art/relics/verify.py` and Helios with `python3 -B tests/field_generator/export.py`. Ran 583 in-engine checks of the three archive rigs and their terrain contacts plus 1,621 Helios checks for the lead, preview, collision and status lamps.
* Inspected isolated Godot views in `captures/field_tests/legacy` and `captures/field_tests/helios`. Operator actions and campaign unlocks are a separate test. Both native export filters now include JSON sidecars throughout the immediate asset family folders. Confirm export with a packaged install.


### Crew seals on G01

* Verified 3,082 commission, 72 live system, 32 restored postflight and 125 gallery checks. The receipt reader now rejects non-boolean flags. The board tolerates a tracking head being removed between updates.
* Walked the G01 entry in a gallery fixture at Low and High. [Inspection views](../captures/flight_tests/dedication) cover the empty plate, three completed seals and the face from ground level. Text remains small at a distance on Low. Echo the inscription on approach when the flight controller goes in. This fixture supplies the gallery and awards directly.


### Tracking delivery

* Continued from the silica return. The original five-tool row at D01 #22 completed Long Shadow after 79 operations and 923 conveyor transfers, including the empty returns. Inspected on Low. Used **Load current order** to take 365 kg across 16 items. The pack and deck stayed separate.
* Backed around the occupied row, parked 9.96 m from W03, walked through Hearth and C02, then delivered the order in the laboratory. The log showed all three requirements met. The delivery cleared the deck and admitted Noor to the crew list. The odometer read 20.51 km. The fourth receipt survived a reload.
* Corrected the test driver. A successful delivery closed the terminal and the old test pressed Escape once more, pausing before F5. The revised run checks that control returned to the player and reads the fifth phase back from disk. [Tracking views](../captures/expedition/tracking) use the same earned campaign. Fixed-step replays use script-generated input and do not measure pacing in human hands.
* Replayed the loaded approach at High with the corrected chase glance and fixed destination clearing. It passed 18 checks. The range marker still pointed at the shared airlock on approach. A second pass on Low verified 21 checks including the change from W03 to the ramp as soon as Kestrel stopped inside the transfer radius, then back to the lab when inside.
* The route history, terrain survey, map, rear view and interrupted-save regressions passed 12, 10, 80, 18 and 30 checks respectively. The High software-renderer log still contains the known image format diagnostic. Validate this on hardware.


## Survey work and the third watch

* Drove and walked the existing Cold Cut, Switchback Pass and Far Spur campaign saves. Recovered all three recorders on separate branches using normal inputs and saved the results. At Snipe the first scan from 100 m pinned the recorder. The second scan at the hatch released the tray. Reopening the log gave no additional generator. After the map correction, 20 Snipe checks passed on Low. Kite and Plover passed 19 and 18 headless checks.
* From the saved Snipe recovery, placed R04, a survey mast and a depot on the shaded side of the cut. Across short leads the net supply was 349 W against a 320 W load. Passed all 24 checks headless, on Low and on High. [Field evidence](../captures/expedition/archive).
* Reviewed the fourth delivery's remaining stock on Low. Changing to dry reduction moved the Mars order estimate from 365 to 379 operations. Reset restored the first plan. Changing the method and returning to the order preserved the selection and left the stock untouched. Passed 16 checks. Recipe, cost, substitution, work order, isolated power, radio and receipt suites passed 1,453, 6,122, 152, 2,351, 73, 125 and 61 checks respectively.
* Followed Noor through the pressure cycle to W03 on the continuous campaign. With all three aboard, ran a full 180-second watch. The flight order still required the hardware. Passed 167 headless checks.


## Iris · solar dynamic generation

* In a sandbox fixture at Departure Terrace, walked to the cabinet after placing C16. The projection tracked the Sun. The surveyed panel and physical gauge agreed to 2 mm. Used a controller to change priority and connected R01. Set the sky to a measured dark interval without adding heat. The relay drew 140 W from the core until the first light reached the dish. The shift clock stopped after 24 seconds of steady light. All 26 checks passed headless, on Low and on High. [Placement and recovery](../captures/expedition/iris).
* The live grid suite covered partial exposure, standby losses, shutdown, restore, rejected invalid temperatures and forecast versus measured storage. Passed 415 checks. The separate accounting test passed 24,614 checks with variable sunlight, demand, power priorities and step lengths. The collector rig passed 6,928 checks. The wider power tests passed 12,981 island, 9,367 auxiliary and 488 outage checks.
* The expanded process library has 120 rules for 107 products. Passed all 1,515 recipe checks, 6,382 material estimates, 152 method comparisons, 2,351 active order checks and 437 checks of advanced generation through the main scene.


## From the nursery to the flight works

* Reviewed Noor’s arrival on Low. Paid the workshop for a cryoloop and valves through 27 operations and 319 transfers. Walked from the rear of W03 through both collars. Took the 76 kg P09 kit at Harbor, deployed it next to electrolysis and completed the sixth conveyor. Passed the same 23 checks headless and on Low. The new order screen listed all six connected tools and the 54 remaining flight goods.
* Started **Resupply the watch** at the same depot. The order used five operations and 61 transfers. Took a full set of 122 kg, entered Hearth, stored the supplies at Life support and lit the second tray. Passed 36 checks headless and on Low. [Work and pantry evidence](../captures/expedition/provisions).
* Rejected incomplete transfers, overfill, distant pickups and repeated submissions. Tested a load split between operator and vehicle. Life support, yard accounting, the pressure lock and active jobs passed 64, 651, 753,307 and 2,351 checks respectively.


## The second trip to Far Spur

* Left Hearth after resupplying the watch. Drove to the working pit from the south, with a new curve around the installed equipment. The final stop was 0.66 m from the chart marker. The odometer read 23.502 km.
* Found Plover using the scanner. Walked to the archive, read the field log and recovered the radioisotope spare and the alternative cladding process. The same visit passed 18 checks apiece on [Low and High](../captures/expedition/excursion).
* Returned to the pit on foot, took eight ilmenite loads, boarded Kestrel and drove back to Landing Bench. Parked at the depot with 1,008 kg on board, 22.52 kWh in reserve and 26.575 km on the odometer. The first attempt to deposit the ore exposed a full workshop. Its 216 slots were occupied, 160 by incoming ore and ice. Both the cargo and stored stock remained intact.


## Kestrel load readings

* Matched three gauges to the shared rover inventory. Tested 3,845 scale checks, 147 headless transfer checks and the [loading sequence on Low and High](../captures/expedition/payload). The 13 silica pallets read 1,092 kg and light eleven segments. The last one lights at 1,100 kg. Taking the freight and restoring a save updates all three.
* The rear readout is best viewed before boarding. The number is small in chase view on Low. On High temporal filtering can briefly leave a faint trace when changing the display.


## Pad, keyboard and steep cabin views

* Used both sticks and shoulder buttons, remapped controls, keyboard and pointer for placements. Exercised fine rotation, extension on foot, height in relay mode, repeated builds, pause, cancellation, trigger thresholds, the wheel, atlas and tool handoff. All 60 construction checks passed. [Control and cabin captures](../captures/expedition/controls).
* Swept 27,075 cabin poses against the opaque triangles of Kestrel's imported command deck and roof. Measured the unobstructed view toward a point 16 m ahead across stabilisation strengths through 90%. The largest observed angle was 17.40°. Settled all six wheels on a 44.5% polar grade and looked up, down and across it at 71° and 48° vertical fields of view. All 102 checks passed.
* Reviewed the new overhead pressure legend from the downhill seat on Low and High after regenerating the full cockpit in Blender.


## Making room for ilmenite

* Repeated the arrival with the original 216 occupied slots. Switched off the last conveyor in Links. Tried unloading, confirmed that the weight remained 1,008 kg, then deposited at the original depot within the truck's reach. Carried 36 loads of quarry feed and 20 of ice to that depot in five lots. Retrieved all eight loads of ilmenite and deposited at the workshop. Ended with 48 spaces free. [Low replay](../captures/expedition/backstock) and headless pass both returned 65 successful checks.


## Depot intake

* Ran 15 suites including 6,437 road, 84 policy and 18 console checks. Reproduced a full depot, a Tern waiting with a load, a mixed line with incoming reservations, a live requisition and a dedicated ice export. All 23,723 assertions passed. Console actions used injected controller input. See [low preset captures](../captures/expedition/intake).


## Two freight runs and gallery access

* Continued the campaign after the second Far Spur delivery. The six machines projected 330 operations and 219 slots against 216 available. Collected frames, moved 20 additional ice loads to a second, upgraded depot and cleared a purifier frost fault over the relay. 331 operations and 3,798 transfers delivered the first consignment. Loaded 1,018 kg via individual kit actions, then repeated from the preceding save with the combined load. The new action picked up all 18 units in one transaction. See [workshop, cargo and map captures](../captures/expedition/consignment).
* Returned three watch supply sets, on foot, before the cold run. A harvest restored supplies. The same workshop completed 83 operations and 1,012 transfers, producing the 864 kg shipment without consuming anything aboard the truck. Kept three crew supplied and the watch steady for 180 seconds.
* A separate sandbox fitting provided batteries and relocated the player to each construction site. Built through the catalogue, approached both facilities on foot and used the panel, airlock, telescope and return route. All four surveyed benches passed 40 checks each, plus a rendered Low and High run on the ridge. [Apron and gallery](../captures/expedition/observatory).
* The map now matches the inspection ramp even with rotated foundations and short desk labels. Measured a 10.82 m marker error before correction and 0 m after. The suggested road ended 9.44 m from the receiving point. 43 survey checks include construction accounting, both truck manifests and duplicate delivery prevention. 14 map checks cover shifted bearings and labels.


## Port 01

* Reviewed the [close views of capture and release](../captures/expedition/coupler). The 6,730 in-engine rig checks, independent GLB audit and image tests on both Low and High passed in the shared tree. The image test reads lock lamps and levels at the display, including a repeated state after the plugs retract. Related checks covered 12,463 plume conditions and 880 orbit conditions. This is an isolated docking test.


## From Harbor to Departure Terrace

* The loaded first trip used two T12 pylons and the public Lay trunk action. Total grid trunk length reached 3,730 m. The 289 kg construction kit came from Kestrel outside the slab. The apron ran at 3.6 kW and took the six remaining spacecraft parts, leaving 127 kg on Kestrel. Repeated that installation and walk on Low and High, 32 checks each. [Range sequence](../captures/expedition/terrace).
* Reloaded the receipt. Took the kit into the EVA pack, selected East Shelf and walked over to build G01. Connected 177.89 m of lead and verified 2.4 kW and full pressure on the original crew circuit. Replayed on Low. The extra check in the headless run verifies that the temporary site marker clears on installation.
* On the empty trip back, the test driver took a corner too fast at 779 m east, 423 m south. Following the chart speeds reduced the maximum deviation from 4.54 m to 0.96 m and completed the 1.74 km approach. Odometer 30.159 km. Loaded 48 liquid pallets from the same workshop.


## Display recovery and menu controls

* `tools/check.sh options settings/access settings/display visual/panels` passed. The settings suites exercised 285 preference and binding checks, 133 navigation checks and 28 headless display checks. The windowed run added real X11 resize and confirmation coverage for 44 display checks. The input harness synthesises controller events.
* Replayed remapping, slider focus, reset, discard, pause and a disputed overwrite on [960×540 Low and a 4:3 display](../captures/expedition/preferences). The latter ran 201 checks including pointer targets. Relaunch and safe-video startup preserved the settings file hash. Physical displays, controller and native Windows still need a pass.


## Last cargo and feed lines

* `python3 tests/flight_loading/contact.py` verified 728 contacts and a 7 mm gap, the shaft, footings and access. `tools/check.sh flight_loading/rig coupler/rig plume/rig flight_loading/sound crew/channel` passed 35,418 loading, 6,730 coupler, 12,463 exhaust, 161 equipment audio and 125 radio checks. Independent rigs cover cancellation, time seeks, rotated pad, teardown, caption timing and pause.
* Inspected the 16 s handling sequence at Low and High. Saw all three transfers of support, the closed shutter and the gap between the lines and both propellant connectors. Auditioned the full score and each finished equipment signal. These isolated preflight checks precede the campaign launch replay.


## Beyond the Moon in the continuing campaign

[Last delivery and the window](../captures/expedition/checkout) · [Flight and return](../captures/expedition/departure)

* Following `second_manifest`, the driver followed the Freight chart back to the original workshop, collected 864 kg of liquids and returned to the stand (`bring_cold`). The odometer read 31.887 km. Handed over 24 loads of each liquid. Kestrel crossed the exclusion boundary and parked near G01. Walked around its hull and entered through the working pressure lock.
* `window_seat` ran 17 checks at each of Low and High including the delivery indicators, 30 s at 19.6 kW and all six controls. This site's grid ran without PV at checkout. Total demand was 34.64 kW. The 40 kW lander supplied 31.22 kW net over the long transmission network. Storage supplied the difference. `tools/check.sh range/checkout range/survey range/map sim/long_shadow sim/receipts` covers power interruptions, expiry, exclusion, siting, cargo and physical deliveries.
* Continued the same paid save through `tests/visual/halcyon.gd`. Confirmed with controller A. Saw the 16 s lift, count, ascent, alignment target, jaw travel, both gauges, the departing ship above Hearth, return to the seated player and the Field desk's three commissions. Kestrel, crew, base and gallery survived. 94 assertions passed at 1280×720 Low, 1920×1080 High and headless. The postflight quick slot reopened with five receipts, a clear stand and no invisible hull collision. Separate input branches passed 16 checks on pause, resume and stand-down, and 33 checks on a skip during approach.
* `tests/visual/flight_recovery.gd` forced an actual breaker open at T−1 in a **separate copy** of the flight-ready save. All 18 checks passed on headless, including retention of the loaded ship, both gauges, the collision layer, cleared conditioning and resupply. With `--orbital`, F5, F9 twice and relaunch during docking passed 17 checks. The restored player was in G01 with four previous receipts and a fully paid, ready ship.
* These are input-driven fixed-step replays over successive campaign saves. The test driver knows the controls and checks the resulting game state. This evidence is separate from an unfamiliar player's experience and a real-time completion estimate.


## Diagnosing an industrial shortfall

* At the operating workshop, C02 lights off made 14 of 23 required components in 610 simulated seconds. With the rover helping, the row reached 18. Instead, [turning the four panels](../captures/expedition/alignment) delivered all 23 in 331.5 s without drawing from Kestrel. The controller run logged 30 checks. The live estimate was 4.602 kW. Observed net improvement was 4.603 kW as the Sun continued to move. The other panels stay fixed for the calculation. Terrain, obstruction, circuit losses and installation space limit the recommendation.
* The new portable `power_review/alignment` and `power_review/panel` ran 61 and 16 checks respectively. Tested isolated and disabled B01 states with the first order, battery reconnection, useful turns via the controller, blocked sites and moving shadows. Repeated the 14 related suites including a fresh settlement, shore power, industrial loads and generator recovery.
* Separate controlled stress cases on copied campaign saves left conditioning on for a 2,160 s cycle. Despite 4.5 kWh remaining, discharge limits and F40 heat caused intermittent outages. Equipping the extra radiator circuit alone removed the interruptions in this layout, leaving at least 7.64 kWh. A 315 s reactor interruption during the propellant order paused the line for 274.5 s. After restart, all 84 operations and 1,010 transfers in that test completed without missing oxygen or hydrogen.


## Viewing controls and operational recovery

* [Launch and recovery views](../captures/expedition/launch_controls) use the earned campaign save. At 1920×1080 High, a controlled outage at T−1 stopped the countdown and restored the two work lights and all physical cargo. All 19 checks passed. At 960×540 Low, the notices stayed visible over the orbital alignment target during quick save, double-confirmation and restore. Passed all 17 checks.
* On X11, 2560×1080 OpenGL compatibility mode passed 266 settings and controller checks including the disk round trip and paused game. An earlier attempt launched with a forced quality argument, so the second load reapplied the override over the saved options. Reran without overrides. The fallback no longer requests TAA or screen-space AA. The virtual X11 display still reports the VSync limitation. Retested 302 preference checks, 28 display recovery checks, 133 headless menu interactions, cabin stabilisation, flight, interrupted state and pause/restore.


## Independent input equipment

Verified the [observer](OBSERVER.md) from a fresh 960×540 title through settings, return to title and expedition selection, with two intermediate frames and clean close. Checked three isolated lock handovers. Repeated First Light at 960×540 during a handoff request and passed 63 checks. The new player uses a separate fresh 1280×720 profile.


## Signed freight on slopes

The [route tests](../tests/guides/README.md) cover guide spacing, vehicle clearance, live editing, recovering a retired service and two working directions. The route, service and guide checks passed 3,823 assertions. Also reran dispatch, survey, history, Tern and Harbor. The Blender export audit counted 5,576, 540 and 66 triangles at the three distances.

Resumed both the staffed workshop and the parked expedition at home. The 921.7 m Cold Cut service placed fifteen pairs on each restore. Used the running game's survey camera to inspect a [shoulder](../captures/expedition/waymarks/low-002_shoulder.jpg), [paired lane](../captures/expedition/waymarks/low-001_outbound.jpg) and [backward approach](../captures/expedition/waymarks/high-005_reverse.jpg). The H8 retains its actual orientation on the return. Lamps cover the ground behind the load.

At the two stops the service rig measured wheel and jack errors below 0.004 mm and a maximum 0.062 mm between the gripper and load. Those are attachment tolerances at a stop, not guarantees for a road under acceleration.


## Recent tracks and ejecta

Ran the [pressure, flight and route fixtures](../tests/soil/README.md). The rig passed 6,209 checks, including 1,040 impacts across the eight named sites. The 32 m Cold Cut route stamped 496 segments in each direction. Low measured 122.53 and 145.51 mm mean rib spacing against the 122.72 and 145.35 mm reference values. Moving the inner pressure field shifted its per-sample red values by less than 0.00002 on average in both Low and Ultra tests. A stationary view requested no extra pass. The development pressure captures use one terrain fixture with the pressure setting varied independently.

A [fresh material-limited sandbox](../tests/visual/footprints.gd) used the ramp, walked, boarded, switched to chase view, drove into a rocky turn, braked and walked back. Inspect the [Low suit](../captures/expedition/soil/low-001_boots.jpg), [Low chase](../captures/expedition/soil/low-007_treads.jpg), [High chase](../captures/expedition/soil/high-007_treads.jpg) and [High turn](../captures/expedition/soil/high-009_imprint.jpg). The Low run produced 27 boot contacts, 264 wheel segments and 408 grains. High produced 27, 405 and 2,725 respectively.

The extended Low replay passed 21 input and state checks. After moving away the quick load restored the exact 291-contact record without restoring airborne dust. Compare the [saved view](../captures/expedition/soil/low-010_route.jpg) with [the return](../captures/expedition/soil/low-011_restored.jpg). Tested older records, malformed lengths, finite values, tier changes, Off, overrun and save generations. The continuing campaign survey tracked the loaded H8 on a [shaded return](../captures/expedition/soil/low-002_side.jpg) with the original clock. The survey camera moves independently of the player.


On a separate Low replay we waited with the running service until the road had six uninterrupted seconds of direct sunlight. Across the following 7.3 seconds the truck left 714 pressure segments. The [sunlit stretch](../captures/expedition/soil/sunlit-low-002_side.jpg) makes the individual ribs easier to inspect.


## First Light without prior route knowledge

An independent player started from a fresh campaign with keyboard and mouse through the Low display harness. No state reader, grant, warp or solution was provided. The player used the [overhead relay at 68 m](../captures/expedition/thresholds/player-00058-00.jpg) and built a 53.6 m sled span from a seam-edge miner. They pressed thirteen frames and delivered twelve at Hearth. [Beneath the Ice opened](../captures/expedition/thresholds/player-00071-00.jpg). This was the source game. It is separate from the repeating campaign driver and from packaged validation.

Updated the prompts in response to that run. The [relay hint](../captures/expedition/thresholds/low-026_mast_hint.jpg) names the tool wheel, and the [depot hint](../captures/expedition/thresholds/low-027_build_hint.jpg) explains changing view while placing equipment. The [clock](../captures/expedition/thresholds/low-052_clock.jpg) offers both thresholds. The [visor](../captures/expedition/thresholds/low-056_homebound.jpg) and [Hearth](../captures/expedition/thresholds/low-057_first_delivery.jpg) agree on both. The field desk can be closed with its own shortcut on both devices.

Reran a fresh campaign through the normal inputs with both clock stops and full receipt on Low. Passed 167 checks. Repeated mixed input, survey instruments, panel navigation, settings, construction and receipt tests. Separately sent relative motion and a bare M in one 960×540 display session, checking the hatch, regional map and identical hatch view after Escape.

### Comparing daylight to power generation

* `tests/shadows/horizon.gd` points a matte meter at the Sun 2 m above Hearth and reads the middle 625 pixels of an 800×450 Forward+ image. The viewing angle to the patch stays constant and temporal AA is off. A one-metre march found blocking terrain at 970 m and 380 m at phases 0.73 and 0.84. Both agree with the power forecast. Phases 0 and 0.22 are clear.
* Low initially read 0.853 at all four times. After enabling distant casters, Ultra still read 0.757 behind the rim. Testing 128, 1800 and 4096 m of shadow depth produced 0.757, 0.242 and 0.236 in that view. With the last setting on Ultra the four presets read approximately 0.236 blocked and 0.853 in direct light. These are display-space samples, not irradiance measurements. Low, Medium, High and Ultra passed 60, 76, 84 and 100 checks respectively.
* `tests/shadows/camp.gd` resumes a copy of the actual order-five depot save. Waited using the desk controls, jumped the feed rail and returned to the habitat on Low. The [ridge](../captures/expedition/ridge/low-002_ridge.jpg) blocked all array output at 18.637 kW demand with 9.05 kWh stored. Compared the [approach](../captures/expedition/ridge/low-003_approach.jpg) and [helmet beam](../captures/expedition/ridge/low-004_lamp.jpg). Passed 15 checks.


### Finding the driver's seat

The independent player approached the starboard panel, stood about two metres from the cab and opened the desk looking for a boarding option. The visor now directs a player looking at that panel to the opposite side without advertising a nonfunctional button. Ran `visual/boarding` from a campaign at the first order handover. The player left Hearth, approached the panel, tried E, looked away, walked around the nose and boarded at the steps. Passed 14 checks on each of the headless and Low runs. The full suite starts a new campaign and earns the unlock.


### Work lights and distant installations

* Rolled a depot campaign forward to 0.84 on the shift clock. The Low camera saw 22 installations on the far side of the shadow transition, 23 in the wider view, then eight back inside the detailed cascade on the approach. Checked over a thousand geometry layers and verified the shadowed surface was lit by local lights. The rear monitor's camera mask excludes the hands and cockpit instruments. A separate layer for occluded equipment avoids that mask.
* Checked the physical sockets, yokes, collars, shutter states and budgets in 1,235 assertions. The largest gasket gap was 5.51 mm. Compared a paused field session at 0.84 from [over the colony](../captures/expedition/lightworks/high-001_roof.jpg), [across the bench](../captures/expedition/lightworks/high-006_distance.jpg) and [inside Hearth](../captures/expedition/lightworks/low-005_inside.jpg). Passed 120 campaign lighting checks on each of Low and High. The camera and light angle were controlled for these views. The habitat circuit was switched through the yard. Inspect the same ramp under [normal power](../captures/expedition/lightworks/low-002_lock.jpg), [outage](../captures/expedition/lightworks/low-010_outage.jpg) and [restored power](../captures/expedition/lightworks/low-011_restored.jpg).
* Passed mirror (18), Tern (489), display recovery (28) and moving-deck (337) regression checks. Replayed the full countdown, transfer and return to the saved settlement with the new occlusion code (94). The known verbose TAA format diagnostic also appeared in the High test.


### Snipe at Cold Cut

The independent player opened the map on the remembered Sunlight layer and looked for the new H03 contact. Later, the Frozen feed label drew over the Snipe log. The campaign replay now drives the list between [Topography](../captures/expedition/map_snipe/low-002_signal.jpg), Slopes and [Sunlight](../captures/expedition/map_snipe/low-003_sunlight.jpg), closes and reopens the atlas, returns to the site and [reads the log during an active scan](../captures/expedition/map_snipe/low-007_field_log.jpg). The Low 960×540 replay passed 25 checks. Repeated headlessly with an explicit intersection and clearance case for the independent player's label position (26). Survey instruments, the wrist reader and input handover also passed (82, 10, 15).


### Across the end of the shadow map

Compared the Low views of the same restored district under [direct sunlight](../captures/expedition/eclipsed/day-001_roof.jpg) and [in the rim shadow](../captures/expedition/eclipsed/shade-001_roof.jpg). The pale outcrops that had stood out like beacons under a dark sky now share the ground's indirect light. The door lamps still illuminate the [edge of the pressure lock](../captures/expedition/eclipsed/shade-002_lock.jpg). The two fixed lighting passes used phases 0 and 0.84 and passed 120 checks each. Also tested 104 m sun and shade readings (68 metering assertions) and a separate rolled clock with three camera ranges (1,018 layer and replay assertions).


### Recovery with a load

An independent full-payload rollover on the way back from Cold Cut revealed a misleading hint in the chase camera. Repeated a controlled overturn on flat ground and at the ice seam. The fixture rotates the rigid body above the ground. Gravity, impact, inputs and the placement search are live. Compare the [keyboard prompt](../captures/expedition/jacks/low-008_inverted.jpg) and [recovered truck](../captures/expedition/jacks/low-009_upright.jpg) with the [pad prompt in the cab](../captures/expedition/jacks/low-010_inverted_pad.jpg) and [normal controls after recovery](../captures/expedition/jacks/low-011_upright_pad.jpg). Cargo contents and mass match exactly and the pilot stays in the seat. The unloaded headless run passed 30 checks, the loaded headless run passed 27 and Low passed 33.


## Can the grid carry the next machine?

* A copy of the independent player's colony at 00:27:42 projected 5.00 kWh from six arrays in one cycle with 11:51 in panel darkness. At [8.73 kW steady](../captures/expedition/supply/low-002_current.jpg), the banks went from 1.27 kWh to 0.95 kWh with no cut. A [second continuous press](../captures/expedition/supply/low-006_extra.jpg) lost power at +04:00. Rated production drew 22.24 kW and exceeded the output limit immediately, shedding furnace 33. Compare the [storage trace](../captures/expedition/supply/low-004_storage.jpg).
* A fifth-order Low 1280 × 720 replay exhausted the visible rows, scrolled to the [apron](../captures/expedition/supply/low-007_launch.jpg) and predicted a first cut at +33:27 at 34.64 kW, well beyond the 30 s required for the checkout. [Rated production](../captures/expedition/supply/low-003_production.jpg) shed the cryoplant immediately. These are estimates with fixed equipment demand. Real work alternates between loads and the pumps switch off after the test.
* Replayed controller navigation, cancellation, chart switching, keyboard handover, refresh and leaving the tab on the two saved games and on a new installation. The system tests checked a steady run, charge limits, fuel reserve, anti-cycling, generator cooling, bank order and an attached Kestrel against the live dispatcher. Passed 226 study assertions, 79 fresh opening and desk assertions, 12,981 grid, 9,367 auxiliary, 488 outage, 3,571 inverter, 5,544 orbital and 415 concentrator checks. Run `tools/check.sh power_review/balance power_review/shift` to repeat the dedicated checks.


## First release export and Linux process restart

A working-tree test build from d3b3c49 with the power study in progress used the native Godot 4.8 release templates. Linux ELF and Windows PE32+ launchers reported x86-64. Each pack contained all 748 expected paths, including 93 models, nine height fields and 75 JSON files. Both PCKs measured 648,246,060 bytes and compared byte for byte. Both ZIPs and all member checksums passed. The Windows executable still needs to run on Windows. This test predates the final clean build.

[Run the probe](PACKAGING.md#verify-a-native-linux-package) for a clean 960 × 540 Low session through X11 on a private display. A first [release process](../captures/expedition/native/linux-title.jpg) accepted Campaign, F5, [E at the hatch](../captures/expedition/native/linux-inside.jpg) and W out to the [first surface marker](../captures/expedition/native/linux-surface.jpg). After a new F5, Escape, Up, Enter, Right and Enter exited normally. A second invocation of the same executable offered [Continue](../captures/expedition/native/linux-continue.jpg). Enter restored [the player in the field](../captures/expedition/native/linux-restored.jpg) with 14 m to the crane and the same objective. The two quick saves had Z positions of −16.90 m and −17.05 m and campaign times of 10.33 and 17.00 seconds. Both quick saves and the first automatic save decoded cleanly. Neither process reported a game error. XTest, software Vulkan, fixed stepping and dummy audio verify the input and persistence path only.


## From the workshop to Hearth

The independent player recovered from a rollover and delivered 10 ice pallets. The four-tool line produced the second order with 35 operations and 281 transfers. The player had to collect the 14 requested items manually at D01. The operator could reach both buildings but the depot stood 12.11 m from Hearth. Inez arrived at roughly 55 minutes of simulation and the third order began.

Reproduced the exact coordinates at Landing Bench using a fresh campaign, the crane, real movement and the field kit. Compared [direct collection at 10.0 m](../captures/expedition/collection/low-020_direct.jpg) and [a depot beyond the rim](../captures/expedition/collection/low-021_carry.jpg). The finished order and four unrelated wires were staged for this focused replay. Power was left off. A [rejected transfer](../captures/expedition/collection/low-022_limit.jpg) showed the actual distance. [First pickup](../captures/expedition/collection/low-023_collect.jpg) placed 133 kg in the [field pack](../captures/expedition/collection/low-024_first_load.jpg). The next four loads weighed 119, 108, 108 and 128 kg. The [14 receipts](../captures/expedition/collection/low-026_complete.jpg) matched the 596 kg order exactly. No wires were taken. The Low 960 × 540 run used both keyboard and pad inputs and passed 56 assertions.

Run `tools/check.sh sim/docking sim/receipts visual/delivery_radius`. Range, payload and receipt regressions include the exact 12 m boundary, a height difference, a rotated L01 apron, a remote caller, a distant rover, previously carried frames and sandbox suppression. Also passed the First Light, transfer, input, display and intake console replays.


## Kestrel at grazing incidence

The independent modelling pass kept the mechanical pivots, lifted the fleet plate clear of the guard and mapped each pane for a ceramic edge mask and an interior antireflective treatment. Reimported the Blender export in the main checkout. Compared the [High glare view](../captures/expedition/glazing/high-002_glint.jpg) at 1920 × 1080 with [−12°](../captures/expedition/glazing/high-013_minus12.jpg) and [+12°](../captures/expedition/glazing/high-014_plus12.jpg), then checked the [open hatch](../captures/expedition/glazing/high-011_open.jpg) and [driver's view](../captures/expedition/glazing/high-006_driver.jpg). The material study uses the actual Godot model and chosen camera and Sun angles. The guard still hides part of the plate from an extremely low 0.39 m viewpoint. The known verbose TAA diagnostic appeared during High.

Started a fresh Low campaign and approached the [service side](../captures/expedition/glazing/low-059_service.jpg), rounded the nose, found the [steps](../captures/expedition/glazing/low-060_steps.jpg) and [boarded](../captures/expedition/glazing/low-061_aboard.jpg). Passed 180 checks at 1280 × 720. The separate loaded Cold Cut save tested [the rear camera](../captures/expedition/glazing/low-002_mirror_pad.jpg), reversing, chase and a rollover with 33 checks at 960 × 540. Also passed the 188 surface checks, 1,069 instrument checks, 69 driving checks, the polar test, mirror replay and the opening order.


## Repeatable native profiling

The [hardware comparison route](BENCHMARK.md) uses a copy of the fifth-order campaign with sector and vehicle positions staged by scenario. The headless simulation ran all five cases at fixed steps. The operator remained in C02, the workshop made three runs and six transfers, and construction increased the installation count from 45 to 57. On a 1,050 kg crossing the rover switched views and travelled 361 m, reaching 9.38 m/s with a maximum 0.64 m path error. Flight advanced 34 seconds including warmup.

* `tools/check.sh profiling/record` passed 36 fixture, validation and frame distribution checks. `python3 -B tests/profiling/host_test.py` passed all three tests including live Linux process counters and synthetic NVIDIA samples. The comparison runner collected 20 rows over four presets in a short headless run. The flight options and quick save matched their original SHA-256 hashes.
* X11 Low, 960 × 540, five short graphical scenarios. Reviewed the [solar extension](../captures/expedition/benchmark/low-construction.jpg) and [loaded cockpit](../captures/expedition/benchmark/low-crossing.jpg) again after moving the run indicator clear of radio captions and closing the projection after the last placement. Replayed the main menu with simulated controller, window trial, unlimited sandbox, pause, manual save, quick save and restore on Low. Rechecked preferences, input access, interrupted saves, the moving deck and First Light.
* Rebuilt the Linux export with 754 audited resources. From its packaged directory ran `python3 run_benchmark.py --quality low --scene construction --resolution 960x540 --smoke --captures --silent` on an isolated X11 display. Cold first load on this host took over a minute. The native build returned 46 installations and 43 leads, wrote eight frame samples, a PNG, a profile summary and a process series. The report recorded release mode, VSync off and `validation_only`. No colony or options file was created. A subsequent timing adjustment aligns the frame reference with the host timestamp after system enumeration.
* CPU rendering on Mesa and the absence of NVIDIA telemetry here prevent a target performance conclusion. Windows process sampling, Windows play, physical controllers, frame pacing and hardware graphics remain open.


## Polar shadows and moving contact

* Matched a crewed campaign's [former Low view](../captures/expedition/eclipsed/day-001_roof.jpg) with the revised [approach](../captures/expedition/grounded/low-001_roof.jpg) and [hatch](../captures/expedition/grounded/low-002_lock.jpg). The small quality presets now apply different terrain offsets in the orthographic shadow pass. The first near split extends beyond the ramp. Equipment and wheel shadow bias remain unchanged.
* Replayed `tests/shadows/relief.gd` at 1280 × 720 across four presets. The optical test disables temporal history, debris and post processing while comparing each sunlit patch with and without its own directional shadow. Fraction of the first patch darkened by over 4 levels in an 8-bit luminance reading fell from 55.2% to 0% on Low and 59.2% to 0.005% on Medium. High stayed at 0%. On Ultra the darkening was nearly uniform. Halving the soft shadow kernel width reduced that measurement from 100% to 0% with the full caster depth and Sun diameter. On the second patch, Low fell from [62.5%](../captures/expedition/grounded/initial-004_trench.jpg) to [0.009%](../captures/expedition/grounded/fixed-004_trench.jpg). [Ultra meter view](../captures/expedition/grounded/ultra-002_bench.jpg).
* The separate `tests/shadows/horizon.gd` run on X11 at 960 × 540 passed 68, 84, 92 and 108 checks. Direct estimates on the calibration plate were 0.853 at the bench and 0.236 behind the 970 m and 380 m obstructions on Ultra. Verified direct light and occlusion past the last cascade. Check moving shadow edges under temporal antialiasing on target hardware.
* Used `tests/shadows/tyres.gd --approach` to follow the [nine-load Tern](../captures/expedition/grounded/low-003_pairs.jpg) on its signed route after 6 seconds in direct Sun. Across eight hubs and 180 steps the Low triangulation was up to 99 mm from the survey triangle. Keeping the full grade nearby reduced this error to zero on [Low](../captures/expedition/grounded/low-004_tread.jpg) and [Medium](../captures/expedition/grounded/medium-005_hubs.jpg). Mean absolute vertical separation of the nominal tyre contact from the nearest terrain triangle fell from 21.7 mm to 2.0 mm. On this stretch the sample extremes were −22.2 and +11.1 mm. This is a hub and travel estimate. It excludes individual tread faces and mixed contact on steep ledges.
* `art/footings/survey.py --check` recovered 122 bearings in 36 reusable shapes. The separate geometry check exposed a stale budget for S13 and L01 that predated their grading logic. The installed supports use 8,345 and 9,751 triangles respectively. Their 104 m perimeter banks add 8,467 and 7,562. Retained the support limit, measured the banks separately and added streaming checks. Both the main and isolated import tests passed 910,800 checks.
* The loaded Cold Cut replay passed 33 checks in Low, including LT, D-pad and both rear-view inputs. Field light, reverse distance and disconnection were legible at 1120 × 630. The 167-check opening order, Tern exchange, installation replay, track simulation, driving and two-way polar trip passed again. The accelerated polar drive again produced the T01 Jolt worker warning. No route assertion failed.


## New material on the crater walls

* Reproduce with `LF_TRIAL=tests/shadows/relief.gd LF_SIZE=1920x1080 tools/replay.sh /tmp/scarps --quality=high`. [In-engine survey](../captures/expedition/scarps) includes TAA at High and Ultra and the 1280 × 720 Low and Medium passes. The script positions a review camera at three measured slopes over 60° in the streamed region. It checks the RGBA data, width, mips and two bare-ground shadow comparisons and reports solar visibility. Cold Cut, Glass Flats and Far Spur had incidence cosines of 0.88, 0.94 and 0.73.
* The first version repeated a joint every 10 m. A second version broke up the pattern, with excessive streaks on Cold Cut. A lighter displacement plus blended axis projections held up in independent close review. Added runs of dust to soften the fine cracks on exposed ledges. Decorative gravel no longer clings to these faces. Stable clast IDs and the collision population are unchanged.
* All four presets passed both ground comparisons. At most 0.024% of pixels in either bare patch crossed the four-code threshold. The first graphical harness used the wrong Image method. Replaced it with `detect_alpha()` and reran. A second isolated bake produced identical bytes. Mean absolute border step divided by mean channel step ranged from 0.95 to 1.15.
* A campaign save resumed at Cold Cut. The Low mirror and recovery replay passed 33 checks. [The dedicated footing test](../tests/footings/check.py) passed 910,800 contact checks. Fixed stale script and shader lists in the standalone overpass test by following its actual dependencies. The 6,936 crossing checks and 593 checks on the drive passed. Lateral error peaked at 5 mm empty and 6 mm loaded. The clearance rig is an isolated engineering scene.


## In the driver's seat

* [Live input captures](../captures/expedition/harness) include both directions of steering, backing up with the actual hitch camera, the neutral dashboard, hidden suit and dismount. High is 1920 × 1080, Low is 1280 × 720. The tester used the left stick and A key for steering and the A button for braking. Both High and Low passed all 45 checks from the sandbox. The controller events are synthetic.
* `tools/check.sh hands/rig hands/driver visual/yoke visual/mirrors visual/reader settings/access input/horizon visual/mixed_input instruments/rig visual/boarding visual/footprints` covers 3,779 field checks, 1,262 seat checks, binding changes, camera stabilization, side selection, wheel position and the separate animations. Grip drift peaked at 0.285 mm on this sweep. The cabin prototype first had flat shoulder webbing. The second iteration includes the adjustable guides and raised neck seal. The new arm poses, rocker presses and the first-person field reader were also inspected independently.
* `LF_TRIAL=tests/visual/yoke.gd LF_SIZE=1920x1080 tools/replay.sh /tmp/pilot --quality=high --select=driver,port,backing,held` uses a sandbox with the initial boarding approach staged. An additional headless replay of a campaign save at Cold Cut passed 36 checks there. The separate 180-check boarding sequence starts at the lander and walks to both sides of the cab.


### S13 crossing inspection

* `python3 -B tests/overpass/check.py --drive --renderer forward_plus --plates wide rack cab dark` passed in a freshly imported temporary Godot project. Repeated the cab and night views under Forward+ and inspected lane, wide and dark under Compatibility. Xvfb reported its known VSync limitation under OpenGL. No game rendering settings changed.
* 6,936 geometry checks and 593 driving checks per invocation, including 1,641 samples along the lift rail. Empty Kestrel crossed at 3.71 m/s with a peak lateral error of 0.005 m. At 1,100 kg it crossed at 3.20 m/s with an error of 0.006 m. These are isolated straight runs on the fixture, separate from the field drive.


### Loading approaches and road edits

* [Field images](../captures/expedition/pin_map) include a depot before construction, two blocked jacks, a rotated site, an obstructed exchange, the marked rock before cutting, and the actual long route. The Low apron test first exposed contradictory site text and a hidden near-side arrow. Reviewed again after moving the cue towards the loading area.
* `tools/check.sh visual/apron visual/turning visual/roadboard visual/splitter routes/history routes/survey routes/dispatch routes/recon routes/region sim/overpass` covers two-sided clearance, a short drive fixture, a 2 m controller edit that passes inspection, a service cycle, hard obstructions and the cut with reload and reconstruction. A rover trip remains mandatory.
* In a duplicate of the independent tester's Manual 04, selected the field desk, fleet, exchange 71 and depot 68. A04 had 16 editable waypoints. Tapped a pin without editing, dragged 1.5 m, cancelled, cycled the scales with the wheel and D-pad, tested 10 m south and 2 m north of waypoint 2. Verified machine 43, then conveyor 45 to D01 / 08, then an approach outside the captured drive. This historical save is local QA evidence. The default test provides its own fixture.
* The independent player later surveyed a successful 913 m road with 37.6% maximum grade on a different drive. That certification was earned in the original player session without the new editor or any changes to their buildings by the test harness.


* The 960 × 540 Low and 1600 × 900 High pointer and controller replays each passed 33 checks. One earlier High attempt loaded a change to the desk while the corresponding survey script was already resident. Reproduced from a fixed copy of the staged scripts, tests and assets. No errors on that pass. See R01 for the existing verbose TAA diagnostic.


### Unfinished road and save continuity

* `tools/check.sh routes/history routes/dispatch visual/road_notes visual/continuity` exercises loss of the rolling drive, a malformed or disconnected draft, a failed commission, retirement, reclamation, and a new on-disk slot. The default controller fixture edited a short curve and kept the pins, left the terminal, pressed F5 and F9 twice, returned through the console, rechecked the stored pins and commissioned a service. 25 checks passed in the controller case.
* The separate `--resume` run used a copy of Manual 04 from Cold Cut. Tested a 2 m northward edit on the second waypoint, saved the draft and marked the conflict, then used F5 and F9 twice. The field desk restored the original drive and all 16 movable pins. The 12.9 m miss still prevented commissioning after reload. All 15 checks passed.


* The [Low field desk captures](../captures/expedition/drafts) preserve the blocked drive at 1280 × 720 and the successful short exercise at 960 × 540. On reopening, the stored draft uses an orange dashed preview and names both stops.


### Looking down through the helmet

* `tools/check.sh boots/fit visual/eva_suit visual/boarding visual/yoke visual/reader visual/footprints hands/rig hands/driver visual/continuity settings/access` passed on an isolated staged copy. The pose fixture checked the ramp, interior and eight headings on a 39.6° slope. 37,248 assertions, 40 footfalls and a worst strike error under 0.003 mm. The separate dense vertex sweep found a minimum gap of 2.00 mm and widest reach of 340.29 mm within a 341 mm controller radius.
* [Low and High field views](../captures/expedition/traverse) use actual input. Started a campaign, opened the hatch, looked down, crossed the ramp, opened the wrist reader and jumped. Wrote F5 and restored with F9 twice above ground. The High run at 1920 × 1080 added a check after the load transition. The engineer descended through 0.728 m and landed within 3 mm of the starting height. Applied **First-person suit** off from the controller menu. Confirmed it removes the boots and stops probing.
* The toes lift on the ramp, the knees follow the supporting foot and the suit releases its ground contacts in free flight. Checked the Kestrel door and driver harness separately so the two poses do not overlap.


### The engineer in sunlight

* `LF_SIZE=1920x1080 LF_TRIAL=tests/visual/sunwalk.gd tools/replay.sh /tmp/sunwalk --quality=high` passed 299 checks. Start with a fresh sandbox, disembark, turn away from the low Sun, scan, walk, jump, test the lamp and zoom, then observe the engineer from a powered survey relay. The test supplies a mast and a charged bank for the last step.
* In the [High pair](../captures/expedition/survey_suit/high-003_cast.jpg) hiding [only the suit](../captures/expedition/survey_suit/high-004_bare.jpg) in the same tick changed 135,918 pixels above 8% difference in the original PNGs. TAA was disabled for the paired renders. The initial Low replay at 1280 × 720 had 251 checks before adding the zoom and slope cases. It measured 62,644 changed pixels. Compare [mid-flight](../captures/expedition/survey_suit/low-008_loft.jpg) with [the view from the mast](../captures/expedition/survey_suit/high-010_observer.jpg).
* `tools/check.sh boots/fit visual/sunwalk visual/eva_suit visual/boarding visual/reader` passed. The boot test now checks the projected height on a 0.826 grade in eight directions and uses 37,272 assertions. The accelerated boot run also printed the tracked Jolt warning T01. During normal walking the caster alone uses the ground contact from the controller. The mast and downward inspection still trace the soles.


### Watching the first Tern unload

* The separate Low player [watched the truck](../captures/expedition/road_receipts/observer-00486.jpg) at their own [exchange](../captures/expedition/road_receipts/observer-00487.jpg). [Service](../captures/expedition/road_receipts/observer-00489.jpg) reported nine frozen pallets after the 913 m run. It also showed a plural for a single load. At Switchback, rig 94 joined the Cold Cut trunk. The [remote power display](../captures/expedition/road_receipts/observer-00531.jpg) read 28.46 kW generation, 11.65 kW demand, 13.2% cable losses and no unserved load.
* Repeated with a short three-pallet fixture. The Service panel now distinguishes [part of a delivery](../captures/expedition/road_receipts/low-010_landed.jpg) from the [final receipt](../captures/expedition/road_receipts/low-011_delivery.jpg). The tray held one, one was in the claw and one was in the bin. The clock stopped when the last pallet reached the bin. The Low X11 and headless roadboard runs each passed 44 checks.
* Checked one pallet, a mixed shipment, offload with a full depot, resuming after a hold and closing the route. `tools/check.sh intake/road intake/policy sim/receipts sim/docking sim/work_orders visual/tern visual/roadboard visual/harbor visual/first_light settings/access` covers the updated counters.


### Power cuts while waiting for a workshop

* The earlier ice-haul save stopped at 31 of 35 operations, 212 transfers and a full suit when Grid 19 began shedding. On restoring that state, Grid 01 had no loads shed. Grid 19 comprised just an extractor and a bank. The miner required another 0.047 kW.
* Repeated the same drive, four-tool line, quickload, shade recovery and crew wing. The waiting engineer stayed at Hearth. After 281 transfers the depot reported 35 of 35. The exact six goods in the manifest weighed 596 kg. Kestrel parked 6.80 m from Hearth. The receiving test then followed Inez aboard and through a second save and reload.
* `tools/check.sh sim/outage visual/meridian visual/iris visual/power visual/roadboard` includes separate circuits at opposite ends of a job and road, repeated losses of an essential load, a powered wait for an orbital pass and a solar recovery. The tests passed 494, 21, 26, 437 and 44 checks.


### T01 · Isolating the Jolt warning

The message about exhausting the physics job pool also occurs on a clean Godot 4.8 project with a single sphere, a plane and no game code. A blank scene alone did not reproduce it. The warning depends on timing. All active trials settled to the same 0.499635 m sphere height.

| Standalone case | Physics ticks | Wall time | Job wait reported |
|---|---:|---:|---|
| Empty, fixed clock | 16,000 | 0.077 s | No |
| One awake body, single-threaded scene, fixed clock | 16,000 | 5.418 s | Yes |
| One awake body, ordinary scene threads, fixed clock | 16,000 | 5.958 s | Yes |
| Fixed clock with a 500 µs yield each step | 16,000 | 20.23 s | No |
| Ordinary clock at 60 Hz | 3,600 | 59.999 s | No |

To repeat in isolation from the repository root on Linux, use the same Godot 4.8 executable as the game.

```sh
trial=$(mktemp -d)
cp tests/diagnostics/jolt.gd "$trial/"
cat > "$trial/project.godot" <<'EOF'
config_version=5
[application]
config/name="Physics timing control"
config/features=PackedStringArray("4.8","Forward Plus")
[physics]
common/physics_ticks_per_second=60
3d/physics_engine="Jolt Physics"
EOF
godot --path "$trial" --headless --disable-render-loop --fixed-fps 60 --single-threaded-scene -s jolt.gd -- 16000 active 0
godot --path "$trial" --headless --disable-render-loop --max-fps 60 -s jolt.gd -- 3600 active 0
```

With the project itself, run `tools/lf --headless --disable-render-loop --max-fps 60 -s tests/vehicles/polar.gd` and repeat with `--fixed-fps 60` in place of the frame cap. On the pre-brake-adjustment reference, the 927 m drives to Cold Cut and back took 122.9 and 131.9 simulated seconds in both trials. Outbound was empty, inbound carried 1,100 kg. Wall times for the pair were 261.962 s and 21.575 s respectively. Both passed without a job wait. These are physics checks. Rendering was disabled.

The [Godot 4.8 Jolt allocator](https://github.com/godotengine/godot/blob/4.8-stable/modules/jolt_physics/spaces/jolt_job_system.cpp) attempts to reclaim completed work when a slot is unavailable. The controls isolate an engine timing condition. They cannot exclude waits in the shipping game on another machine. Retain the exact warning, keep game timing intact and check the engine log on native hardware.


## The Switchback return

Run `tools/check.sh vehicles/payload vehicles/switchback vehicles/drive visual/descent visual/systems`. In the braking matrix 24,408 samples passed 242 checks of loaded stops and low range. Eight passes over actual Switchback terrain and the 69 basic driving checks passed. Reverse stops near (−711, −604) and (−529, −644) spent zero frames on fewer than three wheels after the last change. The earlier controller spent 111 and 174 frames there. Accelerated Jolt warnings remain tracked separately.

The 29 headless descent checks start on the surveyed rim with 1,066 kg aboard. Select low range, save, change gear by controller, reload, accelerate and turn left. The arc preview warned of a 17° bank 5 m ahead on tick 291. Body roll reached 13° on tick 375. The straight preview had given only 45 ticks of warning. The test also covers reversing, the route prompt, service braking and righting a rolled vehicle. This fixture initializes pose and cargo directly.


At Cold Cut, check the [instrument view](../captures/expedition/route_display/high-008_relief.jpg) and [course guidance](../captures/expedition/route_display/high-009_guidance.jpg) at High. The heading-up plot follows the rover and shows a load of 1,050 kg.


## From basalt to the second arrival

The independent player used a fresh Low campaign at 1280 × 720, reading the screen and using ordinary controls. No reloads through order three. By the second arrival the player had driven 9.94 km, completed 49 workshop operations and moved 15 cases in five trips. Manual 06 records the start of order four. The next session restored a copy of that save.

`sim/handoff` passed 71 checks with the completed row closed, four lifts from an empty pack, a direct transfer, an active neighbouring row, a split order and a distant rover. `sim/long_shadow`, `sim/docking` and `sim/receipts` passed 61, 23 and 67 checks. The Low `second_order` input test passed 203 checks from the saved ice return through parking at Hearth, including the objective after closing the row.

### Storing electricity in propellant

`sim/surplus` passed 2,138 checks. A half-rate split consumed 386.256 kJ including controls. A cold-start fuel cell returned 192.63 kJ to the test load after losses. The exercise covered competition for the last available power, supply interruptions, a saved batch, old profiles, workshop guidance and damaged settings. The P06 accepts variable output for its stack only. Controls and conveyors remain conventional loads.

`visual/surplus` passed 25 headless checks of the control, part-load progress, interruption and a full-rate override. One 4.2 kW battery cannot feed a full-rate 8 kW P06 by itself. `sim/grid`, `sim/work_orders` and `visual/power` passed 12,981, 2,351 and 437 checks in their targeted runs.


The same 25 controls and production checks also passed on X11 on Low and High. The [power graph](../captures/expedition/electrolysis/high-004_share.jpg) shows how the reaction shares available generation. The [Low control panel](../captures/expedition/electrolysis/low-005_hold.jpg) identifies a stopped reaction while instruments still draw standby power.

### Contact fittings

`tools/check.sh cables/geometry cables/clearance cables/fan` passed 474 geometry, 27,964 clearance and 252 branch and reel checks. Minimum separation in the fan test was 13.75 mm. The technical art review also checked 40 restored leads in a campaign snapshot and found no overlapping jackets.


### Low screen checks

The [route display](../captures/expedition/route_display/low-012_guidance.jpg) passed 49 graphical checks. The [bank preview](../captures/expedition/route_display/low-002_bank_ahead.jpg) and [measured lean](../captures/expedition/route_display/low-003_inclination.jpg) passed 30 on the alternate approach. The second delivery repeated all 203 checks with actual rendering. [Inside Hearth](../captures/expedition/receiving/low-032_collect_stores.jpg), the objective correctly identifies D01 22 after the workshop has closed the batch.


The integrated High replay of the power fittings finished without errors. Inspect the [two outlets](../captures/expedition/contacts/high-001_paired.jpg), [bank](../captures/expedition/contacts/high-006_cold.jpg) and [vehicle connection](../captures/expedition/contacts/high-016_service.jpg).

On the integrated candidate, 123 distinct headless regressions from `tools/check.sh` passed in isolated profiles. The updated nursery hint also passed the revised life support test. The independent session and the multi-hour input replay have separate evidence because the latter uses known routes.


## Manual prospecting and inventory

* The [material wheel](../captures/expedition/prospecting/low-020_receiver.jpg) passed 544 checks from a new Low campaign. The test used a key hold, shoulder hold and release, directional selection, number keys and a mouse click. [The ice return](../captures/expedition/prospecting/low-022_ice_signal.jpg) leaves Cold Cut unvisited. At the [quarry rim](../captures/expedition/prospecting/low-026_rim.jpg) the contour follows local heights. The test also saved a selected material and waypoint, reloaded and checked that a repeat pulse left a manually selected destination intact.
* `sim/veins` passed 666 checks across 15 deposits. Each rig was placed using the ordinary slope, obstruction and mineral checks, connected to a half-charged test bank and run for 85 simulated seconds. All 15 produced the expected cargo. A fresh empty bank did not power the miner.
* [Kestrel](../captures/expedition/prospecting/low-001_holds.jpg) and [depot inventory](../captures/expedition/prospecting/low-006_depot.jpg) passed 18 Low graphical checks and 16 headless checks. The fixture supplies initial cargo. Inputs moved two cassettes, verified 284 kg more on the truck, opened recipes, returned the rack by Shift-click, dragged one hydrogen cylinder, moved tiles by controller and saved and restored. A distant transfer preserved all stock.
* Menu selection passed 18 Low graphical checks and 10 headless checks, including scroll clamping, list dragging, triggers and pointer targets. See the [installation list](../captures/expedition/prospecting/menu-002_installations.jpg) and [selected process](../captures/expedition/prospecting/menu-006_pinned.jpg).

Run `tools/check.sh sim/veins visual/menu_focus visual/pack visual/prospect` to repeat the headless checks. For mouse coverage use `LF_TRIAL=tests/visual/pack.gd LF_SIZE=1280x720 tools/replay.sh /tmp/lf-inventory --quality=low` and repeat with the other visual scripts.


## Choosing a supply route

The [campaign ledger](CAMPAIGN_QA.md) covers the complete input-driven chain and explains how to audit and resume the run. The independent session above remains separate.

* **Material scanner.** The [High wheel](../captures/expedition/deposit_map/high-020_receiver.jpg) now leads to a [Low map comparison](../captures/expedition/deposit_map/low-023_compare.jpg). X11 passed 558 checks at 1280 × 720 on Low. That pass revealed a lingering report from the previous pulse. Removing it and adding two assertions brought the High 1920 × 1080, Low 1280 × 720 and headless passes to 560 checks each. The [five groups](../captures/expedition/deposit_map/high-027_signals.jpg), a non-nearest target, reload, pin priority and [the approach to the mine](../captures/expedition/deposit_map/high-029_rim.jpg) were exercised.
* **Menu and map.** A utility tap initially opened the wrong layer on the next map visit. The original map replay reproduced five failures. After separating wheel choices from utility pulses the same 82 checks passed, including layer changes, controller zoom and manual pin persistence.
* **Ice routes.** All 77 receipt and relay checks passed. These include driving to each alternative ice outcrop, denying drive credit on foot, keeping Cold Cut unvisited when elsewhere and retaining the result on restore. All 666 checks across the 15 deposits passed again.


* **Inventory limits.** The High replay passed 25 checks, including a packed [vehicle](../captures/expedition/deposit_map/high-002_holds.jpg), [depot](../captures/expedition/deposit_map/high-007_depot.jpg) and empty machine. Only two 142 kg cassettes fit with 422 kg left on Kestrel. The count preview and the actual mass change agreed. Supplying a previously empty P08 from the field pack moved one unit of hydrogen. The headless version passed 23 checks, and the local storage simulation passed 651. The additional Low pass held a pointer drag for three ticks before drawing to expose the actual item under the cursor. All 26 checks passed. Review the [partial stack](../captures/expedition/deposit_map/low-001_capacity.jpg), [hydrogen in transit](../captures/expedition/deposit_map/low-006_drag.jpg) and [first charge at the fuel cell](../captures/expedition/deposit_map/low-009_feed.jpg).


### Integrated regressions

Ran all 127 distinct cases listed by `tools/check.sh` on an isolated copy of the integrated game and tests, including the deposit, inventory and gallery approach changes on `adf0aac`. Every case passed in a fresh profile. The EVA, drive and payload stress tests each logged one instance of [T01](#t01--isolating-the-jolt-warning). These are software-renderer and accelerated simulation results. The [target benchmark](BENCHMARK.md) remains a separate check.

### Landing on the far side

* On the resumed Low run, the independent player moved cargo with drag, Enter and All. Shift-click in the observation tool selected a slot and left its weight unchanged. Replayed the same eight pointer events with `tools/check.sh input/observer`. The modifier now survives mouse down and up. The following drag carries a held left button with Shift released. The final tap carries neither stale modifier nor drag state.
* The same player tried to jump two belts and eventually walked around. `tools/check.sh eva` passed all 22 checks. At a sprint the suit cleared a 1.07 m rail 6.16 m from takeoff. The measured flight lasted 2.633 s, reached a 1.387 m apex and travelled 12.429 m. The short run-up hit the rail and issued one event. Walking into the rail and clearing it at speed each issued zero. The accelerated run logged the known T01 job warning.

### Long Shadow on the independent route

The player restored Manual 06 in an isolated Low session and drove to Glass Flats and a second ilmenite seam. They ran both miners off the rover and added a transmission line, relay and depot at the second stop. A transfer to the depot left [1,092 of 1,100 kg in Kestrel and 126 of 135 kg in the suit](../captures/expedition/long_shadow_drive/low-hold.jpg). The return to Harbor included two recoveries.

The [working production line](../captures/expedition/long_shadow_drive/low-production.jpg) finished 79 cycles and 922 transfers. The player [jumped the rail](../captures/expedition/long_shadow_drive/low-rail.jpg) with a running start and carried the 365 kg delivery to the workshop in three trips. The [fourth receipt](../captures/expedition/long_shadow_drive/low-receipt.jpg) opened [the flight order](../captures/expedition/long_shadow_drive/low-flight.jpg) at a campaign clock of 3 h 34 min 55 s. This clock includes fast-forwarded shifts.

These frames predate the following changes. The [requirements panel](../captures/expedition/long_shadow_drive/low-requirements.jpg) showed successful auxiliary supply while the visor still labelled the cargo count as a power objective.

* `tests/eva.gd` passed 37 checks, including both sides of a low guide, a long running jump, full ballistic air time, no steering after takeoff and rejection of a high span. Holding a sideways input during a jump had no effect on the landing.
* `tests/visual/vault.gd` passed seven checks on an installed S12. Starting from rest against the side, gamepad A cleared a 1.05 m rail. A quicksave before the boot left the rail restored to a landing within 1.2 cm of the uninterrupted one. Space crossed back.
* `tests/vehicles/obstruction.gd` passed 11 checks, including drive direction, braking, charge, walls, grade and repeated input. The separate approach replay drove into the 5.3 m Rift boulder at the landing bench, displayed a warning after sustained contact and backed away.
* The standard order-five bill includes both site kits, dry flight hardware and propellant. It calls for five loads of ilmenite and three of silica from empty stores. `sim/long_shadow` passed 71 checks, including a phase change, the absence of a forecast in sandbox and no mutation of live orders.

Low captures at 1280 × 720 confirmed the [correct workshop readout](../captures/expedition/hauling/low-001_field_receipt.jpg) after loading the return save. All 19 workshop checks passed. The follow-up Low run passed seven vault checks and 16 depot approach checks. It shows the boots crossing the rail and the rack holding 62 frames beside an empty pack. The engineer [stopped at the guide](../captures/expedition/hauling/low-001_edge.jpg), [cleared it](../captures/expedition/hauling/low-002_vault.jpg) and [crossed back](../captures/expedition/hauling/low-003_far_side.jpg).

The 16-check approach replay found a missing direction display if a pilot boarded before the first step on the ground. The corrected [visor](../captures/expedition/hauling/low-001_approach.jpg) read 14.1 m, matching the [rover hold](../captures/expedition/hauling/low-003_deck_range.jpg). The [pack](../captures/expedition/hauling/low-002_pack_range.jpg) measured 13.5 m from the seat. The hold [became available at 11 m](../captures/expedition/hauling/low-004_ready.jpg). The [rock warning](../captures/expedition/hauling/low-005_blocked.jpg) appeared at 0.01 m/s. A separate input replay at Far Spur passed 38 checks. The forecast was visible before lifting eight loads, the ninth was refused, and two loads remained in the mine.

### Independent route from the fifth order to Mars

The same player continued from Manual 02 on Low at 1280 × 720. The independent test agent used the [display harness](OBSERVER.md) to inspect selected rendered frames and make driving, construction and production decisions. All simulation ticks ran between those frames. This was a separate settlement from the [campaign regression](CAMPAIGN_QA.md).

* After returning from Far Spur with 630 kg of ilmenite, the player finished [315 operations and 3,645 transfers](../captures/expedition/field_departure/low-hardware.jpg). They loaded [1,018 kg of flight hardware](../captures/expedition/field_departure/low-manifest.jpg), installed the cryogenic plant and completed the [82-operation propellant run](../captures/expedition/field_departure/low-cryogens.jpg).
* They installed L01 at Departure Terrace and [handed over the first six items](../captures/expedition/field_departure/low-dry.jpg). A ridge obstructed the first observation site. The player drove up to [East Shelf](../captures/expedition/field_departure/low-east.jpg) and [powered G01](../captures/expedition/field_departure/low-observation.jpg).
* The depot [denied loading at 12.1 m](../captures/expedition/field_departure/low-outside.jpg) and [permitted it at 12.0 m](../captures/expedition/field_departure/low-inside.jpg). The return to the apron delivered the [48 remaining loads](../captures/expedition/field_departure/low-delivered.jpg). The rover odometer reached 31.47 km after clearing the range.
* Inside G01 the player sighted Harrier [through the telescope](../captures/expedition/field_departure/low-telescope.jpg). The battery covered demand above generation during the [30-second conditioning test](../captures/expedition/field_departure/low-pumps.jpg). The player launched without skipping the film. [Both gauges reached 24 of 24](../captures/expedition/field_departure/low-received.jpg) before the [Mars burn](../captures/expedition/field_departure/low-burn.jpg) and the [return above their own colony](../captures/expedition/field_departure/low-home.jpg).
* The jump from the [surface camera](../captures/expedition/field_departure/low-rise.jpg) to the [pitch programme](../captures/expedition/field_departure/low-pitch.jpg) was easy to misread. The clock had advanced by about two minutes. At reduced size the new time looked like twelve seconds. On the original frame the player confirmed it read T+02:12. These images predate the new time labels.
* [Back at G01](../captures/expedition/field_departure/low-postflight.jpg), the telescope showed the [empty apron](../captures/expedition/field_departure/low-empty.jpg). The player saved [Manual 01](../captures/expedition/field_departure/low-manual.jpg), returned to the title, opened Credits and loaded the slot. G01 still reported [864 kg received](../captures/expedition/field_departure/low-flight_complete.jpg). This settlement had 65 installations and two powered grids.
* The player started and paused [Return Freight](../captures/expedition/field_departure/low-freight.jpg), [Night Garden](../captures/expedition/field_departure/low-garden.jpg) and [Twin Apertures](../captures/expedition/field_departure/low-apertures.jpg). The [Tern shortcut](../captures/expedition/field_departure/low-road.jpg) opened the vehicle with six loads delivered. The run checked simultaneous projects and [suspending one](../captures/expedition/field_departure/low-paused.jpg). Project completion was checked separately with a fixture.

The [final pause](../captures/expedition/field_departure/low-clock.jpg) read 2 h 56 min 14 s, just under the three-hour target. The shift clock was at 07:39:54 on reloading Manual 01. The independent player used three sessions, 1,286 batches of inputs and 2,565 rendered observations on Low, continuing the same colony across two version changes. Fixed simulation steps, time spent reviewing screenshots and gaps between sessions make the wall time unsuitable for estimating human playtime. This run used silent audio. It cannot certify live performance or changes between observations.

### Finding the still-loaded apron kit

A player parked at the launch site with a full 289 kg kit in Kestrel. Placement still called for new parts. Restoring the campaign from step 42 reproduced the misleading list with the receiver 13.121 m away. The position of the stand, at the side of the platform, controls cargo access.

| Out of reach | Rotated toward the truck |
|---|---|
| [13.1 m from the inspection stand](../captures/expedition/apron_guide/low-004_stand_beyond.jpg) | [7.9 m with 289 kg available](../captures/expedition/apron_guide/low-005_stand_reached.jpg) |

The Low input replay turned the apron both ways, checked the unchanged cargo before payment, [built it with a controller](../captures/expedition/apron_guide/540p-006_build_apron.jpg), delivered six items and [tracked South Rim](../captures/expedition/apron_guide/low-013_track_gallery.jpg) from the order panel. Opening the chart showed the [same site selected](../captures/expedition/apron_guide/low-014_shelf_pin.jpg). All 45 checks passed on Low and with drawing disabled. The 49-check range test distinguishes 12.005 m, 11.99 m and an actually missing component. An independent review of the first render found two uses of D-pad down side by side. Both reach directions now show the trigger. The 61 input checks and the 45-check apron replay passed again with the new labels, which fit at 960 × 540.

### The visor, the receiver and the driver

An independent player pressed Change view after installing a relay. Outside construction that action reduced the suit display. Four follow-up checks failed on the old interface. There was no reminder of the way back on keyboard or controller. It also hid a requested mineral bearing and the driving instruments. Once seated, Change view could only change the camera.

Repeated the opening through the first order, walked around the rover, reduced the visor, scanned for ice, waited for the echoes to expire, boarded, switched to chase view and got out. All 194 checks passed on Low at 1280 × 720 and again with drawing disabled. The first revision left the tip alongside the mineral signal. The final one retires it as soon as the scan starts.

| On foot | Material return | Controller |
|---|---|---|
| [V and Q](../captures/expedition/suit_display/low-061_reduced.jpg) | [903 m to Cold Cut](../captures/expedition/suit_display/low-062_ping.jpg) | [D-pad down and LB](../captures/expedition/suit_display/low-063_reduced_pad.jpg) |

Battery, gear and speed remain visible in the [cockpit](../captures/expedition/suit_display/low-064_aboard.jpg) and [chase camera](../captures/expedition/suit_display/low-065_drive_reduced.jpg). Getting out restores the suit preference. The input suite also repeated prospecting, reader access, device changes, menus, freight and construction. These use generated control events. Physical gamepad testing remains open.

### Freeing a rover with no traction

The independent driver reached 0.0 m/s near Departure Terrace and could neither drive away nor dismount. Using the jacks through Shift clock worked. In a controlled replay a narrow support between the tracks held the chassis with zero wheels touching. Both keyboard and controller then offered a dismount, followed by a request to brake.

The jacks now require at least 0.8 seconds of chassis contact at less than 0.12 m/s and 0.08 rad/s when fewer than two wheels support an upright rover. Rollover recovery still has its [own prompt](../captures/expedition/chassis/low-011_inverted.jpg). Neither slowing near the crest nor a free fall qualifies for the new recovery action.

| Control | In the air | Resting on the hull | Back on the wheels |
|---|---|---|---|
| Keyboard | [Wait](../captures/expedition/chassis/low-015_wait.jpg) | [E to use jacks](../captures/expedition/chassis/low-016_perched.jpg) | [Dismount](../captures/expedition/chassis/low-017_freed.jpg) |
| Gamepad | [Wait](../captures/expedition/chassis/low-018_wait_pad.jpg) | [X to use jacks](../captures/expedition/chassis/low-019_perched_pad.jpg) | [Dismount](../captures/expedition/chassis/low-020_freed_pad.jpg) |

The first Low render still showed a temporary request to wait after presenting the jacks. Using one live instruction cleared that conflict. A repeat at 960 × 540 passed all 63 checks from a loaded campaign save. With drawing disabled the test passed 57 checks each from that save and from sandbox. Cargo and the seat state survived both recoveries.

The integrated run passed all 131 cases. Four reported the accelerated Jolt job wait documented under T01, in EVA, drive, payload and polar terrain. The separate construction replay above reran after the controller label change.

### Idle depots and live orders

In the independent player's postflight colony, D01/08 had six tools. The shortcut still said **Set up workshop**. The saved layout reproduced that mismatch. On Low at 1280 × 720 the [field desk](../captures/expedition/after_departure/low-001_linked_desk.jpg) and [depot console](../captures/expedition/after_departure/low-002_linked_terminal.jpg) now both show six tools connected. Eight checks passed with drawing disabled and again on the display. Separate depots without links still offer setup.

The work order test resumed a first-order return, built a four-tool line and confirmed the idle tool count. Starting production changed the row to **1 tool assigned**. All 99 checks passed, including saving and restoring while a batch was in progress.

### Reading the mission clock

In a Low flight at 960 × 540 the [pitch programme](../captures/expedition/time_cuts/low-018_pitch.jpg) marks a two-minute cut. The [normal ascent](../captures/expedition/time_cuts/low-019_edge.jpg) readout resumes after 2.75 seconds. [Rendezvous](../captures/expedition/time_cuts/low-020_meet.jpg) introduces the next orbit for three seconds. The [approach view](../captures/expedition/time_cuts/low-021_deck.jpg) restores the usual label with a closing distance. This full flight passed 109 checks.

The independent player saw a preflight save notice resurface at G01 after the film. The slot still held the correct preflight state. A quicksave before authorisation reproduced the stale notice ten seconds into the film. The visor now expires hidden messages on flight ticks. Running `tests/visual/halcyon.gd` with `--resume --check-notice` passed 110 checks, and adding `--hold` passed 18 checks covering a paused countdown and stand down.

### Reversing the Kestrel power lead

During the independent return with 630 kg of ilmenite, the player chose to charge from D01. The highlight landed on the option that discharges Kestrel. A new assertion reproduced this on the old panel. The connected action now changes to **Retract Kestrel lead** at the same location. A second quick tap cannot switch direction or unplug the cable.

* The first Low pass exposed a second problem. At 0 kW the temporary notification claimed the rover was charging. The panel now displays live direction, measured kW and the reason for waiting.
* Repeated `tests/visual/approach.gd` with 34 headless checks and 35 X11 checks at 1280 × 720 on Low. The initial fixture uses the field player’s 11.9 kWh state of charge. The final switch uses a near-full battery that displays 44.00 kWh. The status rounds at the same precision. [Enter connects the charger](../captures/expedition/service_lead/low-005_charging.jpg) and a repeated press keeps it connected. [Gamepad A supplies the depot](../captures/expedition/service_lead/low-006_supplying.jpg) at 0.18 kW. [A click switches back to charge](../captures/expedition/service_lead/low-007_reversed.jpg) and the depot shows 0.18 kW unserved.
* Five Low campaign continuations exercised the original service connections at Cold Cut, the ridge, night power, Far Spur and Glass Flats. They passed 160 checks. The gallery continuation passed 104 more through departure, free play and reload.
* All 131 isolated tests passed after the focus correction. Seven tests logged the known [accelerated Jolt warning](#t01--isolating-the-jolt-warning). The additional status assertions and on-screen checks above followed that run.

### Moving the last item in a stack

Independent review of the High cargo footage found two amber notices after a successful transfer. Kestrel had 50 kg free, too little for a single 142 kg frame. The [corrected High shot](../captures/expedition/showcase/high-loadout_00055.jpg) names the destination of the frozen feed in teal and shows the next item’s mass against the remaining capacity.

A second press of gamepad A after depositing all the tiles also moved a frame. The empty stack had changed the selection. Repeating the input now keeps the depot and receipt unchanged. The guard applies only when a transaction changes the selected product or storage. Selecting another product manually still allows an immediate transfer.

`tests/visual/pack.gd` passed 25 checks without drawing and 28 on Low X11. The latter includes [splitting a load](../captures/expedition/service_lead/low-003_split.jpg), shift-click, drag, [gamepad deposit](../captures/expedition/service_lead/low-007_depot.jpg), save and reload. All 131 isolated tests passed again after the receipt and battery precision changes. Six logged the known Jolt wait on accelerated physics.

### Low graphics review and installed package

* The independent player restored the fifth-order settlement in a new profile and repeated the crossing. From a stop at [the track beside Hearth](../captures/expedition/hauling/low-rail_start.jpg), a single gamepad or keyboard jump now reaches [the habitat side](../captures/expedition/hauling/low-rail_end.jpg). That player also crossed back over [the curved guide](../captures/expedition/hauling/low-return.jpg).
* The Low Far Spur replay passed all 38 checks. The [mine's Cargo page](../captures/expedition/hauling/low-005_stock.jpg) showed demand for five ilmenite loads in the next order, with space for eight of the ten loads on hand. At [1,008 kg](../captures/expedition/hauling/low-006_weight.jpg) the next load was 34 kg too heavy. The field pack now reports “No other cargo” when the frame rack is occupied and the loose cargo slots are empty.
* A fresh checkout of `adf0aac` produced both native packages. We checked the hashes of both archives and their extracted contents. The Linux release launched twice on X11 and continued the quicksave after EVA. Its Low validation run completed all five scenes at 960 × 540 on software Vulkan. The benchmark label covered the mission on three views. The revised label reads the visor's occupied rectangles. [Factory at the same resolution](../captures/expedition/hauling/low-factory.jpg) shows the separation. These are smoke tests. Windows startup and GPU performance remain open.
* An isolated integrated run passed all 131 distinct cases in `tools/check.sh`. The known accelerated Jolt wait appeared in EVA, vehicle drive, obstruction and payload. There were no script or engine errors. The follow-up copy change to the frame rack also passed the 16-check Low approach replay.

### Playing the exported Linux finale

From a fresh clone of [665e84a](https://github.com/hermes-gadget/lunar-frontier/commit/665e84a8da6c980b849c641e6ea39fb0514fcbcb), the two export packs passed 771 resource checks each. Both ZIPs passed SHA-256 checks and extracted into a path containing spaces. Both extracted manifests matched their files. Only the Linux program ran on this host.

The [native flight probe](PACKAGING.md#follow-a-mature-expedition) copied the verified step 47 quicksave into an empty profile, then used XTest on the release binary. Low at 960 × 540, X11 and software Vulkan. The driver confirmed departure at the [gallery desk](../captures/expedition/native_departure/low-desk.jpg) and [safety check](../captures/expedition/native_departure/low-authorise.jpg) and issued no inputs during the flight.

| Tower clearance | Rendezvous | Transfer |
|---|---|---|
| ![Ascent](../captures/expedition/native_departure/low-clear.jpg) | ![Approach](../captures/expedition/native_departure/low-orbit.jpg) | ![Propellant transfer counters](../captures/expedition/native_departure/low-transfer.jpg) |
| [Departure burn](../captures/expedition/native_departure/low-burn.jpg) | [Colony flyover](../captures/expedition/native_departure/low-home.jpg) | [Back at G01](../captures/expedition/native_departure/low-return.jpg) |

After the final receipt, the driver saved, used the pause menu to quit, started a second process, chose Continue and [saved again by the telescope](../captures/expedition/native_departure/low-restore.jpg). Both processes exited through the menu with no error in either engine log. The reader verified five receipts including the original paid goods, three residents, 45 installations and the same odometer. The two automatic saves bracketed at least 105 simulated seconds of flight. The postflight quicksave survived a complete restart. Fixed steps and silent audio make this a functional test only.

### Through the first furnace trip

An independent checkout arrived at Hearth 10.75 s earlier in colony time than the previous graphical run. F01 cut out before dawn with 50 of 69 operations complete. The voltage warning correctly interrupted the shift. The driver attempted to collect the order too early.

* From step 07 the revised driver recognised the warning at 3,821.50 s, reset the contactor from Hearth, waited for sunlight and finished 69 operations. Steps 08 and 09 passed 33 and 42 checks respectively.
* From the interrupted step 08 save, the Low graphical run reached the protective stop. The [service panel](../captures/expedition/campaign/low-furnace-reset.jpg) showed a 15 s remote check and retained the batch at 97%. The [road freight panel](../captures/expedition/campaign/low-recovered-dispatch.jpg) then showed Tern 61 outbound to Cold Cut. All 63 checks passed. The test used the original unmodified save and the existing service controls.

### Quitting with work still queued

Two Low X11 visits stopped responding after the silica and ilmenite deliveries. Both had printed successful cargo checks. Neither produced a successful exit receipt. Both long drives passed on repeat from the last verified predecessor. A separate diagnostic used copies of the pre-unload saves, without crediting these shorter runs as campaign progress.

* Without drawing, the short visits deposited 13 loads of silica sand and eight of ilmenite, then exited. Restoring the silica approach also exposed a test error. Kestrel was about 40 m from the map origin but inside Harbor's 12 m receiving radius. The replay now uses the distance to the depot to decide whether to drive again.
* With Vulkan, the silica diagnostic got through audio shutdown, the quit request and the scene finalizer. It then timed out before the usual XR shutdown line. This narrows the interval but does not identify the blocked native thread. See the [scene teardown](https://github.com/godotengine/godot/blob/4.8-stable/scene/main/scene_tree.cpp#L796-L823) and [engine cleanup order](https://github.com/godotengine/godot/blob/4.8-stable/main/main.cpp#L4905-L4942).
* The worker pool checks both queues when workers become idle at shutdown. A backlog is a plausible trigger. [Godot worker pool](https://github.com/godotengine/godot/blob/4.8-stable/core/object/worker_thread_pool.cpp#L537-L557), [upstream hang report](https://github.com/godotengine/godot/issues/126038).
* In a separate copy, a low-priority marker submitted **after** the normal audio drain took 521 ms to finish at Harbor. That process exited normally. The second handover finished the same check in less than a millisecond. The game now continues processing frames until the marker finishes, then collects it before quitting.
* The [continuity regression](../tests/visual/continuity.gd) submits 14 low-priority tasks on this 12-worker host. The old exit reached quit with only three started. The amended exit saw all 14 started on each of three runs. All 31 save, recovery and shutdown checks passed each time.

* The production code with the marker and no diagnostic hooks passed both graphical deliveries from the isolated pre-unload copies. The silica delivery passed 10 checks and ilmenite passed 11. The engine logged XR teardown and exited with status zero both times. Releasing the scene earlier also worked in isolation. Only the worker check covers the regression without changing the normal scene lifetime.

### A depot in the Linux executable

The native probe accepts the verified delivery at Glass Flats or Far Spur. With the extracted Linux export from `665e84a`, the first Glass Flats trial reopened the correct position, then timed out waiting for the second process to exit. That trial did not pass. It had no image of the last confirmation.

The repeat separated the menu inputs and captured [Quit on the first visit](../captures/expedition/native_depot/low-quit.jpg) and [Quit on the second](../captures/expedition/native_depot/low-second-quit.jpg). Both processes returned zero. The [empty truck](../captures/expedition/native_depot/low-hold.jpg) and [restored position at Harbor](../captures/expedition/native_depot/low-restored.jpg) matched the saves. Both visits advanced time and preserved three receipts, two residents, 40 installations and distance driven. The reader also accepted the previous EVA and departure save pairs. A checkpoint from the wrong step and two conflicting probe modes were rejected.

### Ultra gallery

Rendered the [nine-frame set](FOOTAGE.md#ultra-stills) with Vulkan Forward+ on llvmpipe at 2560 × 1440. All seven runs exited normally. The PNGs were distinct, decoded at the requested resolution and matched their checksums in the finished archive. Reviewed the ramp, rail, three views of the moving Tern, settlement, three-person watch, tower clearance and departure burn. The tread and suspension remain aligned in the [close view](../captures/expedition/ultra/ultra-tern.jpg).

The existing R01 verbose texture-format diagnostic appeared once per run. The stills establish framing and legibility. Check temporal stability and performance on the target GPU.

### Gameplay trailers

Reviewed decoded contact sheets from the two trailers and the full showcase. The [shot and sound guide](FOOTAGE.md) describes the in-engine capture, development cameras, time changes and audio mix. These timings are playback rates.

| Film | H.264 at 1920 × 1080, 30 fps | Stereo AAC | English captions |
|---|---|---|---|
| Ignition | 1,104 frames, 36.80 s | 48 kHz, −13.7 LUFS, −1.8 dBTP | Four cues in the companion SRT |
| Gameplay trailer | 1,338 frames, 44.60 s | 48 kHz, −15.3 LUFS, −2.3 dBTP | Eight cues in the MP4 |
| From Shearwater to Mars | 3,180 frames, 106.00 s | 48 kHz, −16.2 LUFS, −1.9 dBTP | Four cues in the MP4 |

* Decoded every frame in each file. Identical adjacent images in Ignition were confined to the intentional 0.4 s blackout and end fade. The 44.60 s trailer had three matches during its final black hold.
* For the High showcase, decoded video, stereo audio and the four radio cues from `Lunar-Frontier.mp4`. Compared adjacent frames within each of 26 shots and inspected contact sheets at the largest changes. The menu opening, habitat placement, movement through the hatch and orbital camera changes matched the intended action. The Tern drive runs for five continuous seconds, from frame 1,190 through 1,339.
* The first fast export ended during encoding. The new edit checkpoints nine sections at hard cuts, concatenates the video and encodes the soundtrack once. All 1,104 presentation timestamps were within one microsecond of frame number divided by 30. Both streams start at zero and end together. The beat resumes at 22.4 s and the logo lands at 33.6 s.
* The short cuts use separate ranges for views through the gallery and the following camera. Reviewing the frames between them caught the scope rim crossing the upper tanker. The [defect log](DEFECTS.md) tracks that shot.

### Freight camera and Ignition Recut

* At 640 × 360 the original Tern shot had three jumps over ten pixels in the first 28 frames. The peak moved from 50.95 to 0.45 pixels with the camera riding the chassis. The full 150-frame simulation measured 0.172–0.214 m of chassis travel per frame.
* The alternate 36.80 s cut replaces 16.0–19.2 s and 28.6–29.6 s. Its truck stays on screen for 24 frames. Across all 23 transitions the largest measured translation at frame centre was 0.43 pixels. Reviewed the two replacement windows and decoded the entire file with FFmpeg. Every one of the 1,104 frames has the expected presentation time. Compressed audio packets and the four caption cues match the first release.

The final Ignition edit restores both [truck shots](../captures/expedition/showcase/high-tern_00582.jpg). The table reports the largest single-frame translation measured by the [motion check](../tools/check_tern_motion.py) at 640 × 360. All 149 source transitions and the decoded shots stayed below the ten-pixel jump threshold.

| Material | Transitions checked | Original peak | Corrected peak |
|---|---:|---:|---:|
| 150 High source frames | 149 | 68.60 px | 0.45 px |
| Ignition, 16.00–19.20 s | 95 | 84.88 px | 1.38 px |
| Ignition, 28.60–29.60 s | 29 | 67.77 px | 0.45 px |
| Gameplay trailer, 21.90–26.20 s | 128 | 68.60 px | 0.42 px |
| From Shearwater to Mars, 39.67–44.67 s | 149 | No earlier encode | 0.43 px |

An independent review covered all 255 decoded Tern frames. The first Ignition shot pushes in close enough to crop the rear wheel and tank at the end. No wheel separation or periodic jolts were visible. The gameplay trailer went from 26 jumps to zero in the same 128 transitions.

Kestrel uses two other views, the dashboard and the exterior chase camera. A separate optical flow pass tracked those areas across 276 source transitions and 272 within-shot transitions in the two delivered edits, including the brief cutaway at 32.2 s. No repeated frame or jump over ten pixels was detected. The largest movement was 9.76 pixels in the rapid crop of the dashboard, compared with 0.39 pixels in the raw drive.

Both v2 files decoded from start to finish with FFmpeg. They retained every presentation time within ten microseconds at 30 fps and matched the corresponding original compressed audio packets and captions. These checks cover the captured sequence. Playback on the target machine remains a separate test.

### Ascent tracking

Re-rendered the complete High take from frame 771 to 911. The [view through the telescope at frame 826](../captures/expedition/showcase/high-ignition_00826.jpg) shows the full nose where the scope rim previously passed over it.

Loaded the gallery from a copy of the campaign save at step 47. In the view from G01 the physical eyepiece, bearing axis and Harrier centreline stayed aligned at tower clearance, at [31 m](../captures/expedition/launch_tracking/high-014_clear.jpg) and at [61 m](../captures/expedition/launch_tracking/high-015_climb.jpg). The [following view](../captures/expedition/launch_tracking/high-016_pass.jpg) took over after the sight returned to the apron. The complete departure, receipt, free play and saved return passed 104 checks with rendering off, then the same 104 with High 1920 × 1080 X11 captures selected. The High run logged a verbose Vulkan image format diagnostic. Confirm on the target GPU.
