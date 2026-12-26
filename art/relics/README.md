# Polar survey vehicles

The earlier survey fleet shares a wing-and-plumb emblem, sand-yellow handles, blue-grey chassis, dusty canvas and interchangeable archive cartridges. Each recorder has a physical grip, lower hinge, keyed rails and exposed connector pins after recovery. The three machines communicate different failures through their silhouettes.

| Runtime ID | Editable master | Profile | Visit | Physical story |
| --- | --- | ---: | ---: | --- |
| `hopper` | `snipe.blend` | 1,568 | 67,142 | H03 Snipe has a buckled forward yoke, split blanket, broken optics, one bent leg and a helical drill still embedded in the ground. |
| `crawler` | `plover.blend` | 1,476 | 81,914 | C08 Plover carries a prism head and a low sensor fork beneath a tied-down mantle. Its right return track has slack above the bogies. |
| `array` | `kite.blend` | 3,692 | 86,632 | R12 Kite has separated reflector heads at unequal elevations. A cabled, wheeled cart presents the archive at standing reach. |

Counts are triangles before engine import. Each one-surface profile is authored separately and hidden inside its master in the Approach collection. Each Visit collection contains editable geometry with original bevels, UVs, calibrated coatings inherited from Shearwater, our own particulate wear and thermal folds, and rasterized DejaVu type. The archived models contain no inspection camera, ground plane or lighting.

## Use

The three GLBs, their matching `_far.glb` profiles and JSON sidecars live together in `assets/relics/`. Both meshes are self-contained. Keep the JSON files available to FileAccess in export presets. Each model uses a ground-level origin, Godot +Y up and −Z facing the visitor. One Blender unit equals one metre. Blender +Y maps to Godot −Z.

```gdscript
const Relic := preload("res://scripts/structures/relic.gd")
var find := Relic.new().make("hopper", true, quality)
add_child(find)
var site: Dictionary = find.manifest.site
find.position = field.ground(Vector2(site.xz[0], site.xz[1]))
find.rotation.y = site.yaw
find.fit_ground(field.height)
find.sample(scanned, open_fraction, recovery, elapsed_seconds)
```

Use an unscaled root. The optional second argument of `make` suppresses physics when false. The default creates a static layer-1 hull comprising load-bearing boxes and capsules. Both the instance and body carry `relic_kind`. The interaction is tested against the hull. The small moving parts do not add boot or wheel snags.

The caller owns the survey state, reward, inventory and elapsed time. Feed normalized hatch and recovery fractions into `sample` while the mechanism moves. The service hatch rotates forward and down through 110°. Wait for full opening before driving the cartridge out 399 mm. Recovery 1 hides the cartridge, extinguishes the marker and leaves a vacant bay. The door may then close. Before scanning, the lamp pulses amber. A completed scan produces a steady aqua light. Optical glint is depth tested and capped at 408 m. Kite turns each reflector independently through +28° and −24° on X. Both return toward neutral as distance increases.

`socket(key)` returns a world-space Vector3. `Recorder` stays on the closed grip datum for consistent targeting. `Sample` follows the moving cartridge, `Stand` samples the actual surface at the visitor's feet, `Indicator` sits at the aerial and `Survey` marks the instrument. The corresponding JSON anchors are local, with the mechanisms closed.

`set_detail(0…3)` changes the approach boundary to 51, 77, 106 or 138 m. The wider array multiplies each range by 1.35. A 2 m hysteresis on each side switches all components together. Profiles use baked vertex pigments, a neutral dish angle and a fixed closed archive. The live indicator and physical hull remain independent of the swap.

## Ground and access

`site_data(id)` reads a sidecar before instantiation. Each `keepout_xz_m` contains local center X, center Z, width and depth. Rotate this rectangle with the placement yaw. Reserve a visitor lane to the Stand outside the machinery footprint. The centre of each lane is given by the recorder and Stand X coordinates.

| Find | Godot X, Z | Yaw in radians | Keep-out in metres | Survey walk-in X, Z | Distance to site centre |
| --- | --- | ---: | --- | --- | ---: |
| Cold Cut | −596, −597 | −0.939570 | 5 × 5 | −535.47, −641.25 | 108.78 m |
| Far Spur | −1876, 1642 | −2.093910 | 4 × 4 | −1819.01, 1674.87 | 91.76 m |
| Switchback Pass | −1286, −439 | −1.875651 | 9 × 6 | −1200.49, −412.09 | 115.55 m |

`scout.py` ranks unmodified polar patches. It reads the binary16 survey, reconstructs the rounded route polylines, reserves route shoulders and direct approach branches, rejects sharp changes of grade and excludes boulder envelopes. The site estimates in `sites.py` include a screening sightline using a provisional beacon height. The engine regression measures the final aerial on the finished carrier.

`fit_ground` takes a Callable accepting world X and Z. It fits a plane to the feet twice, preserves the heading, then adjusts individual shoes, cart rims and continuous track bodies along their suspension axes. Refit after terrain changes. The procedure never rewrites a height sample. Suspensions allow 102 mm of travel at these surveyed sites. Avoid forcing the assemblies onto cliffs.

| Final survey check | Snipe | Plover | Kite |
| --- | ---: | ---: | ---: |
| Aerial ray above ground | 1.216 m | 1.586 m | 1.626 m |
| Nearest boulder from ground origin | 15.076 m | 9.765 m | 9.128 m |
| Clear approach radius to boulder envelope | 1.558 m | 3.555 m | 7.382 m |
| Deepest contact sample | 5 mm | 18 mm | 5 mm |

## Rebuild and verify

Run from the repository root with Blender 4.5 LTS, Python 3, Pillow, NumPy, DejaVu Sans and DejaVu Sans Mono. The builder shares the existing tooling in `art/lander`, `art/works` and `art/volatiles`. The workspace uses a lock for heavy applications.

```sh
python3 -B art/relics/inscribe.py
for id in hopper crawler array
do
  flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 \
    --python art/relics/build.py -- --asset "$id" --publish --steps 64
done
OPENBLAS_NUM_THREADS=1 python3 -B art/relics/verify.py
```

Use `--proof` in place of `--publish` for temporary output under `/tmp/lf-art/relics/proof/`. Add `--view hero front low far bay open recover empty` for Cycles CPU review. `publish_site.py` samples triangle intersections across each sweep. Only the hinge bearing and dish axle contact regions are exempted. `verify.py` independently decodes the shipped GLBs, checking texture embedding, finite UVs and tangents, stencil alpha, vertex colours, contact geometry, motion envelopes, digests and size limits.

After importing an isolated Godot 4.8 project copy, run the following checks. The last command needs a display and produces inspection frames under `/tmp/lf-art/relics/engine/` with a compact patch of real terrain and dedicated inspection lighting.

```sh
flock /tmp/lf-heavy.lock godot --headless -s tests/relics/rig.gd
flock /tmp/lf-heavy.lock godot --headless -s tests/relics/boulders.gd
OPENBLAS_NUM_THREADS=1 python3 -B art/relics/scout.py --rocks /tmp/lf-art/relics/rocks.json --count 2
flock /tmp/lf-heavy.lock godot --rendering-method forward_plus --audio-driver Dummy \
  --resolution 1120x744 --windowed -s tests/relics/proof.gd
```
