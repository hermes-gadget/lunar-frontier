# Distant industrial equipment

The baker reads the game's imported machine rigs and combines rigid surfaces that move together. It samples machine poses to separate gates, rotors, fill indicators and articulated arrays. Each group keeps its own pivot. The source materials still drive glass, printed markings, powered lamps and thermal strips.

Rebuild after an industrial GLB or hinge change. Use a Godot 4.8 checkout with imports already complete and a separate test profile.

```bash
export LF_PROFILE="$(mktemp -d /tmp/lf-detail-XXXXXXXX)"
tools/lf --headless -s art/plant_lod/bake.gd
tools/lf --headless -s tests/frontier/industry_detail.gd
tools/lf --headless -s tests/frontier/industry_screen.gd
```

The importer supplies reduced index buffers in its serialized surface data. If the Godot version changes, verify the buffer format and silhouettes before replacing `assets/plant_lod/assemblies.res`. The resource stores the original geometry in a form ready for rendering. Commit it with the source changes. No bake runs during gameplay or export.

```bash
tools/lf --rendering-method gl_compatibility --resolution 960x540 --windowed --fixed-fps 60 -s tests/frontier/industry_detail.gd
tools/lf --rendering-method gl_compatibility --resolution 960x540 --windowed --fixed-fps 60 -s tests/frontier/industry_screen.gd
```

The first graphical test compares machine silhouettes at five viewing distances and saves PNGs under the test profile. The second checks the cabin's viewing angles with and without occlusion. Use `tools/capacity.py` for the full city workload.
