# Mole roadheader

Run the following from the repository root with Blender 4.5 LTS and Godot 4.8.
The generator overwrites the two GLBs, the manifest and the editable High
assembly `mole.blend`. Keep design edits in the Python drawings for repeatable
exports.

```sh
blender -b --factory-startup -t 3 --python-exit-code 1 --python art/mole/build.py
export LF_PROFILE="$(mktemp -d /tmp/lf-mole-XXXXXXXX)"
export LF_CACHE="$LF_PROFILE/cache"
tools/lf --headless --import
tools/lf --headless --disable-render-loop -s tests/frontier/mole_art.gd -- --preview
tools/lf --headless --disable-render-loop -s tests/frontier/roadheader.gd -- --preview --long
```

- `atelier.py` uses the project's lander tooling, groups vertex colours into
  four surface finishes and bakes short-range occlusion per articulated part.
  The High kit shares workshop normal and roughness maps with the gallery drill.
- `cradle.py` draws the skid, fairlead and reel. `carrier.py` draws the crawler,
  cleats, undercarriage and sliding arms. `cutter.py` draws the bearing seals,
  two opposed sets of flights, carbide picks and non-rotating guard.
- Local Blender +Y maps to Godot −Z. Units are metres. Each GLB stores one mesh
  per named component. `scripts/frontier/dig/machine.gd` places each mesh at
  its joint and supplies the remaining track links, idler hubs and hose spans.
  Preserve local pivots and mesh names. The Blender assembly links duplicate
  parts for inspection.
- `assets/mole/manifest.json` reports each mesh's triangle count. Assembly totals
  include repeated links and cable spans. Quality levels 0 and 1 load only
  `mole_low.glb`. Levels 2 and 3 load `mole.glb`.

Use `tests/frontier/mole_view.gd` with an absolute `LF_FRAMES` directory and a
display to compare `tether.png` and `drum.png`. User arguments `--quality=high`
and `--phase=.19` select the detailed kit and a sunlit inspection respectively.
