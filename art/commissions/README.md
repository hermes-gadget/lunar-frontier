# G01 first departure dedication

The bronze-edged plate sits outside the observation gallery, on the left of the entrance when looking up the boarding ramp. The standoffs cover the existing crest without moving the handhold, overhead sign or opposite lock controls. Only the sentence “Our ice fuelled the flight to Mars.” appears on the plate. The keyed sockets are open before the crew earn their seals.

## Runtime placement

Instantiate `res://assets/commissions/plate.glb` at identity beneath the G01 model after the transfer ship departs. The assembly already uses gallery coordinates. Godot +Y is up and −Z faces the approaching player. The face centre is (1.631, 2.589, −3.938) m and the full width is 856 mm. The plaque clears the 1.894 m ramp and sits inside the existing lock footprint. It does not need another physical body.

Keep `Dedication` visible after departure. Set the other three meshes independently on spawn, reload and each completed commission. Use the permanent record `yard.commissions.done(key)`, so removing a retrofit leaves the award intact.

| Key | Mesh node | Enamel design |
| --- | --- | --- |
| `inez` | `AwardInez` | Orange wheel and return arrows |
| `sam` | `AwardSam` | Teal leaves and reclaimed water |
| `noor` | `AwardNoor` | Violet tracking heads and orbital target |

## Source and verification

`plate.blend` is the compressed, editable source, in metres with +Y pointing toward the player and +Z up. Geometry, UVs, stroke lettering, insignia and coatings are generated locally from `build.py` using the shared fabrication tools. `assets/commissions/plate.json` records the transforms, mesh and export checks. The metallic frame and enamelled inserts use standard PBR materials. The inlaid lettering carries a restrained emission term for visibility on the dark side of the gallery.

From the repository root, the following commands write a trial export and four Cycles views to the temporary art folder.

```sh
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/commissions/build.py -- --study
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/commissions/proof.py -- --study
```

Omit `--study` to rebuild the source and runtime pair, then render the checked-in GLB with G01. See [the game tests](../../tests/commissions/README.md) for the visor and boarding-ramp checks.
