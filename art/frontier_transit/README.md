# Surveyed freight infrastructure

Rebuild the editable source and runtime package with Blender 4.5 from the project root.

```sh
blender -b --python-exit-code 1 --python art/frontier_transit/build.py
tools/lf --headless --import
```

The generator shares the original lander atelier's PBR texture fields, printed labels and bevel tooling. Positive Y is the lane in Blender. Godot imports that direction as local negative Z. Rail gauge is 1.944 m, with the top of the head 440 mm above the landing datum. The centre hoist has 3.39 m of clearance. The exchange's wider lane leaves space for the Tern's outriggers. The hopper lands on a 210 mm centre plate and four isolated line cabinets remain outside the burn zone.

The signal tower uses independent stop-bar and proceed-chevron meshes. All three platforms include dedicated distance meshes. The scene uses the same full-detail components for previews, placement and instantiated berths. Inspect the exported triangle counts, material inventory, pivots and file hashes in `assets/frontier_transit/manifest.json`.
