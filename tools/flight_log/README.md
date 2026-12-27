# Lunar Frontier flight log

Open `index.html` in a browser. The log works offline. The number beside a chapter is the time in the colony at the quick save. Each frame is the original PNG from that chapter. Use Left and Right to review captures and Shift with the same keys to move between chapters. Open a frame at full size with its enlargement button. You can bookmark a chapter and image together.

**Spoilers through Mars departure and the first two surface contracts.** The pilot followed a scripted path from an empty Landing Bench using ordinary resources, standard recipes, player inputs and accelerated shifts. Each chapter used the preceding quick save in a new process. These are real saves from the build recorded in the log. Some menus and guidance have changed since then. The colony clock does not measure a new player's real time.

## Fly from a checkpoint on Linux

Extract this entire archive and a compatible 2.0 Linux package to separate folders. From this folder run the following with Python 3.10 or later. Replace the last argument with your own extracted game directory.

```sh
python3 replay.py 123 "../LunarFrontier-Linux-x86_64"
```

Select **Continue** on the title screen. Each launch starts a fresh temporary profile and prints its location. Keep that directory if you want to retain a new save. Temporary storage may be cleared on reboot. This tool reads only the checkpoint you chose and copies it into an empty profile. It does not install anything in the regular colony folder. The native game still has to be present. Use only a release and log you trust.

- **001** opens just after breathing inside Hearth. Choose a seam for the first industrial line.
- **052** stops at Northglass before the descent. Inspect the rover cargo before approaching the gallery.
- **123** has the third tanker fuelled. Inspect the pad and authorise the launch from the field desk.
- **124** resumes after Mars departure. Visit Programme for surface work.

The desktop launcher is for Linux only. The viewer and its receipts work on Windows too. Do not copy these saves over a live colony. Normal 2.0 launches remove recognised 1.x slots and their recovery copies from the profile being used.

## Rebuild from a complete campaign

In the game repository, after recording a campaign using `tools/frontier.py`, run the following with a new output directory.

```sh
tools/lf --headless -s tools/audit_frontier.gd -- "$PWD/build/frontier/steady-run/report.json" --complete > build/frontier/flight-audit.log
python3 tools/flight_log/build.py build/frontier/steady-run build/frontier/flight-audit.log --dest dist
```

The generator compares each handoff and SHA-256 against the original journey report and a successful decode of the whole expedition. It checks PNG dimensions, includes every chapter capture, then reopens the ZIP and verifies every entry. On Linux run `sha256sum -c SHA256SUMS` inside the extracted log to check a copy. The hashes cover the packaged bytes. They cannot establish whether a new player will enjoy the route.
