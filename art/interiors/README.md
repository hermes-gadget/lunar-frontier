# Fitted living module

These five pieces are designed for a player-built pressure room. Each one
starts on its floor centre. The front is Blender +Y and Godot −Z, matching
the crew planner's first approach. Measurements in `forms.py` are the
operator's right, height and distance toward the operator, in metres.

| Fixture | Editable parts | Equipment |
| --- | --- | --- |
| Work bench | Workbench | Tool rail, open wheel motor, articulated light and parts tray |
| Analysis bench | Analysis | Specimen chamber, binocular microscope, assay chart and sample rack |
| Survey terminal | Survey | Contour and tracking displays, optical head, keyed console and trackball |
| Recovery cot | Treatment | Lift links, monitor, first aid bag, blanket and rolled towel |
| Galley table | Galley, Welcome | Warm tray, recipe card and a second place for the first arrival |

The charts are instrument artwork. The real room circuit switches their
light, the local task lamp and the small amber standby indicators. The
habitat's crew count controls the second place setting. Custom trim uses
the same finish choices as the rest of the colony.

`interiors.blend` contains both detail levels with the source finishes
intact. `build.py` uses the common fabrication tools in `art/habitat` to
rebuild that sheet. It then centres each runtime mesh, batches matching
finishes and shares the existing ceramic, turned alloy and twill texture
maps. The export stores pigment in sRGB. Keep `vertex_color_is_srgb`
enabled for those batched surfaces in Godot so the tools keep their colour
in both renderers.

Each Low mesh is drawn separately with fewer bevels and fittings. Low
retains legible instruments with shadow casting and small task lights
disabled. Meshes, paint finishes and power states are shared by all copies.
Use `assets/interiors/interiors.json` for the export digest and triangle
counts.

## Rebuild and check

Run from the repository root with Blender 4.5 LTS and the project Godot
binary.

```sh
flock /tmp/lf-heavy.lock blender -b --factory-startup -t 3 --python-exit-code 1 --python art/interiors/build.py
LF_PROFILE="$(mktemp -d /tmp/lf-interiors-XXXXXXXX)" flock /tmp/lf-heavy.lock tools/lf --headless --import
tools/check.sh frontier/interiors frontier/interiors_catalogue
```

The first test checks furniture and equipment collisions, crew work edges,
interaction rays, paint, quality changes and loss of power. The second
starts a disposable sandbox, opens the live catalogue and selects a
full-size projection.

To capture the furnished room on Low, use the command below. Choose
`forward_plus`, `--quality=high` and a separate output directory for High.
Select `tests/frontier/interiors_catalogue.gd` to review the catalogue.

```sh
LF_PROFILE="$(mktemp -d /tmp/lf-interiors-XXXXXXXX)" LF_FRAMES="$PWD/build/frontier/furnished-low" \
flock /tmp/lf-heavy.lock tools/lf --audio-driver Dummy --rendering-method gl_compatibility \
  --resolution 1280x720 --windowed --disable-vsync --fixed-fps 60 --disable-render-loop \
  --single-threaded-scene -s tests/frontier/interiors.gd -- --keep-window --quality=low
```
