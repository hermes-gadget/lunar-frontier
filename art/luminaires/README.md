# Yard luminaires

The pressure vessels, relay and industrial row carry original external work lights. A bolted ceramic yoke holds each pair of reflectors. The visible cable joins the copper heat sink behind the optical head. A cut-off hood shields the diffuser and carries an amber witness strip. The downlights illuminate geometry directly, with no visible beam cones in vacuum.

## Master and export

Run the build from the project root with Blender 4.5 LTS. The proof command writes under `/tmp/lf-art/luminaires`. Replace `--proof` with `--publish` to write the editable compressed master, GLB and manifest into this project.

```sh
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 \
  -P art/luminaires/build.py -- --proof --view all cove crown deck back
```

The generator uses the shared original mesh tools in `art/lander`. `yard.blend` lays out the finished heads on the X axis and hides the distant model. Each exported mesh has an identity transform centred on its own backed mounting plate. Blender +Y becomes Godot −Z, with Godot +Y up. One unit equals one metre.

| Fitting | Triangles | Downward angle | Use |
| --- | ---: | ---: | --- |
| Cove | 9,696 | 53° | Twin warm H01 and C02 optics, soft white W03 |
| Crown | 6,136 | 41° | Opposed blue-white reflectors on the relay mast |
| Deck | 3,976 | 57° | Cabinet apron and fixed rear service panel |
| Distant | 140 | 53° | Scaled silhouette and twin amber signals |

`assets/luminaires/yard.json` records the socket at the optical centre, beam axis, mesh bounds and content digest. The export has one primitive per fitting. The runtime reads linear vertex colour and uses the second UV channel for metallic finish and roughness. Its integer bands separate ceramic, lens centre, edge and witness signal. Keep the second UV set intact during import.

## Field attachment

`FieldWorks.setup(yard, detail)` creates one fixture rig for the camp. `camp.set_light_quality(level)` immediately updates the live spot budget, including in pause. `camp.resolution(detail)` separately selects full or distant meshes. An explicit zero is a valid Low setting. Normal updates take the observer from `camp.update`. A same-frame cinematic cut can call `camp.luminaires.observe(eye)` with the new camera position in field coordinates.

The first exposed airlock gets two fittings, and a rear pair remains on the last deployed pressure collar. A completed successor suppresses the pair in the shared doorway. Side brackets sit on the H01 curved shell and the C02 and W03 longitudinal frame. The H01 brackets follow the shell rake. R01 mounts to its extended middle stage below the dish. D01, M01, P01, F01, A02, P05, P06 and P09 use their fixed front and aft members. Local mount coordinates are in `scripts/structures/luminaires.gd`.

An erected station retains its housings through an outage. The amber strip, diffuser and work spot follow the same enabled and powered flags, with no change to the demand model. Indoor lamps keep the pressure system's separate reserve logic. Their furniture and inner walls use the existing cabin layer, which excludes the yard spots. The clear windows display the actual lit working spaces.

| Tier | Full mesh within | Fittings within | Active spots | Spot range from observer | Nearby shadows |
| --- | ---: | ---: | ---: | ---: | ---: |
| Low | 10 m | 290 m | 4 | 135 m | 0 |
| Medium | 16 m | 380 m | 7 | 165 m | 0 |
| High | 24 m | 510 m | 12 | 210 m | 1 |
| Ultra | 32 m | 650 m | 16 | 270 m | 2 |

There are at most four shared mesh batches. The observer selects spots by range and facing. The wide view spreads the finite pool among buildings while retaining paired terminal lighting. Beyond that pool, powered diffusers and amber returns remain visible. Only nearby spots can cast shadows.

## Verification

```sh
tools/lf --headless --disable-render-loop -s tests/luminaires/rig.gd
```

This checks real mesh contact at every gasket centre, downlight orientation, import attributes, interior masks, paired collars, power changes, detail independence, culling and unloading. The optional camera pass needs a disposable profile named `lf-replay-…` containing a crewed campaign with H01. It resumes the checkpoint and tests the H01 switch in memory.

```sh
LF_PROFILE=/tmp/lf-replay-yard LF_TRIAL=tests/luminaires/campaign.gd \
  tools/replay.sh /tmp/lf-art/luminaires/shade --resume --quality=high \
  --phase=.84 --select=roof,distance
```

Use phase .84 for shade or .15 for a sunlit bench. Omitting the phase uses the saved time. The camera comparison changes only the sun angle. Other sample names include `lock`, `collar`, `passage`, `inside`, `mast`, `apron`, `row`, `outage` and `restored`.
