# Regolith contact

The production terrain shader samples a rolling pair of orthographic pressure fields in absolute XZ. An inner sheet resolves individual sole ribs and outer cleats. A coarser field takes over with distance. Both translate in whole texels when the observer moves. A motionless camera with no new contacts spends no extra passes updating them. This is local shading and material response. The one-metre heightfield, collision, vehicle dynamics, road survey and grade are unaffected.

## Profiles

The rib measurements follow the original profiles in [footwear.py](../../art/crew/footwear.py), [mobility.py](../../art/rover/mobility.py) and [running.py](../../art/hauler/running.py). A footprint requires a soil-height step with an upward normal outside a metal deck. Kestrel evaluates support, spring load, slip and the current hub pose. Tern uses its suspended wheel positions near a moving service. The path-integrated tyre phase stays continuous through segment boundaries and reverses with direction. Visual pressure history is local to recent traffic. A parked rig, a transfer, time advance and recovery cannot draw a line across a valley.

| Track and particle density | Near field | Outer field | Maximum stamps | Loose grains per buffer |
|---|---|---|---:|---:|
| Low | 768 across 12 m | 512 across 64 m | 896 | 384 |
| Medium | 1,280 across 14 m | 768 across 86 m | 1,792 | 1,024 |
| High | 2,048 across 17 m | 1,024 across 112 m | 3,328 | 3,072 |
| Ultra | 3,072 across 21 m | 1,536 across 144 m | 5,888 | 6,144 |

Stamps are reclaimed one 128-entry page at a time. Recent records persist in a colony save. Selecting a lower density keeps the most recent entries it can hold. Off releases the drawing buffers and suspends new contacts. It retains the existing compact record for later use. At the highest tier the maximum record is 235,520 bytes before archive compression. Older saves can leave it out. Flights are transient.

Each grain leaves the surface with its own velocity. Projected motion determines the short exposure streak. Its height is initial height plus upward velocity times flight time minus 0.81 times the square of flight time. Within each traversed survey cell, the difference from bilinear terrain is quadratic. Solve in time order for the first crossing toward the surface. The runtime stores only the result and the launch conditions. Two alternating buffers bound both the draw count and the age handled by the shader. No air drag or fog is added.

## Checks

Run from an imported checkout with separate replay profiles. The first graphical command selects the in-game sandbox with normal material accounting and uses regular movement, camera, brake and save inputs.

```sh
tools/check.sh soil/rig visual/footprints visual/continuity
LF_TRIAL=tests/visual/footprints.gd LF_SIZE=1280x720 \
    tools/replay.sh /tmp/lf-boots --quality=low
LF_TRIAL=tests/soil/pressure.gd LF_SIZE=1280x720 \
    tools/replay.sh /tmp/lf-stamp --detail=4
```

The pressure fixture uses a fixed grid on the real terrain material. It checks cleat spacing, coverage, redraws and drift after a camera translation. The deterministic rig includes invalid record checks, extreme grades, switching graphics tiers, history reclamation and a paid two-way cargo dispatch.

For the optical test of Tern, give `LF_PROFILE` a temporary directory named `lf-replay-...` with the copied `godot` tree of a campaign saved while Tern is driving. The test switches to a travelling survey viewpoint and continues the original clock and colony.

```sh
LF_TRIAL=tests/soil/service.gd LF_SIZE=1280x720 \
    tools/replay.sh /tmp/lf-hauler --quality=low
```


Append `--approach` to continue to the next sunlit reach before watching. The approach uses the same road, service and solar clock.
