# Rook gallery survey

The primary entrance at each named gallery carries a small enamel survey plate. Fractured headwalls flank the approach. A lower outcrop marks the secondary exit. Follow a side passage to find a survey instrument reporting the nearest remaining rare find in that gallery. Its lower line gives bearing clockwise from map north, straight-line distance and height difference. A rock wall may stand between the instrument and its target. Once the finds are recovered, it points to the outlet.

## Editable geology

* The authoring data in `scripts/frontier/geo/cavern.gd` sets the silhouette, split points, chamber cross section, shoulder elevation and bank for each of the 20 names. Nine galleries have two side passages. Secondary fractures use their own deterministic stream of seeds.
* `cavern_art.gd` builds the plates, mineral faces and talus as local geometry with quality-dependent density. These small accents are decorative. The visible bedrock ridges and the traversable side passages belong to the editable terrain. They share surface generation, collision, shadow queries and excavation with the primary tube.
* The new geology runs after the fixed survey and original random draws. Reusing the same world seed keeps deposit IDs and coordinates. Old terrain brushes then replay in recorded order. Previously excavated ground immediately alongside a gallery can intersect the new geology.
* The passages rejoin the original route at both ends. The atlas samples the same branch curves and locates the post on the edited floor. Close-range terrain detail streams in on approach. The distant height field omits the aperture and the raised headwalls.

## Reproducible review

Run `tools/check.sh frontier/cavern frontier/geo frontier/clasts`. The cavern regression samples both portals and all branch centrelines, checks 75 cm capsule-width clearance and grade, repeats seeded fractures for three other seeds and exercises Jolt contact at 100 positions in Frost Columns. It also tests the instrument's change to exit guidance, rebuilding at a different graphics quality and saving a crest excavation. These are local route checks. They do not certify a rover route through each gallery.

To capture the entrance, a side passage and the pointer in the Low preset with the EVA headlamp, use an isolated profile. The review scene prints each PNG path.

```sh
LF_PROFILE=$(mktemp -d /tmp/lf-cavern-XXXXXXXX) LP_NUM_THREADS=4 \
  flock /tmp/lf-heavy.lock xvfb-run -a -s '-screen 0 800x500x24' \
  tools/lf --resolution 768x432 --rendering-method gl_compatibility \
  -s tests/frontier/cavern_view.gd -- --site=3
```

Add `--quality=high` after the separator with Forward+ and a 1920 × 1080 window for a full-detail check. Set `LF_FRAMES` for a dedicated capture folder.

Site indices 0–19 follow the order of the authored cave list in `assets/frontier_geo/survey.json`.
