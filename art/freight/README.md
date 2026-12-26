# P09 cryoplant and A04 road exchange

Both machines sit on a level foundation at ground centre. All coordinates here are in metres in Godot local XYZ with Y up. Blender +Y becomes Godot −Z. The masters contain the editable geometry, pivots and original PBR maps. The [runtime manifests](../../assets/freight) give the exact mesh and marker origins, animation axes, operating states and static collision boxes with full sizes.

Each operating mesh is visible in the GLB for inspection. Initialise their visibility when loading a machine. Use a local material override for warning or fault colours. Each machine has an `OperatorPanel` interaction datum, a `PowerPort` connector and a `StatusLamp` marker for an optional light.

## P09 · cold.glb

The 5 × 4 m cryoplant rises to 5.389 m at the swept radiators. Face the two-stage cold head toward the operator at −Z. A standard [T01 carrier](../industry/README.md) travels along +X at yaw −π/2 from `RailLeft` (−2.5, 1.05, 0) through `RailStation` (0, 1.05, 0) to `RailRight` (2.5, 1.05, 0). Stop its ground root at the machine origin. Cargo attaches at `LoadPad` (0, 1.35, 0).

* Turn `ColdImpeller` about local Z at +2.13 rad/s and `ColdBooster` at −2.87 rad/s while cooling. Keep the two meshes at their imported pivots. `ColdStage` and `ReturnStage` locate the optional light spills.
* `ColdStatus` carries the caged beacon and operating bars. `ColdPulse` lights the expansion stages during a cycle.
* Show just the product in service. `ColdOxygen` lights the green LOX neck and service indicator on the left. `ColdHydrogen` lights the violet LH2 hardware on the right. `OxygenValve` and `HydrogenValve` locate the two couplings. Match the outgoing [dewar](../cargo/README.md) band to the service colour, sRGB `#269376` or `#8450B9` respectively.

## A04 · dispatch.glb

The 9 × 12 m exchange has a straight road on the west side and a parallel rail on the east. Both flow from +Z to −Z at yaw 0. Keep 7.317 m of headroom for the gantry. Treat the hardstanding and painted marks as decoration over the level driving plane at Y = 0. Maintain a clear straight road beyond both portals. The operator console faces outward on the west edge.

| Marker | Location | Purpose |
| --- | --- | --- |
| `TruckApproach` → `TruckDock` → `TruckExit` | X −1.2, Y 0, Z +10 → 0 → −10 | Drive forward on this line. `RoverDock` coincides with `TruckDock`. |
| `RailIn` → `RailStation` → `RailOut` | X 3.48, Y 1.05, Z +6 → −4.48 → −6 | Stop the parallel sled with its root at (3.48, 0, −4.48). |
| `LoadPad` | (3.48, 1.35, −4.48) | Pallet underside on the stopped sled. |
| `TransitBase` | (3.48, 4.22, −4.48) | Spreader at rest and lateral travel height. |
| `RoverCargo` | (−1.2, 1.229, +1.78) | S6 cargo underside after removing both sample cases. |
| `TruckCargo01` … `TruckCargo09` | X 1.619 / 2.492 / 3.365, Y 2.065, Z −1.032 / +0.367 / +1.766 | H8 cargo underside at full starboard presentation. Each row has three positions in ascending X. |

### One stop for unloading and loading

1. Reserve the road, pickup station and free receiving slot. Admit a vehicle with `DispatchGuide` lit. Stop on the chassis datum with wheels straight. Switch from cyan `DispatchGuide` to amber `DispatchActive`, hold both vehicles stationary and reserve the transfer envelope. `DispatchStatus` controls the beacon and service bars.
2. Present one H8 bay to starboard (+X) using [the truck’s own rig](../hauler/README.md), `set_transfer(bay, 1, +1)` with a zero-based bay. During deployment keep the through line clear of other sleds across Z −2.5 through +3.3. The active table extends 3.692 m. Its 0.268 m lift occurs during the slide. At full presentation the lift returns to zero. Use `slot_transform(index)` for the pallet. Hide the matching sealed pod and manifest whenever a standard pallet replaces it. On the S6, hide `SampleCase_0` and `SampleCase_1` and use its `CargoAnchor`.
3. Traverse above the source at Y 4.22, descend straight down, close both jaws and pick up a single pallet. Raise to Y 4.22 before changing X or Z. Traverse above the reserved destination and lower straight down. Open the jaws, detach the load, and lift the empty spreader to travel height. One cargo object follows the current owner throughout. A parked or interrupted transfer must retain the reservation and ownership until settled.
4. Reverse source and destination to load from the same apron. Retract the table and stow its jacks before admitting through traffic or releasing the vehicle. A loaded sled must never pass under an extended H8 table. Keep a clear approach to the west console and the S6 port boarding step.

### Gantry transforms

[rig.py](rig.py) implements the motion in apron-local metres. Save the six sibling mesh rest transforms. Let `p` be the current pallet underside even for an empty pickup, `d = p − TransitBase`, and `g` the closure from 0 open to 1 closed. Calculate offsets afresh each frame.

| Mesh | Translation added to its rest origin | Local scale |
| --- | --- | --- |
| `DispatchBridge` | (0, 0, d.z) | Unit |
| `DispatchHoist` | (d.x, 0, d.z) | Unit |
| `DispatchLines` | (d.x, 0, d.z) | Y = (5.821 − p.y − 1.295) / 0.306 |
| `DispatchSpreader` | d | Unit |
| `DispatchFront` | d + (0, 0, 0.005 × g) | Unit |
| `DispatchRear` | d − (0, 0, 0.005 × g) | Unit |

The cable pivot stays at the trolley. Its Y scale ranges from 1 to 10.77451. The three lower meshes share `TransitBase` as their original origin. Set the pallet root directly to `p` with yaw 0 while carried. The opening fits a standard 0.742 × 1.025 × 1.066 m pallet. Reserve the moving gantry volume and the presented table separately from the static boxes.

## Rebuild and verify

Run from the repository root using Blender 4.5 LTS and Python 3 with NumPy.

```sh
export OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/freight/works.py -- --study
python3 -B art/freight/verify.py --study
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/freight/proof.py -- --study --shot cold intake cold_rear dispatch truck rover station bay
```

`--study` uses the temporary `lf-art/freight` folder. Omit that flag for the project masters, GLBs and JSON. Use `--asset cold` or `--asset dispatch` for a partial build or check. The CPU Cycles proofs always write to the temporary folder. They use the industry, cargo, hauler and rover masters in memory. Other views include `cold_side`, `entry`, `spreader`, `pickup`, `rover_arm` and `booth`. Add `--gas oxygen` for the green service or `--idle` to extinguish the operating strips.

The verifier measures the exported meshes and the published T01, Tern H8 and Kestrel S6 GLBs. It checks the rail and road clearance, a full revolution of both cold-stage wheels, crane cable geometry, each pickup shaft, the spreads of the jaws, and the vehicle presentation end stops. These are geometry tests. Runtime traffic reservations, collision response and motion still require a Godot test.
