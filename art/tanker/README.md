# Harrier 01 and Halcyon

Harrier is the surface-built tanker. Its shorter oxygen tank leaves room for the rangefinder and antenna. The taller hydrogen tank sits above the service bay. Halcyon is the occupied transfer ship. Its crew can watch the rendezvous from a hooded observation window in the port habitation module.

Editable sources **harrier.blend** and **halcyon.blend** contain packed textures and separate collections for each assembly. The self-contained GLBs and their same-name JSON files live under **assets/tanker/**. Blender +Z is up and +Y forward. Coordinates below are in Godot metres, +Y up, −Z forward.

## Runtime convention

The JSON records the named assembly groups, pivots, face normals, gauges, camera positions and drive limits. Mesh nodes are siblings with identity rotations. A socket is real hardware whose origin is the contact point. Translate from **position_local_m** by the current fraction of **drive.travel_m**. For rotation, multiply **drive.end_deg** by the fraction and convert to radians. Use an absolute fraction in [0,1] each frame.

The files show all hardware and luminous inserts for inspection. Set visibility from the assembly state and then gate its moving lights, gauge bands and hot components. Read the exact node arrays under **stages**. Several stages contain small secondary meshes. Most fixed steelwork is batched by stage.

## Harrier 01

File **tanker.glb**. Root on the ground at the centre of the four landing shoes. Reserve 12 × 12 m. Actual lateral bounds are ±4.32 m and stowed height is 14.38 m. Parent to L01 at TankerRoot with no yaw. The launch deck raises the ship 1.20 m in pad coordinates.

| Stage | Contribution | Independently controlled bodies |
|---|---|---|
| Keel | Frame, feet, service trunk, insertion bay, empty display | CargoShutter, LandingLights |
| Engine | Nozzle, thrust frame and two exchanger banks | EngineVane01 through EngineVane06, EngineHot |
| OxygenTank | First tank, lower starboard store | Oxygen01 through Oxygen08 |
| HydrogenTank | Second tank, tall port store | Hydrogen01 through Hydrogen08 |
| Adapter | Capture mechanism and nose sight | CaptureRing, CaptureLights |
| Guidance | Sensor bench, antenna and four attitude-control pods | GuidanceLights |
| Transfer | Aft twin pumps and guarded delivery lines | Entire stage |

The six deliveries bolt onto the same frame. Each reagent has eight bands. Light band *n* when at least 3 × *n* units have arrived, giving a full scale of 24 units. Keep the band dark without its tank.

| Datum | Local position in metres | Use |
|---|---|---|
| FootLF, FootRF | (±3.72, 0, −3.72) | Left is −X, right is +X |
| FootLR, FootRR | (±3.72, 0, +3.72) | Four shoes, 1.20 m diameter |
| BellExit | (0, 0.84, 0) | Plume points down −Y |
| CargoLip | (−4.20, 3.20, 0) | Entrance faces −X |
| LoadPad | (−3.39, 3.20, 0) | T01 base. Apply yaw −π/2 to the incoming payload |
| OxygenPort | (+4.20, 5.54, 0) | Mating face, 0.40 m diameter, +X |
| HydrogenPort | (+4.20, 9.08, 0) | Same diameter and outward normal |
| CaptureRing | (0, 14.38, 0) | Extends +Y 0.22 to reach contact at 14.60 m |
| JetLF, JetLR | (−3.41, 10.855, ∓2.167) | Port, outward −X |
| JetRF, JetRR | (+3.41, 8.858, ∓2.167) | Starboard, outward +X |

Open CargoShutter fully by **+Y 1.60** before insertion. Its lower edge then rests at 4.8045 m. The opening measures 1.80 m across and 1.55 m high, from Y 3.20 to 4.75 through X −2.60. Preserve a clear straight approach to both umbilicals within 0.305 m of each centreline. Withdraw both booms and the spreader before flight. For direct light on the freight, a local point light at (−4.02, 4.67, −0.39), colour #ffdbab and range about 1.5 m is a starting point.

Rotate EngineVane01–03 by +58° around local X and EngineVane04–06 by −58°. Enable EngineHot as the banks open. Switch it off during cooldown before closing the vanes. LandingLights marks the low cradle, GuidanceLights sits under the nameplate and CaptureLights illuminates the capture rim. The fixed checker and off-axis AlignmentCamera are part of the adapter.

## Halcyon

File **halcyon.glb**. Origin on the exposed ventral face of DockRing. The nose is at Z −42 m and the main nozzle exits at Z +42 m. Reserve 80 × 84 m for the full span. The two photovoltaic wings are fixed in their tracking attitude. The shorter thermal fins have corrugated return faces.

Keep Spine, Harbour, Habitat, Photovoltaics and Propulsion visible together. CabinLights carries the illuminated ports. DockLights marks the receiver. EngineLeft, EngineRight and EngineTrim locate three aft exits, facing +Z. Hide CruiseHot except during a departure burn.

### Rendezvous

1. Preserve local axes and approach from Halcyon −Y. The index plates face each other with identical X and Z, matching the two reagent fittings. Keep a **5.2 m diameter** area clear around the ventral face.
2. Extend Harrier’s CaptureRing completely before joining the vehicles. In Halcyon local space the final Harrier root is (0, −14.60, 0). Common mating diameter is 2.20 m.
3. After face contact, advance CaptureLatch01 through CaptureLatch04 together from zero to one. Each dog moves 0.825 m radially inward and 0.277 m downward along its two guides. Its exact local displacement is in drive.travel_m. Fully closed tips reach 0.2465 m below the interface.
4. Transfer while clamped. Return all four drives to zero before separating. Leave the tanker ring extended until it clears the receiver.

### Onboard cameras

Use the local position, aim, up vector, vertical FOV and near plane in the **cameras** section of each manifest. Transform both points through the ship and rotate the up vector through its basis. The physical lens nodes are identity-oriented hardware.

| Craft | Record | View |
|---|---|---|
| Harrier | alignment | Up from the nose guide past the active flange |
| Halcyon | boom | Across the approaching tanker |
| Halcyon | alignment | Down from the fixed ring |
| Halcyon | window | Through the ventral observation port |

## Rebuilding and inspection

Run from the repository root in this order. The stencil atlas uses Pillow and DejaVu lettering. The vehicles share the project's own measured-scale enamel, blanket and wafer maps from art/lander and art/works. The exporter checks normals, tangent streams and UVs and restores the authored tint through Blender’s glTF exporter.

    python3 -B art/tanker/insignia.py
    flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/tanker/build.py -- --asset tanker --publish --steps 64
    flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/tanker/build.py -- --asset halcyon --publish --steps 64
    python3 -B art/tanker/verify.py

Use **--proof** in place of **--publish** to write a study under /tmp/lf-art/tanker/proof. Add **--view hero front back dock** for inspection shots under /tmp/lf-art/tanker. Harrier also has open, keel, frame, shoe, gauge and flight shots. Halcyon also has approach, top, capture, pair, transfer, docked, boomcam, window, up and down shots. The last seven use the paired vehicles. The paired renders and contact checks use the published Harrier when available.

Blender verifies structural joints to the bare chassis and the orbital truss. It checks the cargo path, umbilicals, camera centrelines and sampled moving surfaces against other parts. During capture it reads the exported Harrier nose into a collision tree with 10 μm between the faces to exclude coplanar contact. The separate Python audit reads the GLBs directly and checks the mechanical dimensions, gauge thresholds, camera vectors, drive axes, aperture bounds and matching face radii.
