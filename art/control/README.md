# Horizon observation station

The seated axis on each side is 1.15 m from the room centre and 1.6 m
ahead of it. The desks and seats fit inside the existing crew route
exclusion. The main switches, clipped paper survey, thermoses and rangefinder
sit below the window. Pressure ribs flank both seats, leaving a clear view
through the centre of the bay. Return-air ducts and secured personal
stores stay overhead so players can furnish the living module.

Blender is Z-up, with north along +Y in the unrotated room. The physical
screens tilt 0.24 radians toward the ceiling. Their faces measure
1.676 by 0.524 metres. Keep the faces registered to
`scripts/frontier/hab/watch.gd` when modifying the desk. Runtime meshes
share the existing habitat material maps. The included blend file packs
its own source textures.

## Regeneration

Run from the repository root using Blender 4.5 LTS.

```sh
flock /tmp/lf-heavy.lock blender -b --factory-startup -t 3 --python-exit-code 1 --python art/control/build.py
LF_PROFILE=$(mktemp -d /tmp/lf-control-XXXXXXXX) flock /tmp/lf-heavy.lock tools/lf --headless --import
tools/check.sh frontier/control_room frontier/hab_model frontier/specialist_station
```

## Power and atmosphere

`hab_view.setup(hab, network)` connects the instruments to existing
simulation state. Leaving out the optional network shows local habitat
load and reserve charge. Each connected electrical bus contributes at most
once, even when it supplies multiple air plants. Battery backup can keep a
room working after a grid outage. Once local power fails, the physical
strip lights dim to amber and the screens show reduced safety information.
An individual observation room consumes the same power as before.

There is one active instrument atlas per observing camera view. It is
allocated near the desk, checked four times per second, redrawn only when
a visible value changes, and released shortly after leaving the room.
No view state is saved.

## Visual fixture

The fixture places a working grid outside a pressure-connected living
module and observation room. It checks crew access, seat collisions,
the factory sightlines, live data, reserve power, blackout, recovery
and removal. Use a graphical display or Xvfb.

```sh
LF_PROFILE=$(mktemp -d /tmp/lf-control-XXXXXXXX) \
LF_FRAMES="$PWD/build/frontier/control-low" \
flock /tmp/lf-heavy.lock tools/lf --single-threaded-scene --audio-driver Dummy \
  --rendering-method gl_compatibility --resolution 1280x720 --windowed \
  --disable-vsync --fixed-fps 60 --disable-render-loop \
  -s tests/frontier/control_room.gd -- --keep-window --quality=low
```

Use `forward_plus` and `--quality=high` for the overview and air-panel
closeup on High.
