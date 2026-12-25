# Asset register

All game-specific art is created for Lunar Frontier. The Blender convention is metres, +Z up, +Y forward. In Godot these are +Y up, −Z forward. The attachment origin is at ground level unless noted. Keep the editable source separate from its export, retain useful mechanical pivots and record geometry, UVs, materials, texture sizes, LODs and generation steps with each family.

| Family | Role | State |
|---|---|---|
| Shearwater 07 | Cargo lander, crane, pressurised entry | Original Blender design in progress |
| Kestrel S6 | Crewed six-wheel exploration vehicle | Original Blender design in progress |
| Habitat | Sleeping and work module, modular airlock | Original Blender design in progress |
| Polar region | Terrain, rock formations, regolith and sky | Initial terrain studies captured |

### Rook Highlands · first terrain pass

[Generation and review instructions](../art/terrain/README.md) · [surface measurements](../art/terrain/relief.json)

| Asset | Contents | Source |
|---|---|---|
| polar_0–3 | 37,761,025 height samples at 1 m spacing, adaptive 24/32/64 subdivision patches | region.py |
| fines, ejecta | Two 2048 × 2048 RGB surface masks | surfaces.py |
| home | 2048 × 1024 RGB Earth map, approximate coastlines and clouds | surfaces.py |
| clasts | Twelve 20,480-triangle source rocks and 5,120/1,280/320/80 triangle variants with UVs | [Blender generator](../art/terrain/outcrops.py) and [geometry counts](../art/terrain/outcrops.json) |

### Sound originals

* **Rook Highlands** · 88 s, stereo 48 kHz. Original title score made with Sound for this project, with felt piano, glass, strings and muted brass. The lossless FLAC master and [mix script](../art/audio/prepare.sh) produce the in-game Vorbis version. Playback integration pending.
