# Nadir flight and freight kit

Open `nadir.blend` for the editable assemblies. The Nadir capsule is a one-way arrival landmark. Switchback is the electric consist, Skipjack the ballistic freight vehicle and DropCase the recoverable cargo case. Dimensions use metres with Z up and +Y forward. Pivots are at the ground or rail plane.

Rebuild from the project root with Blender 4.5 LTS. The generator uses the same original material library as the lander. Regeneration replaces the drawing and exports.

```sh
blender --background --factory-startup --python art/nadir/build.py
tools/lf --headless --import
```

The game loads `assets/nadir/nadir.glb`. The adjacent manifest records geometry counts and source paths.
