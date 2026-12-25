# Lunar Frontier

Godot 4.8 project — local scaffold (no game design committed yet).

## Layout

- `scenes/` — Godot scenes (`scenes/main.tscn` is the main scene)
- `scripts/` — GDScript sources
- `assets/` — imported in-engine assets (textures, audio, models)
- `art/` — Blender / source art working files
- `shaders/` — custom shaders

## Run

```bash
godot --path ~/projects/lunar-frontier          # run the game
godot --path ~/projects/lunar-frontier -e       # open the editor
godot --headless --path ~/projects/lunar-frontier --quit   # boot check
```

Blender 4.5.18 LTS is available via `blender` (and the `blender-mcp-host` unit on
`localhost:9876`), Godot 4.8 via `godot`.

## Status

- [x] Project scaffold (Godot 4.8, GL Compatibility renderer)
- [ ] Game design / gameplay — TBD
