# From the bench to orbit

The films use live Godot renders of Lunar Frontier and original audio. Their MP4 files stay in the local `dist/` folder. The [gallery](GALLERY.md) shows stills from the game.

## First Breath • Expansion 2.0

A 36.8 s cut through Nadir’s landing, Hearth, a moving Kestrel, the first production line, a gallery, the Switchback and flight three. The [new gallery](GALLERY.md) includes the pressure test and the view after departure. This film contains the ending.

The [Godot recorder](../tests/frontier/field_reel.gd) follows the playable opening and reads copies of six paid [campaign checkpoints](CAMPAIGN_QA.md#reproduce-the-campaign-and-check-the-evidence). The [edit](../tools/expedition_reel.py) uses the project’s existing Ignition mix and title artwork. The captures are Medium at 1280 × 720 on the compatibility renderer. The first 1,008 frames are gameplay, including the countdown overlay. The final 96 frames are the title. Each in-shot capture is separated by two 60 Hz physics ticks. Time between shots is cut.

### Reproduce the new cut

Use Linux, Godot 4.8, the Python and FFmpeg tools listed below, and a completed run of the standard campaign. The landing and engineering shots are recorded separately from the launch. Leave time for the 1,008 exposures, especially on a software renderer.

```bash
tools/lf --headless --import
journey="$PWD/build/frontier/standard-journey"
reel="$(mktemp -d /tmp/lf-capture-XXXXXXXX)"
export OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
tools/expedition_reel.py "$reel" --capture "$journey"
tools/expedition_reel.py "$reel" --out dist
tools/expedition_reel.py --verify dist/Lunar-Frontier-First-Breath.mp4
```

The capture step checks the hash of each required save. Use `--only` with one or more group names to record a subset in fresh subdirectories. The groups are `down`, `opening`, `drive`, `road`, `line`, `cave`, `train` and `flight`. Run the script without arguments to list the exposure ranges. Keep the CSV clock with each group. The encoder writes an MP4, a JSON shot report and optional English subtitles in a separate `.en.srt` file. Verification decodes the video and audio, checks all presentation times, then compares 320 × 180 pictures within shots to flag repeated frames.

## Original campaign films

| Cut | Length | What to look for |
|---|---:|---|
| Ignition v2 | 36.8 s | Opening countdown, airlock, machinery and Kestrel, two full Tern passes, then a pause before the engine catches |
| Ignition Recut | 36.8 s | A shorter Tern pass, followed by the moving rail, lander crane and workshop. A miner replaces the second pass |
| Gameplay trailer v2 | 44.6 s | Construction and a first driverless dispatch, with Inez on the radio |
| From Shearwater to Mars | 106 s | Longer real-time views of the field tools, industry, crew and the flight through orbital transfer |

The current camera is the default for fresh renders. The delivered `Lunar-Frontier-Ignition-v2.mp4` and `Lunar-Frontier-Trailer-v2.mp4` also have copies under the default filenames without `-v2`. The [motion measurements](QA.md#freight-camera-and-ignition-recut) cover each cut.

### Reproduce the original films on Linux

Use a clean checkout. The [usual engine wrapper](../README.md) needs Godot 4.8 with the Vulkan Forward+ renderer. Install Xvfb, xauth, util-linux, Python 3.10+, NumPy, Pillow, OpenCV for Python and FFmpeg with libx264, AAC and mov_text support. Use a disk with at least 15 GB free. The images are full-size PNGs. Leave the display lock shared with any other running visual tests.

```sh
tools/lf --headless --import
frames="$(mktemp -d /tmp/lf-movie-XXXXXXXX)"
export OPENBLAS_NUM_THREADS=1
python3 tools/showcase.py "$frames" --render --all-takes --frames-only
python3 tools/teaser.py "$frames"
python3 tools/teaser.py "$frames" --recut
python3 tools/trailer.py "$frames"
python3 tools/showcase.py "$frames"
```

The first Python command renders 3,444 frames across the different source ranges. Use the same frame directory to resume an interrupted capture. The camera and vehicle replay the full path, and image capture resumes at the first incomplete frame. Use a new directory after changing assets, lighting or shot logic. The check for image headers, dimensions and end markers cannot tell two versions of the same scene apart.

If you have the original Tern footage, recapture `tern_00535.png` through `tern_00684.png` with the current camera before encoding. A separate directory of corrected images can be passed to either Ignition edit with `--tern-frames`. The camera now follows the displayed chassis through each quarter-second dispatch update. The edits keep one source frame per movie frame on this shot.

For captures from before the telescope fix, recapture `ignition_00771.png` through `ignition_00911.png` to keep Harrier clear of the eyepiece throughout the ascent.

The short films and the showcase share an image directory. The shorter cuts use extra frames around some shots, including the survey mast. The 106-second edit uses exactly 3,180 images. Omit `--all-takes` for that edit alone. To review one frame, use the same replay shell as the visual tests, for example

```sh
LF_TRIAL=tests/visual/showcase.gd LF_SIZE=1920x1080 \
    tools/replay.sh /tmp/lf-lift --quality=high --take=ignition --start=829 --length=1
```

## Ultra stills

`dist/Lunar-Frontier-Ultra-1440p.zip` includes nine original Godot PNGs and their SHA-256 checksums. [Four examples](GALLERY.md#a-closer-look-on-ultra) are available as JPEGs. The truck views sample frames 582, 629 and 676 of one drive. These are separate renders on Ultra. The films use High.

Reproduce the PNGs from the repository root on Linux after the import above. The first sample positions the camera. The following samples warm up temporal antialiasing before writing the selected frames.

```bash
stills="$(mktemp -d /tmp/lf-stills-XXXXXXXX)"
while read -r take first count frame; do
    LF_SIZE=2560x1440 LF_TRIAL=tests/visual/showcase.gd \
        tools/replay.sh "$stills" --quality=ultra --take="$take" \
        --start="$first" --length="$count" --every="$((frame-first))" --render-from="$frame" || break
done <<'SHOTS'
ramp 4 152 118
rail 175 158 273
tern 535 150 582
yard 140 118 212
watch 267 109 342
ignition 593 126 664
ignition 2460 120 2553
SHOTS
printf '%s\n' "$stills"
```

## What the films show

The [capture script](../tests/visual/showcase.gd) runs the actual game. At a fixed 60 simulation steps per second, every second step produces a 1920 × 1080 High frame. Rendering time on the development machine can greatly exceed playback time. Use the [benchmark](BENCHMARK.md) for performance measurements.

* The hatch, ramp, crane, habitat deployment and material scanner start from a new campaign. The harness sends movement, interaction and tool inputs.
* The loaded rover, mast construction, industrial base, crew quarters, field laboratory and flight use the same campaign-derived fixtures as the benchmark. From the laboratory aisle, the operator turns to watch Noor join Inez and Sam on shift. The specialists keep their saved routines. On the inventory shot the player takes one ice load off Kestrel before filming and puts it back during the shot.
* Ice, Tern, the workshop, the reactor, power lines and yard use a development camera with a moving viewpoint. The terrain, conveyor traffic, vehicle pose and operating machinery come from the game. The final flight uses the actual launch sequence.
* The long cut and first trailer play selected passages in real time. Ignition also uses speed changes, animated crops, countdown numerals and a title based on the game's patch. The quick cuts compress hours of progress.
* The soundtrack is mixed separately for the edit. In the long cut, the deck impacts follow Noor’s 32-frame walk cycle. The mix brings up the quieter industrial passages and leaves space for radio calls. The game supplies its own mechanical effects, original score and the voices of Sam, Inez and Noor. The separate Ignition music and effect stems are in [art/marketing](../art/marketing). Ignition writes an optional English `.en.srt` file next to the MP4. Keep them together to see Noor’s lines. The other two MP4s include a selectable English text track. Caption display depends on player settings.

All outputs use 30 fps H.264 in an MP4 container with stereo AAC audio at 48 kHz. The following check examines vehicle motion and verifies each frame’s presentation time, the duration of both tracks and a complete decode of picture and sound. It compares the English cues and their timing against the edit. Omit any film you did not render. Keep the matching `.en.srt` file beside each Ignition edit.

```sh
python3 tools/check_tern_motion.py --decode --frames "$frames" \
    --ignition dist/Lunar-Frontier-Ignition.mp4 \
    --recut dist/Lunar-Frontier-Ignition-Recut.mp4 \
    --trailer dist/Lunar-Frontier-Trailer.mp4 \
    --showcase dist/Lunar-Frontier.mp4
```

The motion check tracks points on the truck in a 640 × 360 copy and estimates translation at the centre of the picture. It flags a single-frame jump over ten pixels. A continuous zoom is part of the first full-length Tern shot. Review this shot at normal playback speed as well.
