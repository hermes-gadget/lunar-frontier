# Rook polar massif

The playable survey spans 16 × 16 km. Rebuild the original 4 m relief, 1 m wheel detail and geodetic catalogue from the checkout with Python 3, NumPy and OpenCV.

The final bake generates `skyline.lfh` from the two saved height fields. To rebuild just the visibility bounds, run `python3 art/frontier_geo/skyline.py`. A 32 m tile includes its shared edge samples and the maximum fine relief. A 128 m block also covers its eight neighbours. Any edit or cavern invalidates both levels in the affected area. `tools/check.sh frontier/daylight` compares the accelerated shadow test against a full march, including raised terrain and a narrow cut.

```sh
python3 art/frontier_geo/bake.py
tools/check.sh frontier/geo
tools/lf --resolution 960x540 -s tests/frontier/geo_view.gd -- --district=0
```

The last command writes a review frame to `user://terrain.png`. Use `--gallery=3` to inspect the Frost Columns portal. The two compressed binary16 strips and survey metadata live in `assets/frontier_geo`. Keep them in the export alongside the original authored terrain textures and clast models. The relief is fictional. Polar illumination and the placement of deposits are gameplay assumptions.

## Integration

Instantiate `scripts/frontier/geo/region.gd`, call `configure(seed, district, saved)` before adding the node, then `follow(actor_position, camera_position)` on arrival and during travel. The second position defaults to the first. Pass `material` and `rock_material` to the solar lighting setup. Both the terrain and boulders use collision layer 1. `snapshot()` returns a Variant dictionary with a seed, starting district, collected counts and versioned earthworks. Rebuilding a world requires the same base relief and generation code.

`height(x,z)` returns the top of the column. Use `floor_at(point)` to work in tunnels, and `solid(point)` for the exact analytic rock/air test. `preview(op, protected_aabbs)` returns `ok`, `reason`, `cut`, `fill` in cubic metres and `bounds`. Pass the same arguments to `edit` after checking the inventory, available capacity and affected structures. Brush sizes are full dimensions in metres. Dig and fill use X diameter. Grade operates around a floor datum with ±Y reach, and a tunnel extends upward from that datum by Y. Forward is −Z rotated about Y by yaw in radians. Slope is rise per metre toward the front.

The 32 m terrain sectors use half-metre intersections of ordered solid and void intervals. The surface net and triangle collider publish together. The outer quadtree depicts uncut survey relief beyond the local mesh radius. Distant visual ridges and terrain shadows therefore approximate local deep cuts. Simulation solar queries, ore positions and floor tests still use exact edits. Openings much narrower than one metre can disappear in tessellation. Edits touching many sectors can incur a synchronous publication hitch.

## Verification

The isolated regression checks all five starts, two seeds, resource ranges, Earth clearance and traversability of the centre profiles in 20 authored and 28 secondary galleries. It checks independent collection identities, saved cuts and Jolt floor, ceiling, wall and skylight contacts at a four-sector junction. The small compatibility review frame verifies shader compilation and initial appearance. These checks leave full routes, target hardware and long-term streaming under production loads to integrated testing.
