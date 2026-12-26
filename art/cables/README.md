# Field contact irons

At each installation, a steel and graphite receiver seats in the authored power port. A keyed rail carries each branch on a separate swivel. Every moving barrel has a ceramic shield, a corrugated elastomer boot, a locking ring and four recessed views of the same breaker. The bulkier transmission saddle has split cheek plates, visible copper returns and two through-pins. The T12 feeder remains a ground cable. A long, nearly vertical drop takes its load below the insulator.

## Sources

The five parts in [fittings.blend](fittings.blend) are arranged left to right for inspection. Each object has its own pivot and ordinary editable material slots. Parts use Blender metres, +Y out of the panel and +Z up. The runtime model [fittings.glb](../../assets/cables/fittings.glb) shares the same pivots in Godot metres, −Z out and +Y up. The branch rail and load-bearing collars belong to this kit. No part of the installation or vehicle model is replaced.

| Part | Function |
| --- | --- |
| Receiver | Seats on the original low-voltage contact |
| Saddle | Seats on the original T12 left or right feeder contact |
| Bridge | One 212 mm section of copper and insulated rail |
| Heel | Fixed carrier for one spherical gland |
| Boot | Rotating strain relief with a 231 mm throw to the start of the cable |

[hardware.py](hardware.py) draws the components with the original [lander tools](../lander/tooling.py). [build.py](build.py) keeps the editable master and exports a copy with a single surface on each part. The mesh carries a per-corner linear pigment, metric surface coordinates and a second UV pair. The latter holds metalness and one eighth of the sum of roughness and a status code. [fittings.json](../../assets/cables/fittings.json) records these channels, local bounds, triangle counts and the GLB digest. The shader adds directional tracer cords and surface weave with a pixel-scale cutoff.

From the project root, run the two commands in order. Blender and the Godot importer share the graphics lock on this workstation.

```sh
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/cables/build.py
flock /tmp/lf-heavy.lock godot --headless --import
```

## Mechanics

[PowerLead](../../scripts/structures/lead.gd) still reports the original two global contacts. FieldWorks groups physical sockets before seating any branch. The order on each rail follows the outgoing bearing, with the wire ID breaking ties. Each rail shares one fixed receiver. The service reel can add one temporary branch on either end without shifting its permanent neighbours. While attached, the plug follows the rover through deck movement. SurfaceServices still owns connection, retraction and the driving interlocks.

The ground carrier pivot is 167 mm out from the contact. The T12 saddle uses 271 mm and a 1.29 scale factor on the downstream carriers, pitch and jacket diameter. The two high anchors remain at local (±1.893, 6.291, 0) m. Low contacts on the same tower remain on the field panel. On S13 the cable uses the real input panel at (−22.913, 0.746, −1.835) m. Its shoulder path accounts for the intake legs and cabinet. A pair of directly facing, unbranched service panels within 1.4 m uses a short suspended jumper with the receivers recessed along their studs. The radial seal and jacket diameter stay fixed. A rearward run rounds the equipment edge in a separate shoulder lane before meeting the long ground reach. At exactly the back of a cabinet, both the fan sort and the swivel take their bearings from the receiver centre.

[PowerRoute](../../scripts/structures/power_route.gd) guides both end tangents and samples the regional surface. The nominal ground embed is 5 mm. A new foundation revision prompts a check of the ground samples. Only affected runs are rebuilt. [PowerBed](../../scripts/structures/power_bed.gd) uses metre buckets to seat one jacket across the other at local crossings. Each layer accounts for any existing support under it, with longer approach ramps for stacked crossings. It keeps the actual stud positions and protected road trenches fixed. The Tern stake planner follows bends in the ground path. The mesh is for presentation and adds no collision, power loss, reel length limit or save data. Clearance is sampled geometry. Dense arbitrary cable piles remain a visual approximation.

## Reading the breaker

| Condition | Contact window | Locking collar |
| --- | --- | --- |
| Live | Continuous aqua bridge | One illuminated band |
| Open | Raised amber blade with separated pads | Two illuminated bands |
| Closed with no local supply | Dark window and passive metal bridge | Unlit grey band |

The live indication means supply is available on that wire's own bus. It includes charged batteries, standby sources and the rover when supplying power. It carries no claim of current direction. StationPower.conducts handles both a manually opened breaker and an open T12 isolator. Only the affected high contacts open when a tower is isolated. Changing breaker state swaps indicator values without rebuilding any mesh.

The main lead is one surface with an inset core beneath each visible fitting. The shared socket and boot each use one near surface. They cull at 17, 23, 32 or 42 m for Low through Ultra, with a 1.74 multiplier for the larger transmission equipment. The cable and both locking collars remain. Tube cross sections use 8, 10, 12 or 16 sides. No dynamic light, reflection probe or additional viewport is added.

## Verification

```sh
tools/lf --headless --fixed-fps 60 --single-threaded-scene --disable-render-loop -s tests/cables/geometry.gd
tools/lf --headless --fixed-fps 60 --single-threaded-scene --disable-render-loop -s tests/cables/clearance.gd
tools/lf --headless --fixed-fps 60 --single-threaded-scene --disable-render-loop -s tests/cables/fan.gd
LF_TRIAL=tests/cables/views.gd tools/replay.sh /tmp/lf-cable-proof --quality=low --select=paired,knife,local,cold,s13,wide,depot,sidecar,parked,service,jumper
```

The fixture uses actual hardware and the Departure Terrace. The three headless tests check the imported switch features, changes in local supply, automatic battery pickup, shared sockets, an active Kestrel undergoing a compound lift, branch edits, a real traffic corridor, ascending and descending slopes, crossing support, radial detail changes and new foundations. The fan test includes an eight-way socket, a seven-layer crossing and 72 vehicle headings on a slope. The paired and knife views hold camera and light fixed across a breaker operation.

For a restored yard, use [campaign.gd](../../tests/cables/campaign.gd) only on a disposable copy of a saved profile with `lf-replay-` in its path. The camera chooses real installed fixtures by degree and proximity. The headless version decodes the generated tube vertices to verify both mouths and check pairwise jacket clearance. In a graphical run, select saddle, tower, bearing, bundle, short, station, route, tee or service as available.
