# Thumper B18

The B18 is a first-person, tethered percussion sampler for the Echo gauntlet.
Its spring sleeve, rotary chuck, spindle and dial move separately. A winch
returns the short corer to its seat following a cut. The wrist stays within
the suit capsule even at the outer collection distance.

## Build

Run from the repository root with Blender 4.5 LTS and the existing habitat
kit finish library. Use the same render lock as other art jobs on shared hosts.

```sh
flock /tmp/lf-heavy.lock blender -t 3 -b --factory-startup --python-exit-code 1 --python art/sampler/build.py
LF_PROFILE=$(mktemp -d /tmp/lf-sampler-XXXXXXXX) flock /tmp/lf-heavy.lock tools/lf --headless --import
```

The builder authors a metric Blender file, exports six meshes, and writes
a GLB digest and triangle breakdown. Identical ceramic, turned-metal and
fabric finish maps are shared with the habitat kit. Blender +Y is forward,
Z is up and the grip rests at the origin. The motor axis sits 104 mm above
it. Keep the object names and pivots when modifying the model.

## Runtime and checks

The field action owns duration, range, inventory and rewards. The hand rig
samples the Grab pose at frame 17 of 30 and drives the B18 using the action's
normalised progress. The cable, corer and work light operate in world metres.
The endpoint approximates the central clast from the survey datum and seam
size. Decorative rocks have varying shapes, so penetration depth can vary.
Ejecta follow short ballistic arcs at 1.62 m/s² and have no gameplay collision.

```sh
tools/check.sh hands/rig frontier/daywear_rig frontier/sampler_rig
LF_SAMPLER_SEAM=1 tools/check.sh frontier/sampler_run
```

The replay uses scanner and movement inputs from a fresh landing. To save
in-game frames, run it with a disposable profile on a graphical display.

```sh
LF_PROFILE=$(mktemp -d /tmp/lf-sampler-XXXXXXXX) \
LF_FRAMES="$PWD/build/frontier/sampler" LF_SAMPLER_SEAM=1 \
flock /tmp/lf-heavy.lock tools/lf --single-threaded-scene --fixed-fps 60 \
  --audio-driver Dummy --rendering-method gl_compatibility --disable-render-loop \
  --resolution 1280x720 --windowed --disable-vsync \
  -s tests/frontier/sampler_run.gd -- --keep-window --quality=low
```

For the High pass select `forward_plus` and `--quality=high`. On a software
renderer, set `LF_SAMPLER_SAVE=1` for a headless pass and then use
`LF_SAMPLER_RESUME=1` with a copy of that disposable profile for the High
pass. This writes a normal quicksave after approaching the sample, then
resumes to inspect a single cut without replaying the approach on Vulkan.
`LF_SAMPLER_LAMP=1` on a fresh replay switches on the engineer's helmet
lamp for comparison with the B18's own work light.
