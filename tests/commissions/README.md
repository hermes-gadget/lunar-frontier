# Engineering commissions

These fixtures test the optional projects available after departure. Each fixture supplies a known starting state. They do not measure the length or difficulty of a fresh campaign.

## Main-scene and simulation checks

From a project with the game assets imported, run the following checks. Each gets its own empty save profile.

```sh
flock /tmp/lf-heavy.lock tools/check.sh commissions/monitor commissions/works commissions/postflight commissions/gallery
```

- `monitor` checks opt-in progress, pauses, interrupted supplies, receipts, gas reserves, link geometry, thermal savings, clock interpolation, malformed saves and migration from older expeditions.
- `works` runs the fixed-step systems with the surveyed region, real dispatch and receiving logic and a supplied wheel trace. Inez needs an outward delivery of hardware and three returning mineral pallets. Sam needs a powered, supplied W03 and thermal store. Noor needs two useful, widely separated O11s. Each benefit must be reversible and leave the earned commission intact.
- `postflight` supplies a completed campaign history with two working electrical islands. The test checks that the desk hides the projects before departure and in sandbox. It then uses keyboard and controller events in the live main scene, interrupts and resumes an optical trial, fits the upgrade and checks the gain. F5 and F9 must preserve the award and its switch independently. No physical controller is required.
- `gallery` places the G01 model and its manifest collision at Departure Terrace. The field engineer walks up the ramp. The script presents zero, one, two and three earned seals from fixture records. Verify the empty sockets, sentence and full seals in the helmet views below. This is a visual assembly test, independent of the launch sequence.

## Visual replay

The replay helper manages the shared render lock, creates a new profile and uses its own virtual display. Inspect the resulting PNGs for framing, clipping and legibility. The first two commands use the preview quality preset.

```sh
LF_TRIAL=tests/commissions/postflight.gd tools/replay.sh /tmp/lf-art/commissions/watch --preview
LF_TRIAL=tests/commissions/gallery.gd tools/replay.sh /tmp/lf-art/commissions/gallery --preview
LF_TRIAL=tests/commissions/gallery.gd tools/replay.sh /tmp/lf-art/commissions/gallery-high
```

## Standalone panel checks

This command runs the board, simulation and rendering checks in a temporary project. It copies only test dependencies and uses a private Godot profile and X11 display. The `panel` fixture exercises different viewport sizes. It needs a renderer and expects a capture destination, so leave it out of the normal headless list.

```sh
flock /tmp/lf-heavy.lock python3 -B tests/commissions/check.py --works --panel
```

See [the plaque source](../../art/commissions/README.md) for mount coordinates and award node names.
