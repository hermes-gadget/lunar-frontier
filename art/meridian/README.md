# O11 · Meridian

A two-axis optical power receiver serves a post in deep shadow. Six copper collector pairs divide the dark converter mosaic. The small baffled camera rides on the front of the head. On the reverse, twelve banks of fins and their paired heat pipes converge on a central cold manifold. There is no drawn beam or atmospheric scattering.

The premise draws on studies of tuning orbital power transmission to lunar surface clients and supplying several sites from orbit. [NASA Langley, 2024](https://ntrs.nasa.gov/citations/20240011267) [NASA Glenn, 2025](https://ntrs.nasa.gov/citations/20250009526) Both machines, their operating limits and the in-game performance are fictional. The geometry, paint, letterforms and coating maps are original.

## Ground installation

The [receiver GLB](../../assets/meridian/receiver.glb) and [editable master](receiver.blend) share a ground-centred datum. Godot uses metres with Y up and controls facing −Z. In Blender, Z is up and the controls face +Y. Reserve 6 × 6 m at grade and 7.25 m in height. The stationary switchboard extends to Z −2.8845. Keep the straight approach clear in front of it.

| Socket | Godot XYZ | Use |
|---|---|---|
| PowerPort | (−1.1, 1.05, −2.83) | Power lead toward −Z |
| DataPort | (+1.1, 1.05, −2.83) | Data lead toward −Z |
| OperatorPanel | (0, 1.311, −2.749) | Fixed control bank |
| OperatorStand | (0, 0, −3.701) | Exterior approach, looking along +Z |
| HeadCentre | (0, 4.78, 0) | Tracking and visibility reference |
| Sightline | (0, 0, −0.146) relative to Elevation | Moving face centre |
| GuideCamera | (−1.238, 1.071, −0.501) relative to Elevation | Moving camera lens |

The [manifest](../../assets/meridian/receiver.json) includes all anchors, node hierarchy, SHA-256, surface counts, seven physical shapes and continuous sweep bounds. The upper cylinder covers the entire moving volume including the fork. The largest measured turning radius is 2.848 m. Across all permitted elevations the highest surface reaches Y 6.953 and the bottom of the tilting head stays above Y 2.601. The underside of the yaw bearing runs at Y 1.966. Keep the console outside the turntable when modifying the pedestal.

### Runtime

[receiver.gd](../../scripts/structures/receiver.gd) extends Node3D. Its factory builds the model and an optional layer 1 StaticBody3D. Assign structure metadata to the returned root. The preview disables physics and local lights. `socket(key)` returns a world coordinate after parenting.

```gdscript
const Receiver := preload("res://scripts/structures/receiver.gd")

var post := Receiver.make(true, quality) as Receiver
add_child(post)
post.global_transform = placement
var local_ray := post.global_basis.inverse() * direction_to_relay
post.set_link(local_ray, Receiver.ACTIVE, shade, delta)
```

The simulation supplies the target direction, state, shade and simulation step. The script is passive between calls. A zero step snaps to the supplied attitude on placement or reload. A positive step limits yaw to 34 degrees/s and pitch to 20 degrees/s. At zenith the controller preserves its last yaw. A missing direction holds the previous attitude. The optical normal points along local −Z before the elevation rotation.

| Simulation value | Physical display |
|---|---|
| UNAVAILABLE (0) | WAIT, one red bar |
| ACQUIRING (1) | SEEK, two amber bars |
| ACTIVE (2) | LINK, three aqua bars after alignment |

Mechanical stops are 15° and 90° in elevation with unlimited yaw. A target below the lower stop or an invalid direction displays WAIT. While slewing toward an active target the indicator stays at SEEK until angular error is within 0.75°. These are visual interlocks. Power generation, time, saved state and terrain visibility belong to the simulation.

Shade runs from 0 in direct sun to 1 in deep shadow. `set_quality(level)` changes lamp cost at runtime. Level 0 uses self-lit markers only. Level 1 adds a warm downlight inside the console visor. Higher levels add a second light above the rear service stand. Both projected lights fade with distance and cast no extra shadow maps. Shared materials remain immutable across instances.

## Orbital utility

The [telescope mesh](../../assets/meridian/relay.glb) is a separate rigid bus and three movable assemblies. Use [relay.blend](relay.blend) for editing. It spans 43.602 m with about 255.266 m² of modelled active solar tiles. The isolated GLB uses flat material factors and geometric tile seams for distant viewing. Its [manifest](../../assets/meridian/relay.json) contains the joint origins and swept bounds.

Face the bus’s local −Z toward the ground observer. The central `Steering` joint aims its `TransmitOptic` child with local yaw and pitch up to 22° each way. Apply the absolute Y rotation then the local X rotation. Both `PortWing` and `StarboardWing` rotate about +X through a full turn. Given a Sun direction in the unrolled bus frame, use `atan2(sun.y, -sun.z)` for both X rotations. Hold the last roll if the Sun lies along the spar.

## Rebuild and verification

Run at the project root with Blender 4.5 LTS, Python with NumPy and Godot 4.8. The generator shares the local industrial geometry and PBR helpers. Keep the host lock around each intensive job.

```sh
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/meridian/build.py -- --study
python3 -B art/meridian/verify.py --study
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/meridian/proof.py -- --study --shot hero dark cells panel yoke vertical thermal_rear
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/meridian/proof.py -- --study --shot orbit scope bus orbital_rear
flock /tmp/lf-heavy.lock python3 -B tests/meridian/check.py --study --plates
```

`--study` uses the temporary `lf-art/meridian` directory. Omit it to use or regenerate the project files. Cycles proof views load the GLB by default. `--master` uses the editable master. Both render only into temporary storage. The Godot checker creates a disposable project and isolated home, XDG and import directories. Omit `--plates` to run only the headless checks. Optional plates use a private Xvfb display with the compatibility renderer.

The mesh checks evaluate coordinate extrema through continuous rotations and minimum clearance using conservative triangle bounds. They subdivide fixed faces spanning multiple collision shapes, verify socket approach envelopes and check the exported pivots, directions and hierarchy. Godot checks the same solid dimensions, rotated docking points, a standing capsule, interaction rays, steering through zenith, acquisition, operating indicators and quality changes. These tests do not simulate orbital visibility or the colony’s power budget.
