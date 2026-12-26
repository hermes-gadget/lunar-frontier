# Survey and freight

A survey is evidence of travel, not a list of unlocked destinations. The Kestrel records every two metres. A break in the track, a rescue or a position jump of more than 32 m ends the current leg. The rolling log retains at least 32 km. Each accepted route also has a compact copy of the supporting trip so it survives eviction from the log.

The [route solver](../scripts/routes/survey.gd) can place the two depots after the first trip. It searches for the most recent complete crossing in either direction. Each stop has a capture distance of 30 m, limited to 34% of the stop separation on short legs. Selecting a start restricts the search to later trips in that direction. The berth sits 5.8 m in front of Harbor. Allow room along the face for the eight-wheel carrier to draw alongside and extend a tray.

## From wheel tracks to a road

* Retain the stops, remove parking manoeuvres and condense the rest into editable pins. The first reduction can land on the wrong side of a boulder or introduce a sharp kink. The automatic proposal can retry different pin densities against the **same** driving evidence. Explicit edits retain their positions.
* Construct tangent arcs using the wheelbase and steering limit. Check the swept body, corner swing and jack clearances against projected hulls of the original rocks. The road may move slightly within its surveyed corridor to miss a rock. A player structure blocks the road until moved or a correction is requested. Check the result against both directions of the survey, including points between pins.
* Sample eight contact positions at intervals below one metre. Fit a support plane. Reject excessive grade, bank, steep loading pads and unsupported routes. At crests, corners and stops limit speed for available traction under 1.62 m/s². The same profile provides wheel travel, steering and pose for visual playback. The autonomous timetable is a kinematic model. The Kestrel itself is a physically simulated body.

## Reproduction

Run the following from the project root after import.

```sh
tools/check.sh routes/history routes/survey routes/region routes/crossing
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
