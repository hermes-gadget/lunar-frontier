# G12 gallery borer

Two counter-rotating screws flank the T01 lane. Their pressure block rides
264 mm down the polished guides before the discharge shutter opens. A dial on
each bank reads the station's actual temperature from 20 to 120 °C, with red
marks from 90 °C. The two pairs of work lights come on during extraction.
The strips and beacon follow the industrial network's operating signal.

The editable `borer.blend` keeps the Cradle, Headstock, Hatch, Rotors A and B,
gauge needles, pilot lenses and work lamps on separate pivots. Blender uses
metres and +Z up. The GLBs use +Y up. The belt runs along local +X at 1.05 m
and the power socket sits at (−1.5, 5.19, −1.75). Positions and counts are in
[`manifest.json`](../../assets/borer/manifest.json).

| Drawing | Triangles | Surfaces | Use |
| --- | ---: | ---: | --- |
| `borer.glb` | 106,482 | 22 | Close view at quality 2 and 3 |
| `borer_low.glb` | 25,110 | 9 | Close view at quality 0 and 1 |
| `borer_far.glb` | 4,592 | 5 | Distant rigid bodies under the same moving pivots |

The ceramic, steel and graphite finishes use the project's Mole workshop
and the habitat's lettering. High resolves the existing machine and metal
normal and roughness maps in Godot. Low and distant solids pack sRGB into
vertex colours and use the UV pair for metallic and roughness, as read by
`plant_surface.gdshader`. Their lenses stay on the original Low or High rig.

## Rebuild and test

Run from the project root with Blender 4.5 LTS and Godot 4.8. Rebuilding
overwrites the editable master as well as all three GLBs.

```sh
export LF_PROFILE="$(mktemp -d /tmp/lf-g12-XXXXXXXX)"
export LF_CACHE="$LF_PROFILE/cache"
OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 flock /tmp/lf-heavy.lock blender -b -t 2 --factory-startup --python-exit-code 1 --python art/borer/build.py
flock /tmp/lf-heavy.lock tools/lf --headless --import
tools/check.sh frontier/borer_art frontier/industry_view frontier/industry_detail
```

For an in-game inspection, set `SAVE` to an ordinary Landing Bench campaign
quick save standing near the running Northglass borer. The test loads a copy,
aims at the rig, toggles the suit lamp with F, checks the moving joint and
saves three frames. It leaves the original campaign alone.

```sh
mkdir -p "$LF_PROFILE/godot/app_userdata/Lunar Frontier/colonies"
cp "$SAVE" "$LF_PROFILE/godot/app_userdata/Lunar Frontier/colonies/quick.lfc"
export LF_FRAMES="$LF_PROFILE/frames" LP_NUM_THREADS=2
flock /tmp/lf-heavy.lock xvfb-run -a -s "-screen 0 1920x1080x24" tools/lf --single-threaded-scene --audio-driver Dummy --max-fps 60 --rendering-method forward_plus --windowed --resolution 1600x900 --disable-vsync --disable-render-loop -s tests/frontier/borer_watch.gd -- --quality=high --keep-window
```

For Low, select `--rendering-method gl_compatibility` and replace
`--quality=high` with `--preview --quality=low`.
