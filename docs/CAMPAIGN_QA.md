# Campaign verification

## South Pole 2.2 • acceptance criteria

The required run begins on a new Landing Bench seed. A single independent player must reach the cabin, establish services, fulfil the orders, staff a working settlement and supply the three campaign flights on the same colony. After watching the departure, the player must save, quit, relaunch and continue in free play. Keep the complete sequence of ordinary saves, input history and numbered captures. The acceptance review checks that these belong to the same build and run.

The first independent development run reached Heavy Industry with 12 frames from a depot and eight tiles from the pack. The player questioned a working pump while the first melt was in transit, mistook an earlier batch receipt for fresh stock and saw zero shipped after the depot filled. A separate attempt on revised content reached the cabin and saved there. Approaching the hatch from the side exposed a railing problem. Neither attempt establishes campaign acceptance.

A later independent run reached Water and Air after driving Kestrel and delivering eight steel billets, two hub motors and two hardened gears. The work desk still showed an old receipt after a partial delivery. Check the running counts after each confirmation. Inspecting the work order should show the remaining milestone or shipment. Keep the radio receipt brief and let the player continue working.

Repeat those observations on the frozen build. Look for the ice connection and melt countdown, age of the last batch, guidance to the foot of the ramp, distinct carried and shipped counts, and an explicit handover. Record the same player’s progress through departure and a cold return to free play. The 2.0 route below predates these systems.

## Expansion 2.0 • one continuous Low campaign

A scripted player left the pod at Landing Bench, chose a site for Hearth, supplied three flights and completed two surface contracts after departure. Every leg started a fresh game process using the preceding leg’s ordinary quick save. This is a **simulation and progression test**. The clock includes accelerated shifts, and the driver already knows where to go. It cannot establish how long an unaided player will take.

| Measure | Evidence |
|---|---|
| Source and start | [a097b7aac7861aef3ce0faf0758f20f9d22eb3e0](https://github.com/hermes-gadget/lunar-frontier/commit/a097b7aac7861aef3ce0faf0758f20f9d22eb3e0), clean, seed 115810, standard recipes throughout |
| Renderer | Godot 4.8, Low, OpenGL compatibility, Linux software rendering, Xvfb, dummy audio |
| Player journey | 128 chapters, 5,580 checks, 672 captured frames, 127 matching save handoffs |
| Time | 3 h 33 min 16 s of replay processes, including loading and capture. 16 h 23 min 03 s of colony time through the second contract |
| Final settlement | 71 installations, 92 links, three specialists, zero emergency rescues |
| Travel and freight | 27.082 km recorded in Kestrel. 26 Tern and seven rail deliveries. 7.206 t total, comprising 354 units of ice and 276 of ilmenite |
| Warnings | One unsupported VSync notice per process on the virtual display. No failed assertions, script errors or engine errors in this run |

### What the signed receipts show

Times below come from saved programme receipts and flight records, rounded to the nearest second. They can precede the corresponding quick save by several seconds.

| Colony clock | Event | Material delivered |
|---:|---|---|
| 00:02:49 | First Breath | Hearth commissioned and entered |
| 00:16:17 | Foundations | 12 frames and eight tiles |
| 01:10:54 | Heavy Industry | Eight steel, two motors and two gears |
| 02:09:21 | Water and Air | Six clean water and three oxygen packs |
| 04:02:04 | Connected Settlements | Four controllers and two shields |
| 05:29:55 | Beneath the Surface | Six superalloy and two bits |
| 07:11:25 | Industrial Independence | Two flight racks and one guidance assembly |
| 10:12:21 | Gateway qualification | Flight 01 docked |
| 13:47:21 | Repeat service | Flight 02 docked after automatic turnaround |
| 15:57:40 | Mars departure | Flight 03 docked and the campaign entered free play |
| 16:23:03 | Final checkpoint | Rover and shielding contracts fulfilled |

All three flights left pad 156. Each flight consumed a separate tanker, 24 units of liquid hydrogen and 24 units of liquid oxygen. Cumulative paid cost was three tankers and 72 units of each cryogen. The last checkpoint has the same three completed flights and the same nine signed receipts.

### Time spent waiting

The drive and construction episodes use player inputs. Long production orders also use the shift clock. The route logged 255 shift outcomes, including 139 requested durations, 78 ridge warnings and 22 solar event warnings. The other 16 outcomes have different end conditions. For the second and third tanker builds, the driver requested a five-minute shift 19 and 25 times respectively. The third build stopped for 12 ridge warnings, three solar events and ten time limits. This is material friction even in an already supplied colony. These figures describe the recorded revision.

### Reproduce the campaign and check the evidence

From a clean imported project, choose a fresh output directory. Keep the complete run folder together, including the JSON report, each chapter’s log, quick save and PNGs.

```bash
journey="$PWD/build/frontier/standard-journey"
python3 tools/frontier.py --standard --quality low --through shield_handover --output "$journey"
LF_PROFILE="$(mktemp -d)" tools/lf --headless --disable-render-loop --audio-driver Dummy \
  -s tools/audit_frontier.gd -- "$journey/report.json" --complete
```

The audit reads each file with the game’s archive reader. It checks the save against the recorded digest, compares consecutive handoffs, checks roster and shipment continuity, checks that earlier flights remain unchanged, reads replay assertions, compares warnings and checks PNG headers and counts. It prints JSON after `JOURNEY` and one `BOUNDARY` line per chapter. To inspect a contiguous partial run, omit `--complete`. Alternate starts, independent side trips and mixed runs from multiple revisions are separate tests.

The current reader passed 4,980 checks on the above campaign. Three separate negative tests changed only disposable copies of the run manifest. It rejected a truncated campaign as incomplete, an input mismatch at the second chapter and a first checkpoint whose digest no longer matched. The final quick save’s SHA-256 was `b1d3500ef6bfbec540cd3052f65be57bd864c1109ddeb26c97adfe4ec1a6d6be`.

Reopening the saves in the later reader proves compatibility with those files. Art, controls and balance changes made after the recorded revision have separate checks in the [verification ledger](QA.md). Target GPU frame times, physical controller behaviour and native Windows execution remain separate hardware checks.

---

### Continuing a paid campaign after departure

The following branches use the same settlement as the Low campaign. The extra flights used player controls in headless Godot with normal campaign bills. Colony time includes off-duty shifts. These branches did not capture rendered films or measure frame pacing.

* [Quick turn](../tests/frontier/quick_turn.gd) used one pad. The next tanker arrived 5,136.6 seconds after Flight 03. The operator staged one extra unit of liquid oxygen to cover boil-off. The three legs passed 169 checks.
* [Two towers](../tests/frontier/two_towers.gd) resumed from `transfer_fuel` **before** Flight 03. The operator built a second pad, loaded it and serviced the two pads in succession. This changes the time of the Mars departure relative to the main log above.

| Flight | Pad | Docking time in colony seconds | Result |
|---:|---:|---:|---|
| 01 | 156 | 36,741.4 | Inherited receipt |
| 02 | 156 | 49,640.6 | Inherited receipt |
| 03 | 156 | 63,658.3 | Mars departure |
| 04 | 177 | 63,740.8 | Quick turn and Two towers in 82.5 s |
| 05 | 156 | 69,542.2 | Second delivery after departure |
| 06 | 156 | 74,699.3 | Triple watch in 3 h 04 min 01 s |

Each flight used one new tanker and 24 units each of liquid oxygen and liquid hydrogen. The final load left 55 min 59 s to spare. Quick save and reload retained both pads, six receipts, free play and the Daybreak, Second light and Formation prints. The paired route passed 622 checks across completed legs. One interrupted fifth-flight filling process exited with status 143. The tester resumed from its ordinary Hearth quick save at 65,444.4 seconds without repeating the order. All four later flight sequences ran without using Skip. Two early legs were repeated on the checked-in test. Their decoded quick saves matched the originals outside the two wall-clock fields.

To repeat this branch from a clean checkout, first import the game. Set `journey` to the recorded campaign directory. The commands below reuse one disposable profile between legs. Verify the source checkpoint with the archive audit above before copying it.

```sh
export LF_PROFILE="$(mktemp -d /tmp/lf-two-towers-XXXXXXXX)"
colony="$LF_PROFILE/godot/app_userdata/Lunar Frontier/colonies"
mkdir -p "$colony"
cp "$journey/transfer_fuel/quick.lfc" "$colony/quick.lfc"
for step in start build factory chill pair factory chill delivery factory chill delivery
do
    set --
    if [ "$step" != start ]
    then
        set -- "--$step"
    fi
    tools/lf --headless --single-threaded-scene --audio-driver Dummy --fixed-fps 60 \
        --disable-render-loop -s tests/frontier/two_towers.gd -- --preview "$@" || break
done
```

Use `--supervise` to resume a partially completed `--chill` leg from its Hearth quick save. The script expects the preceding chapter's exact layout, campaign inventory and pad numbers.

## Original game archive

The following records concern the original five-order campaign, before the Expansion 2.0 reset.

### What ran

A player-input replay followed a single settlement through five signed orders and the return to free play. The driver uses the public menus, walks to doors, steers the rover, waits for production and saves through the game's controls. It knows the terrain and can read state to choose inputs. It is a regression test. The [independent player session](QA.md) is separate evidence for discoverability and pacing.

The first completed chain used Low simulation settings with drawing disabled. It combines the original driving build with subsequent improvements to the test driver. Failed approaches were repeated from their preceding quicksave. The audit opened 48 primary saves and verified 2,561 checks in the successful steps. There were no warnings in those logs. The final save contained all five signed receipts, three crew, 45 installations, 16 automated consignments and 32.09 km driven.

| Checkpoint | Orders signed | Specialists | Installations | Distance driven | Tern drops |
|---|---:|---:|---:|---:|---:|
| 01 · Ice run back to the bench | 1 | 0 | 10 | 1.86 km | 0 |
| 03 · Inez begins her watch | 2 | 1 | 20 | 1.91 km | 0 |
| 17 · Nursery | 3 | 2 | 32 | 7.17 km | 7 |
| 23 · Long Shadow | 3 | 2 | 35 | 8.86 km | 7 |
| 31 · Noor arrives | 4 | 3 | 40 | 20.50 km | 9 |
| 44 · Gallery connected | 4 | 3 | 45 | 28.33 km | 15 |
| 47 · Cleared to launch | 4 | 3 | 45 | 32.09 km | 16 |
| 48 · Postflight save | 5 | 3 | 45 | 32.09 km | 16 |

The first run's final player clock read 2 h 40 min 24 s. The settlement clock had advanced 8 h 22 min 23 s including accelerated shifts. Neither measures wall time, player decision time or first-time campaign length.

On a clean checkout of `4fef98f`, another complete run with drawing disabled passed 2,657 checks in one continuous sequence. The audit verified all 48 saves and no warnings. The final colony had three residents, 45 installations, 16 deliveries, 32.07 km driven, five receipts and an active free-play save. This run predates the [worker shutdown change](QA.md#quitting-with-work-still-queued).

A new checkout of `6bfff9e` with the shutdown change passed **2,658 checks in 48 consecutive steps** with drawing disabled. The archive audit found no warnings in the logs. It confirmed three residents, 45 installations, 16 deliveries, 32.09 km driven and five signed orders after the reload. The player clock reached 2 h 41 min 09 s and the settlement clock reached 8 h 24 min 32 s. The later change to two Switchback waypoints affects the test driver only.

### Low graphics from the ramp to orbit

The graphical run used a frozen development snapshot from the scanner work, before the later visor, inventory, cab and shutdown changes. At 1280 × 720 on Low, all 48 stops passed 2,564 checks. The audit opened every primary save, verified the input logs and decoded 56 distinct PNGs. There were no warnings in the accepted logs. The [two interrupted shutdowns](QA.md#quitting-with-work-still-queued) required repeats from the previous verified save.

The final save has five receipts, three residents, 45 installations, 16 Tern deliveries and 32.09 km driven. Its clocks read 2 h 40 min 23 s of play and 8 h 22 min 05 s in the settlement. The driver advanced quiet periods. The [independent route](QA.md#independent-route-from-the-fifth-order-to-mars) used a different settlement and a different approach to production.

| Stage | Selected views from the same settlement |
|---|---|
| First Light | [Earth](../captures/expedition/campaign/low-step-01-earth.jpg) · [Hatch](../captures/expedition/campaign/low-step-01-threshold.jpg) · [First load home](../captures/expedition/campaign/low-step-01-back_at_base.jpg) |
| Cold Cut | [Inez on watch](../captures/expedition/campaign/low-step-04-inez_watch.jpg) · [Loading](../captures/expedition/campaign/low-step-07-turnaround.jpg) · [Freight received](../captures/expedition/campaign/low-step-10-bay_receipt.jpg) · [Two feeds](../captures/expedition/campaign/low-step-11-merge_live.jpg) |
| Switchback | [Approach](../captures/expedition/campaign/low-step-13-ridge_sight.jpg) · [Sam's report](../captures/expedition/campaign/low-step-17-sam_report.jpg) · [Harvest](../captures/expedition/campaign/low-step-19-after_harvest.jpg) |
| Long Shadow | [Reactor](../captures/expedition/campaign/low-step-22-radiators.jpg) · [Optics](../captures/expedition/campaign/low-step-23-optics.jpg) · [Ilmenite](../captures/expedition/campaign/low-step-25-precious.jpg) · [Silica](../captures/expedition/campaign/low-step-28-crystalline.jpg) · [Tracking equipment](../captures/expedition/campaign/low-step-30-tracking.jpg) |
| Final order | [Noor's arrival](../captures/expedition/campaign/low-step-31-flight_lead.jpg) · [Tool row](../captures/expedition/campaign/low-step-33-all_tools.jpg) · [Second ore delivery](../captures/expedition/campaign/low-step-36-receive_ilmenite.jpg) · [Flight hardware](../captures/expedition/campaign/low-step-39-rated_mass.jpg) |
| Departure Terrace | [Stand](../captures/expedition/campaign/low-step-43-rated_dry.jpg) · [Gallery](../captures/expedition/campaign/low-step-44-pressurised.jpg) · [Clearance](../captures/expedition/campaign/low-step-47-ready.jpg) · [Confirmation](../captures/expedition/campaign/low-step-48-commit.jpg) |
| Halcyon | [Liftoff](../captures/expedition/campaign/low-step-48-plume.jpg) · [Dock](../captures/expedition/campaign/low-step-48-dock.jpg) · [Departure](../captures/expedition/campaign/low-step-48-burn.jpg) · [Free play](../captures/expedition/campaign/low-step-48-free_play.jpg) · [Reload](../captures/expedition/campaign/low-step-48-restored.jpg) |

The local `Lunar-Frontier-Low-QA.zip` contains the original images, a route index, the archive audit and checksums. Each image is a frame requested from the game. The software render was never timed as a real-time benchmark.

#### Two later interface checks

These two repeats use the same earned approach saves with newer controls. Their checks are counted separately.

* **Far Spur, 38 checks.** The [stock list](../captures/expedition/campaign/low-current-25-stock.jpg) estimates five more loads for the next order at standard yields. Kestrel [left with eight loads](../captures/expedition/campaign/low-current-25-precious.jpg) weighing 1,008 kg. The ninth was refused.
* **Harbor, 21 checks.** The [visor](../captures/expedition/campaign/low-current-30-field_receipt.jpg) switched from the finished power watch to the cargo order. The factory completed 79 operations and the [hold](../captures/expedition/campaign/low-current-30-tracking.jpg) received exactly 16 items weighing 365 kg.

### Lessons from the drive

* An earlier return from Cold Cut put the furnace under load during the eclipse. The warning stopped the clock at operation 50 of 69. The replay now opens the [remote contactor check](../captures/expedition/campaign/low-furnace-reset.jpg), keeps the two iron and one carbon in the batch, waits for sunlight again and verifies completion before [dispatching Tern](../captures/expedition/campaign/low-recovered-dispatch.jpg). Both the active warning and the protective stop on a reloaded save passed.
* A head-on encounter with Tern blocked a shared section of the return road. The first detour intersected a boulder. The return uses the southern shoulder to avoid that rock. A later graphical run met an outbound truck at the next bend. Tern stopped with **Clear the road** while Kestrel was 6.7 m away. The replay now turns farther south. Repeating from the same mined save with and without drawing passed 24 checks each. Both delivered [all three basalt loads at Harbor](../captures/expedition/campaign/low-current-15-basalt_received.jpg).
* The workshop's third level leaves space for the dry order. A belt shut down too early left that order one load of quarry feed short. The driver now keeps it open through the first shift and restarts it from Hearth for the cold order. Both manifests fit Kestrel separately at 1,018 kg and 864 kg.
* The driver can arrive with a different number of spare frames after a faster trip. The gallery check measures the actual seven-frame expense and verifies consumption of the entire kit.
* On a second replay, the updated rover balanced on an outcrop while leaving the launch stand. The driver passed between the two outcrops and reached the gallery. This chain passed 2,563 checks through 48 primary saves, all five receipts and free play, with 32.05 km driven.
* At the eastern transmission stop the normal walk action ended short of the cab. The driver retraces the route to the steps before attempting to board.

### Repeat the checks

Run from the repository root on Linux after Godot import. The full run is long. Each step creates an isolated profile under the system temporary directory. It reads only the campaign saves copied into that profile. Leave the previous step folders in place to audit a resumed chain.

```sh
python3 tools/campaign.py --through first_watch
python3 tools/campaign.py --quality low
LF_SIZE=1280x720 python3 tools/campaign.py --quality low --gallery
```

The first command covers the opening orders. The second runs the full campaign with drawing disabled. The third renders selected scenes through Vulkan and Xvfb at all 48 stops. The game advances at 60 fixed ticks per simulated second. Frames are drawn on request. Use the [benchmark](BENCHMARK.md) for real-time measurements.

Each successful step prints its folder. Use that path as `STEP` below. A checkpoint with a changed digest or an unexpected step order is rejected.

```sh
python3 tools/campaign.py --after "$STEP"
python3 tools/campaign.py --after "$STEP" --gallery
python3 tools/campaign.py --audit "$STEP" > receipts.jsonl
```

The audit follows the preceding checkpoints and uses the game archive reader directly. It checks elapsed time, shift time, distance and order progression, rejects sandbox and unlimited inventory, and checks the crew, hauler deliveries, signed orders and free play on the final step. It excludes backup and partial files. Each JSON line contains the saved measurements for one step.

For a graphical run, use `python3 tools/campaign.py --audit "$STEP" --gallery > receipts.jsonl` with Pillow installed. This also checks each input log against its recorded result, decodes every requested PNG and reports the number of distinct files. It rejects a missing, ambiguous or blank image and any step that ran without captures. The check uses the labels recorded when each step ran, so adding a later screenshot to the capture list does not invalidate older runs. Visual review is still needed for legibility, motion and framing.
