# Rook Highlands

This is a fictional near-side polar district, authored in metres. A shared 6145 × 6145 field drives the terrain shader, collision patches and the environmental survey. The four headerless little-endian binary16 strips are zlib-compressed in row order. The first three each contain 1,536 rows. The last has 1,537 rows.

Generate the district with Python 3, NumPy, OpenCV and Pillow from the project root.

```sh
python3 art/terrain/region.py
python3 art/terrain/surfaces.py
```

The region uses seeded ridge and crater profiles, distinct large impact sites, graded trail corridors, local terrain shaping and smaller secondary strikes. The packed fines texture holds tangent displacements in red and green and grain brightness in blue. The secondary texture describes slower surface variation. The small Earth is painted with a hand-authored coastline and procedural cloud advection. All three use mipmaps.

The development camera is placed just inside the future hatch. Run `tools/lf --headless --import` before `tools/study.sh /tmp/highlands 1 bench overlook cut earth`. The argument after the output path selects a quality level from 0 to 3. The Earth study is a telephoto view. Normal cameras use a 1.9° Earth. `tools/lf --headless -s tests/relief.gd` checks the geological data and opening sightlines.

## Rock library

```sh
blender -b --factory-startup -t 6 --python-exit-code 1 -P art/terrain/outcrops.py -- --review /tmp/clasts.png
```

The Blender file contains 12 editable fractured originals and a hidden collection of four associated game meshes per original. The source and exported LODs share the same seed, preserving the silhouette of a fragment. UVs follow the subdivided icosphere before its intersections with the mineral fracture planes. Counts and dimensions for each object live in [outcrops.json](outcrops.json).
