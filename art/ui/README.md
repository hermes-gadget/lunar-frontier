# Expedition setup art

The Campaign and Sandbox photographs are original Lunar Frontier gameplay
captures from the High preset. The campaign view is the inside of a
commissioned Hearth. The sandbox view shows a Tern exchange in service.
The renderer fits a wide region of each frame into the two selectors.

To reproduce, use the ordinary Landing Bench journey produced by
`tools/frontier.py`, saved after Hearth and again after the first Tern
service. Run the inspection camera in a private copy of each checkpoint.
Set `journey` to the journey directory before running this example.

```bash
scratch="$(mktemp -d /tmp/lf-inspection-XXXXXXXX)"
inspect_chapter() {
    local chapter="$1" size="$2"
    export LF_PROFILE="$scratch/$chapter/profile"
    export LF_FRAMES="$scratch/$chapter"
    local copy="$LF_PROFILE/godot/app_userdata/Lunar Frontier/colonies"
    mkdir -p "$copy"
    cp "$journey/$chapter/quick.lfc" "$copy/quick.lfc"
    tools/lf --single-threaded-scene --rendering-method forward_plus \
        --resolution "$size" --audio-driver Dummy --fixed-fps 60 \
        -s tests/frontier/inspection.gd -- --quality=high --keep-window
}
inspect_chapter hearth 1600x900
inspect_chapter service 1920x1080
tools/lf --headless -s art/ui/inspection_assets.gd -- \
    "$scratch/hearth/home.png" "$scratch/service/exchange.png"
```

The district sheet uses the game's fixed polar massif. It has a north-up
projection, 16 metres per pixel, 80-metre contours and shaded relief.
The menu reads landing coordinates from `assets/frontier_geo/survey.json`.
Changes to the relief require a fresh bake.

```bash
tools/lf --headless -s art/ui/landing_chart.gd
tools/lf --headless --import
```

The inspection sheets and survey chart use mipmaps to keep detail legible
when the menu is scaled down.

The title uses the hand-drawn wordmark in
`assets/identity/expedition.svg`. Its flight insignia follows the original
outline in `FlightCanvas.badge`. The SVG is the editable source.

## Review the menus

Use a fresh profile and frames directory for each run. The optional
`--archive` leg lands in Hollow Highlands, writes a manual save, tests
cancelling an overwrite and resumes that colony from the title.

```bash
scratch="$(mktemp -d /tmp/lf-front-panel-XXXXXXXX)"
export LF_PROFILE="$scratch/profile" LF_FRAMES="$scratch/frames"
mkdir -p "$LF_PROFILE" "$LF_FRAMES"
LP_NUM_THREADS=2 tools/lf --single-threaded-scene \
    --rendering-method gl_compatibility --audio-driver Dummy \
    --fixed-fps 60 --resolution 1280x720 \
    -s tests/frontier/front_panel.gd -- --quality=low --keep-window --archive
```

The test also supports 1024×768. On a headless Linux machine, prefix
the executable with `xvfb-run -a -s '-screen 0 1920x1080x24'` to supply
the graphical display. The test selects higher presets in the menu,
then discards them before entering the world.

## Laboratory drawings

The two seven-column sheets photograph the same 49 original assemblies in the same order. A 384 px oblique view shows a workshop specimen and a 192 px elevation records its front. The address table is in [studies.gd](../../scripts/frontier/ui/studies.gd). Leave the plate variable unset to rebuild the full component swatch sheet. To rebuild only the laboratory drawings, run the following from the repository root.

```sh
LF_PLATE=study LF_SAMPLES=36 blender -b --factory-startup --threads 3 --python-exit-code 1 -P art/ui/components.py
LF_PLATE=elevation LF_SAMPLES=20 blender -b --factory-startup --threads 3 --python-exit-code 1 -P art/ui/components.py
```
