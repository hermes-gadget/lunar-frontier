# Commissioned Tern routes

FieldWorks owns a single `road_guides` group. Planning a route leaves the ground untouched. Signing a service or restoring an active campaign installs the group. A valid but temporarily paused service keeps its marks. A retired or invalid service loses them on the next camp update. No additional save record, collision object, input or power demand is involved.

The layout uses the truck’s measured profile. It favours blind summits and bends, then fills the straighter reaches at roughly 75 m intervals. Each pair has a nominal 3.95 m setback on both sides and samples the live ground independently. Each end of the road keeps a 14 m clear zone. The planner protects the swept vehicle envelope, intersects the local obstacle and rock survey, allows extra space near an S13 crown and keeps clear of ground leads and stock. If a pair needs more than a short shift along the route, both sides are omitted.

The camp batches structural edits and rock cuts into its next update. Each unchanged road reuses its station choices. Following the eye and selecting a different graphics quality only changes the visible instances. See [the art guide](../../art/guides/README.md) for tier distances and the independent optical check.

## Automated checks

In an imported checkout run the geometry, rendering-group and route tests.

```sh
python3 -B tests/guides/export.py
flock /tmp/lf-heavy.lock tools/lf --headless -s tests/guides/rig.gd
flock /tmp/lf-heavy.lock tools/lf --headless -s tests/guides/routes.gd
flock /tmp/lf-heavy.lock tools/lf --headless -s tests/guides/service.gd
flock /tmp/lf-heavy.lock python3 -B tests/harbor/check.py
```

The route test combines isolated bends, grades, crossing traffic, leads, buildings, stock and terrain changes with a real Cold Cut dispatch. It signs, samples, changes quality and viewpoint, simulates rock survey invalidation, retires and restores the service from its normal snapshot.

## Road lights and apron contact

`Tern` keeps the current travel beams on when braking for an obstruction and changes to table lighting during a powered transfer. Idle or charging vehicles leave both circuits dark. The H8 returns without changing heading. Its two rear spots sit 45 mm ahead of the measured clear strips in the FairleadFrame tail lamps. A small material separates these from the side glass, which shares the imported surface. The asset and other vehicles keep their original materials. The two banks share the same Ultra shadow policy. Only the active bank emits light.

The service test exercises a paid dispatch, power interruption, transfer, braking, retirement request, return, lamp range and live quality changes. It also checks jack contact and all nine receiver slots under both possible headings. Outriggers sample terrain twice along their own axes as they descend. The handler aims for the actual presented table, tilts the spreader to receive the load and levels it during lift. The standalone Harbor reference uses its original level apron. Running the Python wrapper above generates the pose fixture for that check.

## Campaign optics

Use a disposable copy of a campaign checkpoint with a signed, long Tern service. These commands expect `SOURCE_PROFILE` to point to its XDG data directory. Keep the original separate from both runs. The replay tool already serialises the renderer.

```sh
for quality in low high
do
    profile=$(mktemp -d /tmp/lf-replay-guides-XXXXXXXX)
    cp -a "$SOURCE_PROFILE/godot" "$profile/"
    LF_PROFILE="$profile" LF_TRIAL=tests/guides/campaign.gd \
        tools/replay.sh "/tmp/lf-art/guides/campaign-$quality" "--quality=$quality"
done
```

The replay resumes through the title screen and lets a moving Tern approach its next marker. Four survey camera cuts examine the outward approach, a single shoe and optic, the return lane and the live service. A returning, moving Tern also gets an aft view of its lamps. Pass `--select=service,reverse` for that shorter run. Only the camera moves for these stills. The truck load and position, pavement-free terrain, solar phase, shadows, obstructions and shoulder placements all come from the loaded campaign.
