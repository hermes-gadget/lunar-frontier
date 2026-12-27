# Exposures and survey equipment

## Hand samples

The scanner and inventory use eight original Cycles renders packed into a
1024 × 512 sheet. The first row runs from iron breccia through dense basalt,
silica glass and ice. The second contains ilmenite, sulphur, nickel ore and
zircon sand. The colours follow the game's visual survey key. Each collection
in `hand_samples.blend` contains the individual pieces of one mineral study.
Regenerate the study and the transparent sheet with the command below.

```sh
blender -b --factory-startup -t 2 --python-exit-code 1 -P art/lithology/hand_samples.py
```

## Outcrops

Run from the project root with Blender 4.5 LTS. The generator rebuilds both
GLBs, the triangle manifest and the editable High assembly in `lithology.blend`.

```sh
blender -b --factory-startup -t 3 --python-exit-code 1 -P art/lithology/build.py
export LF_PROFILE="$(mktemp -d /tmp/lf-lithology-XXXXXXXX)"
export LF_CACHE="$LF_PROFILE/cache"
tools/lf --headless --import
tools/lf --headless --disable-render-loop -s tests/frontier/lithology.gd -- --preview
```

Keep source edits in the drawings. `strata.py` builds buried profiles in metres
with a shared fracture field and short-range occlusion. Every shell must cross
grade or intersect another supported shell. UV.x stores the phase number from
the drawing, UV.y records the fraction of adjacent mineral faces and the
vertex colours carry the local reflectance. `frontier_geo_lithology.gdshader`
adds relief and dust at world scale. `archives.py` uses the lander tooling to
draw the two modules that mount to the existing DropCase and a folding tripod
for the gallery survey plates.

The game reads each named mesh at its local origin. The spread in the Blender
study is only for inspection. Quality levels 0 and 1 use the Low kit. Existing
convex loose-rock shapes, campaign records and terrain remain independent of
these drawings.

With a display and an absolute `LF_FRAMES` directory, run the existing
`tests/frontier/outcrop_view.gd` in preview mode. Add `--inspection` after
`--` for the reverse angles under an EVA headlamp. `--strata` selects ice,
resonance, refractory inclusions and silica. The gallery comparison is
`tests/frontier/cavern_view.gd` with `--site=3`.
