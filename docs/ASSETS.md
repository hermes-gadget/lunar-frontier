# Asset register

All game-specific art is created for Lunar Frontier. The Blender convention is metres, +Z up, +Y forward. In Godot these are +Y up, −Z forward. The attachment origin is at ground level unless noted. Keep the editable source separate from its export, retain useful mechanical pivots and record geometry, UVs, materials, texture sizes, LODs and generation steps with each family.

| Family | Role | State |
|---|---|---|
| Shearwater 07 | Cargo lander, crane, pressurised entry | High stills and in-game arrival reviewed |
| Kestrel S6 | Crewed six-wheel exploration vehicle | High stills reviewed, motion pending |
| Habitat | Sleeping and work module, modular airlock | High stills reviewed, motion pending |
| Polar region | Terrain, rock formations, regolith and sky | High camera views reviewed |

### Rook Highlands · first terrain pass

[Generation and review instructions](../art/terrain/README.md) · [surface measurements](../art/terrain/relief.json)

| Asset | Contents | Source |
|---|---|---|
| polar_0–3 | 37,761,025 height samples at 1 m spacing, adaptive 24/32/64 subdivision patches | region.py |
| fines, ejecta | Two 2048 × 2048 RGB surface masks | surfaces.py |
| home | 2048 × 1024 RGB Earth map, approximate coastlines and clouds | surfaces.py |
| clasts | Twelve 20,480-triangle source rocks and 5,120/1,280/320/80 triangle variants with UVs | [Blender generator](../art/terrain/outcrops.py) and [geometry counts](../art/terrain/outcrops.json) |

### Sound originals

* **Rook Highlands** · 88 s, stereo 48 kHz. Original title score made with Sound for this project, with felt piano, glass, strings and muted brass. The lossless FLAC master and [mix script](../art/audio/prepare.sh) produce the in-game Vorbis version. The title track fades as the field loads.

### Landing vehicles

| Model | Geometry and finishing | Source and operation |
|---|---|---|
| LD-07 Shearwater | 368,740 triangles with explicit tangents. Double sliding hatch, cable, two canisters and an articulated jib. Original 4096 × 2048 safety graphics, quilted foil, panel normals and 1536 × 1024 flight instrumentation. | [Production guide](../art/lander/README.md) · [rig and materials](../assets/lander/manifest.json) |
| Kestrel S6 | 451,650 instanced triangles across 52 parts. Six spring-web wheels, independent suspension and steering pivots, instrument panels, folding hatch and external stowage. | [Production guide](../art/rover/README.md) · [measurement report](../assets/rover/manifest.json) |

Both use automatic engine mesh LODs and separate shadow meshes. The source masters are full geometry. Godot references the individual textures extracted at import. The separate rover texture working directory remains linked to the editable Blender source and is excluded from the game.

### Hearth and Seam

* H01 habitat has 573,477 triangles, six jack pivots and an outfitted, lit work and living space. L01 airlock has 218,308 triangles, an open ramp, independent door and operating dials. Four 1024² ceramic, alloy, foil and fabric normal/roughness pairs accompany each model. Full-detail sources, generated mesh LODs and shadow meshes. [Workshop](../art/habitat/README.md) · [H01](../assets/habitat/habitat.json) · [L01](../assets/habitat/airlock.json).

### Instruments, type and recordings

* [Meridian and Transit](../art/identity/README.md) are original typefaces drawn in code and exported as regular TTFs. The vector [mission badge](../assets/identity/patch.svg) repeats the two-part wing on the ship and its cargo.
* The 2560 × 1440 [title image](../assets/identity/title.png) is a staged Godot view of the real Shearwater, Kestrel and Landing Bench. Menu labels, small motion and vignette are drawn in the game.
* Twelve additional original Sound takes are preserved as lossless FLACs. The [edit script](../art/audio/prepare.sh) produces four stereo 48 kHz beds (suit, cabin, hubs and plant) and sixteen mono effects including boots on two surfaces, regulator, winch, latches, switches and a ranging pulse. The [seam tool](../art/audio/seam.py) overlaps 800 ms of head and tail at constant power for each looping bed. The exterior uses suit and radio pickup rather than general air ambience.
