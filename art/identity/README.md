# Flight identity

Meridian is an original display face. Transit is its compact instrument companion. Both use a common set of expanded centrelines with hand-shaped shoulders and straight-cut joins. The double strut mission badge repeats the insignia on Shearwater. Body copy uses Godot’s built-in interface font for small sizes, mixed case and symbols.

Run `python3 art/identity/meridian.py` from the project root with fontTools 4.69.1 and Shapely 2.2.0. Both TTF outputs are deterministic. The application badge is editable vector art in `assets/identity/patch.svg`.

## Apogee

The field books use [Apogee](apogee.py), an original condensed display face drawn with cubic curves and milled corners. It has mixed case, 510-unit tabular figures and paired spacing. Rebuild the TrueType file with `uv run --no-project --with fonttools==4.69.1 --with shapely==2.1.2 python art/identity/apogee.py`. The build fixes the font timestamp for a byte-identical repeat. Body copy uses Godot’s bundled Open Sans.

## Control marks

The three generators use the vector paths in `instruments.py` for missing marks. Transit supplies the fallback for body text and bold keycaps on machines without a system arrow font. Regenerate Apogee as well as Meridian and Transit after a mark changes. Verify the Craft recipe selector, batch stepper and ingredient conversion at 960 × 540 on both desktop packages.

## Title photographs

The campaign opens on the completed Hearth. From Gateway onward the latest save changes the view to Harrier. Both come from the same workshop and vehicles in the Ground Crew checkpoint. The six tyre contacts are verified after parking for each shot. The test adjusts daylight and camera position and never writes the colony back. The old Shearwater photograph is preserved in `art/identity/shearwater.png` outside the game export.

To recapture on a Linux workstation with Xvfb and a Vulkan driver, import the project, make a disposable `LF_PROFILE` under `/tmp/lf-` with the Ground Crew save as `quick.lfc`, and run the following commands from the project root. Review the two frames before encoding them. Menus, type and the foreground shadow remain live in the game.

```sh
export LF_FRAMES="$PWD/build/frontier/title"
mkdir -p "$LF_FRAMES"
xvfb-run -a -s '-screen 0 2560x1440x24' tools/lf --resolution 2560x1440 --single-threaded-scene --rendering-method forward_plus --audio-driver Dummy --fixed-fps 60 -s tests/frontier/key_art.gd -- --quality=high --keep-window
tools/lf --headless -s art/ui/inspection_assets.gd -- --title "$LF_FRAMES/arrival.png" "$LF_FRAMES/flight.png"
tools/lf --headless --import
```

## Programme insignia

The ten original mission patches in `assets/identity/insignia.svg` follow the campaign from First Breath to Free play. They share the 240-unit square, warm thread colour and deep border of the flight badge. Each represents a job or place in the game, including the Foundations gantry, the crystal seam and the two relay masts. Edit the paths directly in the SVG. Godot imports a 5 × 2 sheet at 480 px per patch. `Programme.patch` adds the Apogee serial in game so the same art can appear at small scale on the index and larger scale on the colony archive.
