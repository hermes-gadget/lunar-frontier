# Survey and freight

A survey is evidence of travel, not a list of unlocked destinations. The Kestrel records every two metres. A break in the track, a rescue or a position jump of more than 32 m ends the current leg. The rolling log retains at least 32 km. Each accepted route also has a compact copy of the supporting trip so it survives eviction from the log.

The [route solver](../scripts/routes/survey.gd) can place the two depots after the first trip. It searches for the most recent complete crossing in either direction. Each stop has a capture distance of 30 m, limited to 34% of the stop separation on short legs. Selecting a start restricts the search to later trips in that direction. The berth sits 5.8 m in front of Harbor. Allow room along the face for the eight-wheel carrier to draw alongside and extend a tray.

## From wheel tracks to a road

* Retain the stops, remove parking manoeuvres and condense the rest into editable pins. The first reduction can land on the wrong side of a boulder or introduce a sharp kink. The automatic proposal can retry different pin densities against the **same** driving evidence. Explicit edits retain their positions.
* Construct tangent arcs using the wheelbase and steering limit. Check the swept body, corner swing and jack clearances against projected hulls of the original rocks. The road may move slightly within its surveyed corridor to miss a rock. A player structure blocks the road until moved or a correction is requested. Check the result against both directions of the survey, including points between pins.
* Sample eight contact positions at intervals below one metre. Fit a support plane. Reject excessive grade, bank, steep loading pads and unsupported routes. At crests, corners and stops limit speed for available traction under 1.62 m/s². The same profile provides wheel travel, steering and pose for visual playback. The autonomous timetable is a kinematic model. The Kestrel itself is a physically simulated body.

## Seeing the turn before you sign

The amber approach warning during placement is advisory. The two sides test the parked jack width (2.90 m per side) and the first 10.65 m of the straight truck path at intervals under 0.84 m. The swept front brings the indicated reach to 15.02 m. Rotating the blueprint changes the stop itself. Buildings, in-ground rocks and other conveyors all enter the clearance check. The projection does not reserve land or commit a vehicle.

The editor plots the two sides of an error. The cross is the first rejected position. A short dashed yellow line joins a corridor failure to the closest corresponding point on the other trace. The minimum allowance is 12 m, tapering up towards the stops. A failed or stale preview cannot be dispatched. Local scales show 52 or 126 m vertically. The slope wash is a four-metre terrain sample. The final eight-wheel test is directional and also checks both approaches.

### Leaving a survey unfinished

Each A04 can keep one draft, up to the fleet limit of 32. Saving a draft replaces the previous one at that exchange. It holds two immutable endpoints, the edited XZ handles and a separate copy of Kestrel's original evidence. No timetable, clearance, kit or loading reservation is transferred to a draft. Resuming a draft checks the two loading addresses and reruns the full fit. A signed route, or reclaiming a stop, retires any drafts using those berths.

## A two-way schedule

The home stop is the through lane of A04. Its centre runs 1.2 m left of the origin in local coordinates. At Harbor the loading face runs across the building, parallel to the rail. Look down the lane when choosing a site. If parking at the mine involved a tight turn, the surveyor can refit the approach inside the final 58 m. Every candidate still has to pass the original evidence and wheel clearance tests. The cyan grade trace uses the actual surveyed heights.

A drive kit supplies one bidirectional Tern. Each leg runs empty, picks any free product or accepts a single named product. At least one leg must be loaded. Select a minimum of one, three, six or nine units. It still picks up additional available cargo until all nine positions are full. An incoming pallet reserves space in the destination. A crane holds the load on power failure, a full stop keeps the remaining cargo on the truck, and a workshop keeps its claim on unfinished stock.

A complete road holds a traffic signal while a Tern is travelling. Crossing roads take turns in departure order. Parallel routes can travel together. Kestrel or the engineer can interrupt a departure by blocking the lane. Power leads are trenched where the lane crosses the ground run. On retirement the kit and any remaining cargo stay at the truck's last position.

The route budget includes rolling resistance, continuous auxiliaries and the height climbed under lunar gravity. At most 32% of downhill work is returned. The schedule reserves charge for both legs and 0.12 kWh of margin. A 4.8 kWh truck can recharge at either exchange at 1.35, 4.8 or 9.6 kW with 92% efficiency. The standard Harbor dock has no charger. It transfers one pallet in 9.5 seconds at 680 W. The A04 hoist takes 6.5 seconds at 1.95 kW. A high charging ceiling can shed the very loading stop the Tern needs.

## Reproduction

Run the following from the project root after import.

```sh
tools/check.sh routes/history routes/survey routes/region routes/crossing routes/dispatch visual/tern visual/roadboard
tools/lf --headless --fixed-fps 60 --single-threaded-scene -s tests/routes/crossing.gd -- --regional
```

The regional test supplies guidance checkpoints to an automatic driver. It cannot move the vehicle between the start and finish. The solver only sees the actual crossing and recorded driving evidence. These checkpoints are excluded from game code. The first fixture between Landing Bench and Cold Cut adds depots rotated to meet the road. The regional sweep measures corridors without depots. These checks do not cover building or dispatching a fleet through the player interface.

| Survey corridor | Recorded Kestrel drive | Tern distance | Predicted one-way time |
|---|---:|---:|---:|
| Landing Bench to Cold Cut | 158.4 s | 908.6 m | 142.1 s |
| Landing Bench to Switchback Pass | 313.2 s | 1,478.4 m | 249.6 s |
| Cold Cut to Switchback Pass | 138.4 s | 696.0 m | 117.3 s |
| Landing Bench to Glass Flats | 424.9 s | 2,190.9 m | 340.7 s |
| Landing Bench to Far Spur | 512.3 s | 2,768.8 m | 419.4 s |
| Landing Bench to Departure Terrace | 322.4 s | 1,633.1 m | 255.3 s |
| Landing Bench to Kiln Quarry | 21.8 s | 77.8 m | 18.1 s |
| Landing Bench to Sun Saddle | 27.5 s | 112.8 m | 21.1 s |

Values are from the specified simulation fixtures, not wall-clock performance measurements. Exact lengths vary with stop positions.


## Crossing the service lane

The S13 reserves a 48 × 4 m construction pad. Route clearance uses separate pier envelopes and the raised section. A straight road can pass below the centre. Keep stops and jack positions outside the rack. When grading changes under a live road, the path is fitted again and traffic positions keep their progress in both directions. See the [rig, physical test and reference drawings](../art/overpass/README.md).


## Finding a first path

Place a marker on the regional map. The computer estimates a drive in short steps across the live terrain, with six precomputed distance fields to guide the search around major basins. It checks ground steepness, footprints and clasts. It can suggest a place to stop short of an occupied site. The vehicle still needs space to turn and brake. Follow the visor marks, adjust for nearby hazards and recheck the route after construction. The course has no authority to record wheel tracks or sign a Tern service.

On the campaign drive from Switchback to Far Spur, the route estimate was 3.65 km and 2.1 kWh. The odometer advanced about 3.66 km and Kestrel used 1.73 kWh. On the separate return to Landing Bench, the deck carried 1,008 kg. Consumption was about 2.21 kWh including the turn and the final approach to the workshop. Treat these as examples, since terrain, line, load, driving and reserve use all matter.
