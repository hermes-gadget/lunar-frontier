# L01 · Departure apron

Place the 26 × 26 m facility on a level surface, facing −Z. Coordinates use Godot local metres, X right, Y up, Z back. Blender +Y maps to Godot −Z. All animation controls are siblings with authored rest pivots. [launch.json](../../assets/launchpad/launch.json) lists every pivot, socket, light target and collision box. Box sizes are full XYZ extents. Apply `rotation_degrees` in local space before positioning. The ramp toe extends 117 mm below grade for a continuous transition onto the slab.

## Approach and spacecraft

* Put the tanker root at `TankerRoot` (0, 1.20, 0), yaw zero, on the four circular pads at (±3.72, 1.20, ±3.72). The open throat below `BellExit` leaves a 1.85 m clear radius above the deflector. `FlameGuide`, `VentNorth` and `VentSouth` identify the splitter and channel mouths. The deck’s solid player volume spans this opening.
* The west-side through track carries a [T01](../industry/README.md) from `RailIn` (−10.8, 1.05, +13) through `RailStation` (−10.8, 1.05, 0) to `RailOut` (−10.8, 1.05, −13). Set the carrier root at Y 0, yaw zero, with cargo matching its `LoadPad` at Y 1.35.
* The east tower’s two 400 mm collars mate at `OxygenPort` (4.20, 6.74, 0) and `HydrogenPort` (4.20, 10.28, 0). Translate `OxygenBoom` or `HydrogenBoom` by −2.40 m on X to connect. Enable `OxygenFlow` or `HydrogenFlow` during the corresponding transfer. Return both booms to their rest origins before ascent.
* The close inspection platform is for preparations. Walk uphill along +X from `StepIn` (−7.91, 0, −10.82) to `StepOut` (−3.91, 0.90, −10.82), then turn toward +Z. `InspectConsole` and `InspectStand` mark the standing positions at the panel and the open view. `InspectEye` faces `TankerAim`. `OperatorPanel` marks the interaction point, `PowerPort` the electrical connection on the east cabinet and `StatusLamp` the caged tower beacon.
* Hide `LaunchFuelGauge` and `LaunchCargoGauge` at zero. At positive values scale local X from 0.001 to 1 by fraction completed. This leaves the ten ticks fixed. The `LaunchReady` and `LaunchHold` lamps are mutually exclusive. Use amber hold for an armed exclusion zone. Toggle `LaunchStatus` and `LaunchFlood` per instance.

## Side loading

[flight.py](flight.py) provides the reference kinematics. The ordered sequence below keeps the moving lift, arm, cargo and hatch clear. Use each translation as an offset from the imported rest transform. Reserve the through route before moving the table, keep the source and destination assigned until transfer and retain a single cargo owner on interruption.

1. Stop the loaded sled at (−10.8, 0, 0). Rotate `LaunchTable` and the sled together about local Y to −π/2. Translate both upward by 3.05 m. `LiftRam1` through `LiftRam7` rise by 1/7 through 7/7 of this travel. The load underside reaches `LiftTop` (−10.8, 4.40, 0).
2. The empty arm rests high with jaws centred. Lower `LaunchRack`, `LaunchReachA`, `LaunchReachB`, `LaunchBeam`, `LaunchJawFront` and `LaunchJawRear` by 0.238 m. The four fingers enter the gaps between pallet and end stops. Take the cargo at the bottom of the stroke, then lift these six parts and the load by 0.238 m. The cargo underside is now at Y 4.638.
3. Open the tanker’s shutter by +1.60 m on Y. Traverse straight along +X. With displacement `s` from 0 through 7.41 m, use `a = min(s, 3.75)` and `b = s − a`. Move `LaunchShuttle` and `LaunchRack` by `a`. Move `LaunchReachA` by `a + b/3`, `LaunchReachB` by `a + 2b/3`, and the beam, both jaws and the load by `s`. Keep yaw −π/2 on the cargo.
4. After crossing `CargoLip`, lower the six moving parts and the load by 0.238 m. Set the load at `Delivery` (−3.39, 4.40, 0), the ship’s cargo mount. Translate `LaunchJawFront` an additional −0.265 m in Z and `LaunchJawRear` +0.265 m to let the fingers pass around the deposited pallet.
5. Raise the empty head by 0.238 m with jaws spread. Retract along X to the original position. Centre the jaws, close the shutter, lower and unturn the empty carrier. Release the through route once aligned. Keep the flight envelope clear of personnel, handling equipment, fuel connections and loose cargo before launch.

# G01 · Observation gallery

The independent bermed gallery has a ramp at −Z and its main window at +Z. Place it on a level bench around 275 m from the pad. Align its local +Z with the tanker and check the view on the actual terrain. The shell, both side berms and approach occupy X ±6.487 and Z −7.020 to +5.464, including a 127 mm ramp toe below grade. The roof reaches Y 4.320. [gallery.json](../../assets/launchpad/gallery.json) supplies the bounds, box collisions, light proposals, moving-door offsets and interaction points.

## Entering the gallery

* Walk from `StepIn` (0, 0, −6.960) to `StepOut` (0, 0.640, −3.960) along +Z. Assign the ramp and both side rails their recorded rotation of −12.042575° about X. The 1.894 m ramp, lock and room share one uninterrupted deck at the landing.
* `OuterEntry` is at Z −3.600, `LockCentre` at −2.220 and `InnerEntry` at −0.840. The rounded apertures are 1.812 m wide by 2.309 m high. The central 1.6 m strip clears a standing 2.19 m box from the landing through the lock into the room. `GallerySpawn` (0, 0.640, +0.125) and `ScopeStand` (0, 0.640, +2.793) are safe standing points with both doors shut.
* For either `GalleryOuter` or `GalleryInner`, move `Left` by −0.974 m on X and `Right` by +0.974 m. A box with `driver` follows the change in that mesh’s position from rest. Display the corresponding `Signal` only after equalisation. The `Outside` and `Inside` suffixes mark the physical control on either side of each door. There is a control for each direction inside the lock.
* Keep one gate sealed. Close the active gate only when the whole player capsule and any companions clear its sweep. Equalise to the destination before opening the next gate. The outside zone ends at Z −3.727, the lock interior spans −3.460 through −0.982 and the cabin starts at −0.698. Preserve the occupied side’s atmosphere across each threshold. A player in the sealed lock uses the lock’s current pressure. Only pressure volumes apply these thresholds, never bare world Z.
* `access.room_bounds` has side limits ±4.364, ceiling Y 3.518 and front stop Z +4.544. The pressure lock has side limits ±1.250 and ceiling Y 3.113. Lights hang to Y 3.391 in the cabin and 2.996 in the lock. Use every wall, beam, roof, sill, glass, furnishing and cabinet proxy in `godot_collision_boxes`. These solids limit walking inside the coarse pressure volumes.

## Sight lines and controls

* `OperatorPanel` is the range finder. `ScopeEye` (0, 2.292, 3.177) looks toward `ScopeAim` (0, 2.503, 13.177) through the physical bore. Aim at the tanker’s actual position when the two sites differ in elevation. The centre pane spans |X| ≤ 1.83 and Y 1.486–3.418 at Z 4.640. The `GalleryGlass` mesh has one low-alpha surface per opening. Keep `GalleryOptic` visible in the room. Hide the barrel during a tracking shot if necessary to follow a rising target.
* `SeatSight` and `SeatRelay` are at (−2.735, 1.106, 3.027) and (+2.735, 1.106, 3.027), facing +Z. `ApproachSight` and `ApproachRelay` are on the inboard aisle. `EyeSight` and `EyeRelay` have Y 1.910. `WorkSight` and `WorkRelay` are on the controls, 0.501 m forward and 0.454 m above the cushion. The clear opening between the desk supports accommodates seated legs.
* On the rear bulkhead turn toward `CutoffPanel` from `CutoffStand`. Rotate `CutoffGuard` around X from 0 to −1.72 radians, then translate `CutoffButton` −0.033 m in Z. Restore the button before lowering the guard. `CutoffLight` marks an active hold. The flight path print is static art. Any launch interlock logic stays in the simulation.
* `PowerPort` is left of the ramp and `StatusLamp` is at the roof beacon. `GalleryLight` and `GalleryGuide` are the corresponding luminous strips inside the cabin and the lock. Add lights at `CabinLightL`, `CabinLightR`, `LockLight`, `Instrument-1` and `Instrument1`. Each entry in `lights` records a local position, aim, sRGB colour, starting energy and radius.

## Rebuild

Run from the project root with Blender 4.5 LTS and Python 3 with NumPy. The source builds original geometry and material maps using the shared workshop tools in the sibling art folders.

```sh
export OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/launchpad/site_build.py -- --study --asset launch
python3 -B art/launchpad/verify.py --study --asset launch
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/launchpad/proof.py -- --study --shot launch site plan lift claw reach approach desk inspect
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/launchpad/site_build.py -- --study --asset gallery
python3 -B art/launchpad/verify.py --study --asset gallery
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/launchpad/proof.py -- --study --shot gallery glazing gallery_door gallery_lock inside inside_rear gallery_hold gallery_lift gallery_sight scope
```

`--study` places Blender masters, GLBs and JSON in the temporary `lf-art/launchpad` folder. Omit the flag for the project files. Proof images always go in the temporary folder. Use `--tanker /path/to/tanker.glb` to stage the tanker, `--idle` to extinguish the operating lights and `--shot handoff` to check the open hatch. Other views include `launch_rear`, `under` and `couple`.

Run the gallery views after building L01. They include a copy of the facility 275 m downrange. `gallery_flight`, `gallery_stores`, `gallery_console`, `gallery_view`, `gallery_seat` and `gallery_relay` inspect the room from additional positions. `gallery_pose` and `gallery_keys` append the original crew armature and sample its seated action in memory.

The verifier reads the actual exported vertex and UV buffers and checks the T01 carrier, all assembly sockets, the complete axial strokes, closed and open finger clearances, the reserved hatch space, the empty ascent envelope and walking clearances. With `--tanker /path/to/tanker.glb` it also checks the actual spacecraft mating planes. G01 checks cover the separate door cycles, an occupied lock, the ramp-to-deck seam, the guard, station positions and the optical and seated views. Use `--crew assets/crew/traverse.glb` to skin 13 phases of the seated pose and compare the actual hand, back and knee envelopes with the two work stations. Simulation state, reservations, pressurisation and engine lighting require separate runtime tests.
