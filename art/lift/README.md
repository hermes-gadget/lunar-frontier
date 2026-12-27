# Two-stop pressure lift

The authored car uses a centred deck datum. The lower landing is at 0 m and the
upper landing at 4 m. `LiftGuide` stays on the shaft. `LiftCar` and the two
inner `LiftPad` units move on the deck. Each connected landing gets a pad and
the corresponding `LiftMark1` or `LiftMark2` plaque. The insert behind the
button's protective lip carries live text in Godot.

`build.py` creates the original Blender meshes using the habitat manufacturing
tools and finishes. `lift.blend` retains the editable parts. The GLB shares the
ceramic, turned metal and twill maps in `assets/frontier_hab`. See
`assets/lift/lift.json` for the map paths, mesh counts and export digest.

From the repository root with Blender 4.5 LTS and the project's Godot binary
available, rebuild and check with

```sh
flock /tmp/lf-heavy.lock blender -b --factory-startup -t 3 --python-exit-code 1 --python art/lift/build.py
LF_PROFILE="$(mktemp -d /tmp/lf-lift-XXXXXXXX)" flock /tmp/lf-heavy.lock tools/lf --headless --import
tools/check.sh frontier/crew_lift
```

The visual fixture follows a specialist between actual cabins. Use a separate
output directory for each renderer. For High, select `forward_plus` and
`--quality=high` in the command below.

```sh
LF_PROFILE="$(mktemp -d /tmp/lf-lift-XXXXXXXX)" LF_FRAMES="$PWD/build/frontier/lift-low" \
flock /tmp/lf-heavy.lock tools/lf --audio-driver Dummy --rendering-method gl_compatibility \
  --resolution 1280x720 --windowed --disable-vsync --fixed-fps 60 --disable-render-loop \
  --single-threaded-scene -s tests/frontier/crew_lift_view.gd -- --keep-window --quality=low
```
