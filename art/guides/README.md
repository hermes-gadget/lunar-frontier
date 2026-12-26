# Road guide stakes

The lane is marked by pairs of passive, double-sided paddles. Each canted cap has an air gap above the face. The dark insert has a white, inward-pointing notch, a restrained amber pin below it and a bright edge exposed at a shallow angle. Both approaching and returning drivers see the point directed into their own lane. The split is modelled into the face. Colour alone carries no direction information.

The rig has no light, collision, road generation, visor or autonomous update. An existing vehicle or suit light can brighten the glass-bead insert when that light is near the viewing direction. In shade with no local light the material has only the scene’s ambient illumination. The body remains painted metal, rubber and ceramic under ordinary scene lighting.

## Placement

Use one `RoadGuides` group for all installed roads. A stake’s origin is the ground contact. The top is 1.46 m above that point. A compression shoe extends up to 0.19 m below it. Reserve at most 0.44 m across the lane and 0.32 m along it. The post stays upright, so use a terrain height at **each shoulder**. Leave both the loading apron and transfer reach clear. A 7 m track between marker centres leaves about 1.14 m each side of the 4.29 m wide Tern when driving straight. Increase that margin on tight bends.

Pass alternating shoulder points in the group’s local space. Local +X of every individual marker is its inward direction. For a road heading down −Z the left marker points toward +X and the right marker toward −X. The two sides are related by a proper half-turn. Neither uses a negative scale.

```gdscript
const RoadGuides := preload("res://scripts/structures/road_guides.gd")

var marks := RoadGuides.make(2) as RoadGuides
add_child(marks)
marks.position = Vector3(450., 8., -173.)
# A roadway climbing 3 m over 75 m with 0.20 m of crossfall.
# First pair is at the origin, then the next pair farther down local -Z.
marks.set_pairs(PackedVector3Array([
    Vector3(-3.5,  .10,   0.), Vector3(3.5, -.10,   0.),
    Vector3(-3.5, 3.10, -75.), Vector3(3.5, 2.90, -75.),
]))
marks.update_focus(marks.to_local(camera.global_position), true)
```

The endpoints above are already local. For a world-space road sample, form `Vector3(x, field.height(x, z), z)` and convert each endpoint with `marks.to_local(point)`. Combine all pairs before calling `set_pairs`. A subsequent call replaces the corridor. Invalid points, coincident feet and a trailing unpaired point are skipped.

- `update_focus(local_camera_position)` can be called every frame. The group updates at five metres of camera displacement. An optional second argument of `true` forces refresh after a camera cut.
- `set_quality(q)` changes the bands immediately. Both posts of a pair use the distance from their shared midpoint and switch together.
- `pair_count()` counts all valid pairs including those outside visible range. `clear()` hides the groups and retains capacity for reuse.

| Profile | Triangles per post | Low | Medium | High | Ultra |
| --- | ---: | ---: | ---: | ---: | ---: |
| Inspection | 5,576 | 21 m | 29 m | 39 m | 49 m |
| Field | 540 | 62 m | 86 m | 119 m | 148 m |
| Horizon | 66 | 167 m | 235 m | 318 m | 403 m |

Ranges are the nominal upper cutoffs for that tier. Each uses one [MultiMesh](https://docs.godotengine.org/en/stable/classes/class_multimesh.html), with one vertex-painted body and one passive insert. The [spatial light function](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html) respects real attenuation and shadow. There is no emission term. Only the close profile casts shadows on Low and Medium. High and Ultra include the field profile in the shadow pass.

## Source and checks

`road.blend` contains three editable assemblies at the same datum. The field and horizon collections are initially hidden. The original procedural model needs no downloaded materials. `road.glb` contains three disconnected meshes. Runtime draws only the selected tier for each shoulder pair.

```sh
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/guides/build.py -- --proof --view near rear notch field horizon
python3 -B tests/guides/export.py /tmp/lf-art/guides/proof
```

Cycles proofs go under `/tmp/lf-art/guides`. Use `--publish` in place of `--proof` to write the reviewed GLB, manifest and compressed source. Check the published files in an imported checkout.

```sh
python3 -B tests/guides/export.py
flock /tmp/lf-heavy.lock godot --headless -s tests/guides/rig.gd
flock /tmp/lf-heavy.lock xvfb-run -a godot --display-driver x11 --audio-driver Dummy --rendering-method forward_plus --resolution 1120x630 --windowed --disable-vsync -s tests/guides/proof.gd -- --quality=2 --frames=/tmp/lf-art/guides/high
```

Use `--quality=0` and a separate frame directory for Low. The binary check inspects real face normals and geometry on both sides. The engine test checks inward pointing through 360 degrees, independent heights, range refresh and six kilometres of placements. The visual study uses the production Tern H8 with actual headlamps on a banked road. It compares the unlit approach, the view along the vehicle beams and a visitor standing nine metres to the side with the lamps still on. Both shoulders must brighten when the lamps turn on and give a stronger return to the cab than to the visitor.
