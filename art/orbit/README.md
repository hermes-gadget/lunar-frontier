# Rook Highlands from orbit

The limb is an original displaced surface for a moving, metre-scale Godot camera. The four generated charts describe a fictional region centred on Landing Bench. The broad highlands include broken terraced basins, smoother impact melt, raised central peaks, chains of secondary impacts and a few fresh ray systems. The outer relief is now registered to the measured south polar cap described below. The playable survey remains fictional.

The scale follows the 1,737.4 km mean radius in the [NASA Moon Fact Sheet](https://nssdc.gsfc.nasa.gov/planetary/factsheet/moonfact.html). Large bowls develop flat floors, slumped shelves and off-centre peaks based on [NASA’s guide to lunar craters](https://science.nasa.gov/moon/lunar-craters/). The rig is a visual aid for the local flight scene. It has no collision, navigation, gravity, Sun, Earth, camera or campaign state of its own.

## Mounting the surface

```gdscript
const Orbit := preload("res://scripts/world/orbit.gd")
var limb := Orbit.new()

func begin_orbit(field, quality: int, sun: Vector3) -> void:
    add_child(limb)
    if not limb.setup(quality, field):
        limb.hide()
        return
    var pad: Vector3 = field.site("Departure Terrace")
    limb.stage(pad.y + 675., 0., Vector2.UP, sun, Vector2(pad.x, pad.z))

func update_pass(altitude: float, travel: float, heading: Vector2, sun: Vector3) -> void:
    limb.stage(altitude, travel, heading, sun)
```

- Keep the camera and ships near the origin of an unscaled flight scene. Place the surface at that origin. Local +Y is up and −Z is forward. The same axes apply to the X/Z map. `Vector2.UP` therefore means heading north along −Z. Heading controls the moving ground track. The application controls the ship attitude separately.
- `stage(altitude_m, downrange_m, heading_xz, sun_to_source, origin_xz)` uses the PolarRegion zero datum. Add the pad height to a relative climb. Downrange is signed arc length on a great circle. The default origin is Departure Terrace at (1370, 850) m. The supplied Sun vector points **toward** the source in the local flight frame. Give the same direction to the sky and use its negative for the directional light’s forward vector.
- `setup(quality)` loads the distant atlas without needing the ground scene. With a previously read `PolarRegion`, `setup(quality, field)` shares its texture for grading during the climb. To prepare the CPU images during a transition, call `Orbit.read_charts()` once, check the returned dictionary is nonempty, then call `setup(quality, field, images)` on the main thread. Release the dictionary after upload. Repeated setup on a mounted rig reuses its textures.
- `set_detail(0…3)` changes tessellation and the number of solar visibility samples. `show()` and `hide()` use ordinary Node3D visibility. `local_point(global_terrain_point)` converts an original campaign landmark to the current local frame, including curvature. `limb_dip()` returns the ideal tangent depression in radians.
- Keep ships and any remaining regional foreground as siblings. Use a perspective camera. One proof uses near 0.05 and far 350 m, although the actual lunar surface is hundreds of kilometres away. The shader retains perspective W and places the background in a narrow reverse-Z band. Depth reconstruction, screen-space distance effects and physics queries cannot recover the physical ground distance from that band. Keep strong depth of field off during the pass.
- The intended envelope is a clear climb above the landing area through 110 km, with up to 450 km of downrange motion. The projection follows a single regional track. At greater distances the map repeats by reflection. Long-distance circumnavigation would need a global chart. Keep the actual ground scene around the player and use this surface behind it through the early climb, then release that foreground once its silhouettes are too small to matter.

## Flight eye

At 110 km the mean limb falls 19.87158° below the local horizontal and the range to the tangent is 627.955 km. At 675 m the corresponding values are 1.59687° and 48.435 km. A shallow upward view beside Halcyon can miss the entire Moon.

With Halcyon at the origin, Harrier at (0, −14.6, 0) and its docking collar extended, the two socket centres meet at zero. The following poses are in local metres. Roll is around the camera’s positive local Z. These are options for the director.

| View | Camera | Target | Vertical FOV | Roll |
| --- | --- | --- | --- | --- |
| Capture | (28, 8, −40) | (0, −2, 0) | 48° | −8° |
| Combined profile | (57, 35, −41) | (0, 0.3, 0) | 48° | −13° |
| Oblique pullback | (81, 48, −60) | (0, −1.3, 3) | 46° | −10° |
| Earth and engines | (42, 33, 91) | (0, 0, 0) | 57° | +13° |
| Window and boom | `halcyon.view("window")` or `halcyon.view("boom")` | Built in | From mount | Built in |

## Authoring

The elevation generator needs Python 3, NumPy, OpenCV and the existing four `assets/terrain/polar_*.lfh` strips. Run from the repository root. The published generator used Python 3.12.3, NumPy 2.5.4 and OpenCV 5.0.0. The `survey.json` manifest records the generated ranges and hashes. The runtime reads only the four compressed `.lfh` files, covered by the existing export filter.

```sh
python3 -B art/orbit/relief.py
python3 -B tests/orbit/survey.py
godot --headless -s tests/orbit/rig.gd
godot --rendering-method forward_plus -s tests/orbit/proof.gd -- --quality=3 --matrix
```

Run Godot after the project's normal imports. The proof writes PNGs to `/tmp/lf-art/orbit/proof/` or the directory given by `--frames=PATH`. `--quick` limits the run to the limb and nadir. `--quality=0` through `--quality=3` choose the visual budget. `--matrix` checks a common tangent view on all four, `--terrain` omits vehicle shots and `--atlas` skips the optional live field. Inspect both an oblique profile and the direct nadir view. Watch for background depth intersecting the ships, square borders around the region, moving crater centres, missing contact shadows and stepping at the terminator.

| Chart | Samples per side | Cell | Span |
| --- | --- | --- | --- |
| highlands | 3072 | 768 m | 2359.296 km |
| uplands | 2048 | 144 m | 294.912 km |
| terrace | 1536 | 16 m | 24.576 km |
| secondaries | 1024 | Several fixed scales | Repeating detail |

Each of the first three zlib streams contains row-major little-endian half-float elevations, then linear RGBA8 slope X, slope Z, relative reflectance and fine-detail weight. The secondary stream contains only RGBA8 slopes, tint and depth variation. The shader filters the material separately from the height field used to trace toward a finite solar disc. This keeps distant shadows from jumping between elevation mip levels. Logarithmic rings give more geometry to terrain directly below the camera.

The central 4.48 km square preserves filtered means of the source field, including all eight surveyed sites. Outside it, the artificial ground-map boundary opens into a broken range. During close passes the optional live field supplies the actual grade. That contribution fades between 1.4 and 7.5 km of altitude. The source check compares all 78,400 inner atlas samples with their original metre data.

| Quality | Sectors × rings | Solar samples up to |
| --- | --- | --- |
| Low | 168 × 96 | 8 |
| Medium | 256 × 144 | 12 |
| High | 416 × 226 | 17 |
| Ultra | 640 × 323 | 24 |

Vehicle masters and their attachment datums are documented separately in `art/tanker`. The engine projects the procedurally authored ground directly from the loaded survey charts to preserve its angular scale as the camera moves.

## South polar rings

The outer surface ranges and the orbital limb use a numerical height model
from [NASA LRO LOLA, LDEM_45S_400M v2.0](https://pds-geosciences.wustl.edu/lro/lro-l-lola-3-rdr-v1/lrolol_1xxx/data/lola_gdr/polar/img/ldem_45s_400m.lbl).
Credit David E. Smith, Lunar Orbiter Laser Altimeter Team, NASA Goddard
Space Flight Center and the Planetary Data System Geosciences Node.
The data product is LRO-L-LOLA-4-GDR-V1.0, created 2017-06-15. See
[NASA science data licensing](https://science.data.nasa.gov/about/license).
No photographic texture or agency insignia is used.

Download the [raw 103,680,000-byte elevation table](https://pds-geosciences.wustl.edu/lro/lro-l-lola-3-rdr-v1/lrolol_1xxx/data/lola_gdr/polar/img/ldem_45s_400m.img)
outside the checkout. Run `python3 art/orbit/south.py LDEM_45S_400M.IMG`
with NumPy. The script checks the source SHA-256, range, pole and projection,
then builds `polar_range.lfh` (400 m cells) and `polar_cap.lfh` (1,200 m).
The height plane stores little-endian binary16 metres above 1,737,400 m,
followed by east and south signed slopes encoded as two offset bytes.
The latter are mip-filtered on the GPU. Each file uses zlib.

Rook is placed at 82.39° S, 0° E for this backdrop. The choice follows the
game's fixed north bearing and low apparent Earth. It is a fictional landing
site. A transition from the original terrain preserves all playable cells,
physics, light availability and crater landmarks. The surface fades into the
measured heights between 8.16 and 36 km from the centre. The flight charts
blend from 12.2 to 36 km, switch sample pitch between 66 and 100 km, and
revert to the authored highlands outside the measured chart. The pre-existing
sub-grid ejecta and reflectance remain artistic. With a missing chart the
orbital rig uses its original survey alone.
