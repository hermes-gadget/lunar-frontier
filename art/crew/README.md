# Traverse crew

One metre-scale rig drives three specialists and both wardrobes. The complete source is `art/crew/traverse.blend` with packed maps, editable meshes, armature and 11 actions. The Godot package is `assets/crew/traverse.glb`. Its single skin has 60 joints. All clothing, heads, tools, graphics, poses and fingertip motion are original to Lunar Frontier.

## Cast

| Operator | Work | Station detail | EVA detail |
|---|---|---|---|
| Inez | Maintenance | Short auburn fringe, twin orange straps, service light | Captive spanner, tools and paired pack couplers |
| Sam | Life support | Curled hair, sea-green wrap jacket, sample ampoules | Three supported sample vessels and a rolled sample rack |
| Noor | Flight | Swept hair, violet pilot harness, radio | Encoder, switches and a tall pack antenna |

The shared wrist reader, shoulder crest and role badges remain on the corresponding garment. Colour is applied to two material overrides per actor. All operators share the skin and texture resources. Station visors swing down during work. The inner respirator stays on. The controller turns the eyes toward hands, the wrist reader, a seated work surface or a visitor, while the animated upper lids retain their own timing.

## Place an operator

Attach the controller to a Node3D or instantiate it from code. Keep its parent free of nonuniform scale. The root follows the floor for **every clip**, including seated work. Local **−Z** faces forward in Godot, **+Y** points up and **+X** is the specialist’s right. Blender uses +Y forward and +Z up.

The GLB empties in the settlement modules carry positions. Read direction from `godot_anchors.facing` in each module’s JSON. The table gives vectors in the module’s own coordinate frame.

| Marker | Facing | Height adjustment | Activity |
|---|---|---|---|
| Crew{Name}Rest | +X | none | idle |
| Crew{Name}Work | −X | none | inspect |
| Crew{Name}Seat | −X | subtract 0.467 m | seated |
| WorkshopInezWork | +X | none | operate |
| WorkshopSamWork, WorkshopNoorWork | −X | none | operate |

```gdscript
const CrewArt := preload("res://scripts/crew/crew_art.gd")

func staff(module: Node3D, marker: String, facing: Vector3,
		profile: StringName, action: StringName) -> Node3D:
	var place := module.find_child(marker, true, false) as Node3D
	var person := CrewArt.new()
	module.add_child(person)
	var up := module.global_basis.y.normalized()
	var axis := Basis.looking_at(module.global_basis * facing, up)
	var floor_point := place.global_position
	if action == &"seated":
		floor_point -= up * 0.467
	person.global_transform = Transform3D(axis, floor_point)
	person.configure(profile, true)
	person.set_activity(action)
	return person

func examples(crew_wing: Node3D, workshop: Node3D) -> void:
	staff(crew_wing, "CrewInezSeat", Vector3.LEFT, &"inez", &"seated")
	staff(workshop, "WorkshopSamWork", Vector3.LEFT, &"sam", &"operate")
```

The wing floor is at Y 0.90 m. A seated specialist uses a cushion 0.43 m deep with its top at 0.467 m above that floor. The desk edge is 0.34 m forward. Its underside is 0.801 m up and keycaps are at local (0, 0.921, −0.501) m. The model uses a common seated height to keep hand contact stable. The desk clip types on this surface. The standing work clips gesture at the service area without a hard constraint to a particular machine. The current rig has no lying or eating clip.

## Playback contract

- `configure(id, indoor)` accepts `inez`, `sam` or `noor` case-insensitively. The default is the outside suit. Call once before use, then call `set_inside(indoor)` when crossing the airlock.
- `set_activity(action, speed_mps)` supports `idle`, `walk`, `inspect`, `operate`, `crouch` and `seated`. The route follower owns motion, orientation, collision and scheduling. Supply actual planar travel speed for walking. At rest explicitly select `idle`. Zero in the walk clip uses its reference rate.
- The indoor stride takes 32 frames at 30 Hz and covers 1.227 m at 1.15 m/s. The suited lope takes 44 frames and covers 2.787 m at 1.90 m/s. Each loop includes the opposite step. The authored support shifts from heel to toe.
- `set_lamp(true)` enables the lenses and two SpotLight3D children of the animated head. Going inside suppresses both. The preference survives that change.
- Feed `set_look_target(camera.global_position)` during an indoor conversation and call `clear_look_target()` afterward. The modifier checks the forward sector and prioritises work. Off-duty animation supplies the baseline body language.
- The imported GLB contains mutually exclusive layers. Always use the controller to display the correct set. Actor dimensions, trim colours, lamp geometry and blend times live in `scripts/crew/crew_art.gd`.

## Rebuild and inspect

Run from the repository root using Blender 4.5 LTS with the bundled glTF exporter. The source and delivery scripts share local primitive and surface helpers with `art/lander`. The two pure Python commands need NumPy, Pillow and the system DejaVu typefaces. They are only needed after changes to map generation.

```sh
OPENBLAS_NUM_THREADS=1 python3 -B art/crew/textiles.py
OPENBLAS_NUM_THREADS=1 python3 -B art/crew/portrait_maps.py

flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/crew/build.py -- --audit --metrics --blink --publish
```

Use `--proof` in place of `--publish` for a scratch GLB, manifest and packed source under `/tmp/lf-art/crew/rig-study/`. The publisher encodes the editable actions at 30 Hz using the exported glTF rest transforms. It checks the bone set, motion lengths, UVs, tangents, skin attributes, triangle counts, embedded textures and file sizes.

For Cycles inspections, append one of the following argument sets after the final `--` in the Blender command. Images are written under `/tmp/lf-art/crew/`.

```text
--view hero portrait away --pose IdleInez --phase 0.27 --tag fitted
--cast --suit inside --view eyes portrait --phase 0.3 --tag profiles
--role Sam --suit inside --pose OperateSam --view shell chest --tag shield
--suit inside --pose Seated --view desk --phase 0.55 --tag keys
--sheet lope --width 1710 --samples 4 --tag gait
--sheet walk --suit inside --width 1710 --samples 4 --tag gait
```

`--metrics` skins the vertices independently of rendering and checks planted sole motion, reach, seated clearance, the reader finger and suit height. `--blink` ray-tests both eye apertures on all three faces at open and closed frames. The imported Godot rig has separate tests for shared resources, individual trim, clip changes, the actual joint transforms, lamps, seated reach and binocular fixation.

```sh
flock /tmp/lf-heavy.lock godot --headless --path . -s res://tests/crew/rig.gd
LF_CREW_REVIEW=/tmp/lf-art/crew/review flock /tmp/lf-heavy.lock godot --path . --resolution 976x744 -s res://tests/crew/inspect.gd -- crew inez sam noor open lower blink lift desk shop eva lamp
```

Run those two commands after Godot has imported the GLB. The visual check needs a display and renders its own stage. The mock seat, keyboard and lamp target exist only during that check.

## Reusing the arms

The shoulder, forearm, hand and 15 joints per hand are common between the two garments. `gloves.py` supplies both fitted and pressure gloves. `tailoring.sleeve` builds each sleeve. Build first-person meshes from those functions on the original armature, retain `LeftHand` and `RightHand` as wrist pivots, and solve contacts through `kinematics.hands`. The rest wrist positions in Godot metres are (±0.347, 0.889, −0.054). Keep the same UV maps and roles. A first-person camera and tool targets are separate from this third-person controller.

## Frontier close-range pass

The Frontier layer uses the original head's upper face and eyelid tracks, a
continuous jaw and rear cranium, three new hair silhouettes, a weighted throat
and a common hand mesh. The latter is taken from the editable local daywear
source and reduced before runtime. The donor armature is discarded immediately.
The field, cockpit and body keep their original rigs and imported actions.
Procedural near fittings attach in bind space. Flight finishes preserve
the graphics branch's per-tier fabric and equipment shaders.

Generate the new assets from the repository root. The first two scripts
require NumPy and Pillow. The Blender script takes the existing daywear master
as input and publishes the reduced pair with all 60 inverse binds. Run the
NumPy weight fit **once** per Blender export. Use the host's guarded Blender and
Godot launchers for each engine command on shared machines.

```sh
OPENBLAS_NUM_THREADS=1 python3 -B art/crew/unmasked.py
OPENBLAS_NUM_THREADS=1 python3 -B art/crew/contact_maps.py
"$CAST/guarded-blender" art/daywear/daywear.blend --python art/crew/deck_hands.py
OPENBLAS_NUM_THREADS=1 python3 -B art/crew/fit_deck.py
OPENBLAS_NUM_THREADS=1 python3 -B tests/crew/contact_sweep.py
OPENBLAS_NUM_THREADS=1 python3 -B tests/crew/contact_sweep.py --full
```

The full pass checks shared bind poses and deforms the replacement hands at every
exported key. The strain column reports the highest fraction of edges that change
length by more than 35% in one pose. The tester also exercises bare-hand poses
against the two gloved steering clips as a diagnostic. Run `tests/hands/driver.gd`
for actual thumb, grip and switch alignment in Kestrel.

After a Godot import, run the headless script `res://tests/crew/contacts.gd`.
For deterministic views, set `LF_CREW_REVIEW` to a writable output directory
and select a script and views. The Frontier study accepts individual operator
prefixes or all operators for each angle.

```text
-s res://tests/crew/frontier_study.gd -- front turn inez_profile sam_back noor_work inez_hands noor_tea sam_stride
-s res://tests/crew/inspect.gd -- eva chest press plant toe away ground
```

Inspect the wrist from both sides. The front camera foreshortens the two
hands. Outdoor Lope alternates a loaded boot for eleven frames and a lunar
flight phase for eleven frames. The plant, toe and away cameras show those
different points of the cycle. The NumPy pass skins the actual tread vertices
at every key, including the rolled toe, independently of studio lighting.
