# H01 pressure proof station

The console sits on a cantilever cradle bolted to the outside stringer and the last pair of rail sockets. This keeps the instrument at a fixed height beside the ramp when the telescoping lip extends over a slope. The operator sees it on the right when approaching from local −Z. The valve turns to admit the initial charge, and the gauge remains mechanical. The nested liner, witness cover, regulator, valve, keys, needle and visor have separate pivots. The detailed instrument and simplified distance mesh share the same anchors. The small collision body covers the cabinet and leaves the rail, hatch and hose run clear.

The Blender source uses metres, +Z up and +Y toward the operator. Its zero is the height of the original ramp toe. In Godot, call `mount` on the H01 floor base. It accounts for the 900 mm drop and turns the station slightly toward the ramp. The world pick point is `aim_point()`. The live display uses the same two fonts as the cabin instruments. A distant proxy receives no display redraws.

Rebuild at the project root with Blender 4.5 and Godot 4.8.

```sh
export LF_PROFILE="$(mktemp -d /tmp/lf-proof-XXXXXXXX)"
flock /tmp/lf-heavy.lock blender -b --factory-startup --python-exit-code 1 --python art/seal_test/build.py
flock /tmp/lf-heavy.lock tools/lf --headless --import
tools/lf --headless --single-threaded-scene --disable-render-loop -s tests/frontier/seal_console.gd -- --quality=low
```

To record approach and working views at normal eye height, run in a graphical session. Pass `--short` after the quality argument for three views.

```sh
export LF_FRAMES="$PWD/build/frontier/seal-console/low"
flock /tmp/lf-heavy.lock tools/lf --fixed-fps 60 --audio-driver Dummy --windowed --resolution 1600x900 -s tests/frontier/seal_console.gd -- --quality=low
```
