# Hearth day shift

The engineer switches clothes on the same tick as the habitat's
breathable-air interlock. The right wrist carries an analogue watch.
Unpressurised areas retain the original Echo gauntlets and EVA boots.
The instrument itself remains available in both outfits.

## Artwork

`daywear.blend` is a packed, editable Blender 4.5 LTS drawing for the
three skins in `assets/hands/daywear.glb`. WorkHands carries the bare
hands, articulated digits, nails, rolled cuffs and wristwatch. DayShift
contains the belted coveralls, stitched thigh pockets, socks and laced
deck shoes. Profile fills out the full-size torso, neck and head for
shadow casting only. The mesh sizes, material count, original local
texture filenames and GLB digest are in `assets/hands/daywear.json`.

The three layers use the original Traverse rest pose, with marker
weights matched by bone name to the existing camera and foot rigs. The
camera sleeves use Echo's gestures and instrument pivots. Only the
physical silhouette casts indoor shadows. It takes its pelvis and leg
poses from the sole IK solver and its upper-body poses from Echo. The
view uses the normal scene depth buffer, room light mask and the
existing movement, detail and visibility settings. The mesh references
the existing 1024² twill and 512² grip maps via relative filenames to avoid
duplicating materials. Skin and nails use their own coloured PBR
materials. Godot generates LODs on import.

## Reproduction

Run from the project root. The build command rewrites the editable master,
so preserve manual edits separately.

```sh
OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 flock /tmp/lf-heavy.lock blender -t 3 -b --factory-startup --python-exit-code 1 --python art/daywear/build.py
LF_PROFILE=/tmp/lf-daywear-dev flock /tmp/lf-heavy.lock tools/lf --headless --import
tools/check.sh hands/rig boots/fit frontier/daywear_rig
LF_PROFILE="$(mktemp -d /tmp/lf-daywear-XXXXXX)" LF_FRAMES="$PWD/build/frontier/daywear" flock /tmp/lf-heavy.lock xvfb-run -a -s "-screen 0 1600x900x24" tools/lf --display-driver x11 --audio-driver Dummy --rendering-method gl_compatibility --resolution 1280x720 --windowed --disable-vsync --fixed-fps 60 --disable-render-loop --single-threaded-scene -s tests/frontier/daywear.gd -- --keep-window --quality=0
```

The gameplay replay takes the usual first-home route. It gathers samples,
fabricates the parts, installs Hearth and crosses the interlocked chamber.
It checks the change of clothing, looks down at both pairs of shoes,
operates the scanner and walks back onto the surface. No fixtures,
free materials, scripted scene changes or position overrides are used.
