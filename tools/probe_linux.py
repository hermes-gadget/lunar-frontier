#!/usr/bin/env python3
"""Play an exported Linux game via its window inside a disposable X server."""

import argparse
import ctypes as ct
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from package import FATAL, architecture, checksum, renderer


class Keys:
    """XTest input. The caller must own both the Xvfb and the target process."""

    def __init__(self, game):
        self.x = ct.CDLL("libX11.so.6")
        self.test = ct.CDLL("libXtst.so.6")
        self.x.XOpenDisplay.restype = ct.c_void_p
        self.display = ct.c_void_p(self.x.XOpenDisplay(None))
        if not self.display:
            raise RuntimeError("Cannot reach the private X server")
        for _ in range(180):
            listing = subprocess.check_output(["xwininfo", "-root", "-tree"], text=True)
            windows = re.findall(r'\s+(0x[0-9a-fA-F]+) "Lunar Frontier[^"]*".*?960x540', listing)
            if windows:
                props = subprocess.check_output(["xprop", "-id", windows[0], "_NET_WM_PID"], text=True)
                if props.strip().endswith(f"= {game.pid}"):
                    self.window = windows[0]
                    break
            if game.poll() is not None:
                raise RuntimeError("The game exited before opening a window")
            time.sleep(.4)
        else:
            raise RuntimeError(f"Window not ready on Xvfb. {listing[:400]}")
        self.x.XSetInputFocus(self.display, ct.c_ulong(int(self.window, 16)), 2, 0)
        self.x.XSync(self.display, 0)

    def press(self, key, hold=None):
        code = self.x.XKeysymToKeycode(self.display, self.x.XStringToKeysym(key.encode("ascii")))
        if not code:
            raise ValueError(key)
        for down in [1, 0] if hold is None else [int(hold)]:
            self.test.XTestFakeKeyEvent(self.display, code, down, 0)
            self.x.XSync(self.display, 0)
            time.sleep(.09)

    def right_click(self):
        for down in (1, 0):
            self.test.XTestFakeButtonEvent(self.display, 3, down, 0)
            self.x.XSync(self.display, 0)
            time.sleep(.09)


def menu_open(frame):
    if sum(min(frame[i:i+3]) > 170 and (i // 3) % 96 > 39
           for i in range(0, len(frame), 3)) > 820:
        return True
    # Craft has no orange batch action when nothing is due. An empty
    # workbench fills more than three quarters of the display. An occupied
    # one has a smaller panel and a bright action in the lower right.
    pixels = list(zip(frame[0::3], frame[1::3], frame[2::3]))
    panel = sum(17 < r < 42 and 25 < g < 49 and 27 < b < 53 and b > g > r + 4
                for r, g, b in pixels)
    action = sum(r > 205 and 83 < g < 178 and b < 105
                 for i, (r, g, b) in enumerate(pixels) if i % 96 > 68 and i // 96 > 38)
    return panel > 3950 or (panel > 2400 and action > 8)


def atlas_open(frame):
    # The atlas has an ivory header and orange map symbol. A field scan
    # changing the compass can never stand in for the actual map.
    pixels = list(zip(frame[0::3], frame[1::3], frame[2::3]))
    top = pixels[96:480]
    icon = sum(r > 190 and 75 < g < 183 and b < 120
               for i, (r, g, b) in enumerate(top) if 0 < i % 96 < 5)
    if icon < 6:
        return False
    if sum(min(rgb) > 170 for rgb in top) > 110:
        return True
    # A live suit or migration alarm occupies the ivory title area. The
    # map symbol, adjacent orange warning tile and pale surround of the
    # right-hand controls remain visible. Require all three landmarks.
    warning = sum(r > 170 and 75 < g < 183 and b < 120
                  for i, (r, g, b) in enumerate(top) if 5 <= i % 96 <= 9)
    rim = sum(min(rgb) > 170 for i, rgb in enumerate(top) if i % 96 >= 93)
    return warning >= 5 and rim >= 3


def scan_open(frame):
    # On the 960 × 540 opening EVA, a passive contact already has a teal
    # title. Only the selected return has the extra row of focus controls.
    # Look for both rows and their dark backing on the same desktop sample.
    pixels = list(zip(frame[0::3], frame[1::3], frame[2::3]))

    def strip(y, width):
        start = y * 96 + 32
        return pixels[start:start + width]

    title = strip(6, 24) + strip(7, 24)
    footer = strip(11, 29)
    teal = sum(g > 60 and g > r + 15 and g < b + 26 for r, g, b in title)
    letters = sum(min(rgb) > 42 for rgb in footer)
    backing = sum(r < b < 65 and b - g < 8 for r, g, b in strip(10, 29) + footer)
    return teal >= 7 and letters >= 10 and backing >= 30


def save_from_window(save, actions, wait_for, after=0):
    # A repeated F5 during loading can finish just after the previous poll.
    # In particular, never accept that preflight write as a free-play save.
    def stamp():
        try:
            stat = save.stat()
        except FileNotFoundError:
            return 0
        return stat.st_mtime_ns if stat.st_size > 48 else 0

    boundary = max(after, stamp())
    confirmed = 0

    def fresh():
        nonlocal confirmed
        confirmed = stamp()
        if confirmed > boundary:
            return True
        actions("F5", delay=1.25)
        return False

    wait_for(fresh, "quick-save", 360)
    return confirmed


def play(launcher, out, mode="eva", compatibility=False):
    # Only ever called from our own disposable Xvfb.
    data = out / "data"
    env = dict(os.environ, XDG_CONFIG_HOME=str(out / "config"), XDG_CACHE_HOME=str(out / "cache"),
               XDG_DATA_HOME=str(data))
    command = [str(launcher), "--verbose", "--windowed", "--resolution", "960x540", "--display-driver", "x11",
               "--disable-vsync", "--audio-driver", "Dummy", "--fixed-fps", "3" if mode == "departure" else "6",
               "--max-physics-steps-per-frame", "20", "--", "--keep-window", "--quality=low"]
    if compatibility:
        command[1:1] = ["--rendering-method", "gl_compatibility"]
    save = data / "godot/app_userdata/Lunar Frontier 3/colonies/quick.lfc"

    def picture():
        # Sample the private desktop, independently of game code or logs.
        # The software renderer may still present the last completed frame
        # for several seconds after handling a key during initial uploads.
        sample = subprocess.check_output(["import", "-window", "root", "-resize", "96x54!",
                                          "-depth", "8", "rgb:-"], timeout=12)
        if len(sample) != 96 * 54 * 3:
            raise RuntimeError("Unexpected desktop sample size")
        return sample

    def in_menu():
        return menu_open(picture())

    def capture(tag):
        target = out / f"{tag}.png"
        subprocess.run(["import", "-window", "root", str(target)], check=True, timeout=12)
        return target

    def shot(tag):
        print("View", capture(tag), flush=True)

    def actions(*sequence, delay=1.25):
        for key in sequence:
            keys.press(key)
            time.sleep(delay)

    def wait_for(predicate, description, timeout):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            if game.poll() is not None:
                raise RuntimeError(f"Game exited during {description}")
            if predicate():
                return
            time.sleep(.5)
        shot("timeout-" + description)
        raise RuntimeError(f"Timeout during {description}")

    def fly():
        # The second Orders row reviews the active flight. A cleared
        # checklist focuses Ground service, which opens launch authorisation.
        actions("Tab", delay=3.)
        wait_for(in_menu, "desk", 55)
        actions("Down", delay=2.)
        shot("desk")
        actions("Return", delay=3.)
        shot("checklist")
        actions("Return", delay=3.)
        shot("authorise")
        prior = {p: p.stat().st_mtime_ns for p in save.parent.glob("auto*.lfc")}
        actions("Return")
        wait_for(lambda: not in_menu(), "commit", 55)
        shot("commit")
        frame, next_view = 0, time.monotonic() + 7.

        def handover():
            nonlocal frame, next_view
            if time.monotonic() >= next_view:
                shot(f"flight-{frame:03d}")
                frame += 1
                next_view = time.monotonic() + 12.
            return any(p.stat().st_mtime_ns > prior.get(p, 0) for p in save.parent.glob("auto*.lfc"))

        wait_for(handover, "third-flight", 2000)
        shot("handover")

    def inspect():
        if mode == "eva":
            # Check the exact frame we keep. On a slow renderer an arbitrary
            # delay can capture the pre-scan save banner or a faded marker.
            def focused():
                target = capture("scanner")
                sample = subprocess.check_output(["convert", str(target), "-resize", "96x54!",
                                                  "-depth", "8", "rgb:-"], timeout=12)
                return scan_open(sample)

            actions("g", delay=.25)
            wait_for(focused, "scanner-focus", 55)
            print("View", out / "scanner.png", flush=True)
        else:
            actions("g", delay=4.)
            shot("scanner")
        for key, screen in [("m", "map"), ("i", "pack"), ("c", "fabricator"), ("b", "build")]:
            actions(key, delay=3. if key == "m" else .75)
            active = (lambda: atlas_open(picture())) if key == "m" else in_menu
            wait_for(active, screen, 55)
            shot(screen)
            actions("Escape", delay=1.5)
            wait_for(lambda: not active(), "leave-" + screen, 55)

    def save_game(after=0):
        return save_from_window(save, actions, wait_for, after)

    for resume in (False, True):
        prefix = "second-" if resume else ""
        log = out / (prefix + "engine.log")
        with log.open("w") as target:
            game = subprocess.Popen(command, env=env, cwd=launcher.parent, stdout=target, stderr=subprocess.STDOUT)
        try:
            keys = Keys(game)
            wait_for(lambda: max(picture()) > 185, "first-frame", 90)
            time.sleep(1.)
            shot("continue" if resume else "title")
            if resume or mode != "eva":
                previous = save.stat().st_mtime_ns
                actions("Return")
                current = save_game(previous)
                time.sleep(2.)
                shot("restored" if resume else "settlement")
                if not resume:
                    if mode == "departure":
                        fly()
                    else:
                        inspect()
                save_game(current)
                if mode == "departure" and not resume:
                    time.sleep(2.)
                    shot("free-play")
                    # A live order receipt consumes Escape. Dismiss it
                    # with its own Back control before requesting Pause.
                    keys.right_click()
                    time.sleep(1.5)
            else:
                actions("Return")
                shot("mode")
                actions("Return", "Return")
                shot("districts")
                actions("Return", "Return")
                wait_for(lambda: (save.parent / "auto1.lfc").exists(), "landing", 460)
                time.sleep(1.5)
                shot("landing")
                landed = save_game()
                shutil.copyfile(save, out / "landed.lfc")
                inspect()
                # Confirm two separate save frames before releasing the
                # movement key. The actor needs more than a single tick.
                keys.press("w", True)
                try:
                    moving = save_game(landed)
                    time.sleep(3.)
                    moving = save_game(moving)
                finally:
                    keys.press("w", False)
                time.sleep(4.)
                save_game(moving)
                shot("surface")
            actions("Escape", delay=3.)
            shot(prefix + "pause")
            actions("Up", "Return", "Right")
            shot(prefix + "quit")
            keys.press("Return")
            status = game.wait(timeout=60)
        finally:
            if game.poll() is None:
                game.terminate()
                game.wait(timeout=15)
        report = log.read_text(encoding="utf-8", errors="replace")
        if status or FATAL.search(report) or "leaked at exit" in report:
            raise RuntimeError(f"Native exit code {status}. Inspect {log}")
        print("Exited via the menu. Native save", save, flush=True)
        if not resume:
            shutil.copyfile(save, out / "before.lfc")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    source = parser.add_mutually_exclusive_group()
    source.add_argument("--departure-from", type=Path, metavar="CHAPTER",
                        help="Launch from the verified transfer_fuel chapter")
    source.add_argument("--settlement-from", type=Path, metavar="CHAPTER",
                        help="Inspect a verified on-foot expedition checkpoint")
    parser.add_argument("--compatibility", action="store_true", help="Use GL for software QA")
    parser.add_argument("--output", type=Path, help="Create a new directory for the private run")
    args = parser.parse_args()
    launcher = args.folder.resolve() / "LunarFrontier.x86_64"
    architecture("Linux", launcher)
    if args.output:
        out = args.output.resolve()
        out.mkdir(parents=True)
    else:
        out = Path(tempfile.mkdtemp(prefix="lf-native-"))
    print("Testing", launcher, "in", out, flush=True)
    mode = "eva"
    if args.departure_from or args.settlement_from:
        chapter = (args.departure_from or args.settlement_from).resolve()
        mode = "departure" if args.departure_from else "settlement"
        if mode == "departure" and chapter.name != "transfer_fuel":
            parser.error("Choose a completed transfer_fuel chapter")
        journey = json.loads((chapter.parent / "report.json").read_text(encoding="utf8"))
        slot = chapter / "quick.lfc"
        known = {row["chapter"]: row["output"] for row in journey["legs"]}
        if chapter.name not in known or checksum(slot) != known[chapter.name]:
            parser.error("Checkpoint differs from the verified expedition report")
        colony = out / "data/godot/app_userdata/Lunar Frontier 3/colonies"
        colony.mkdir(parents=True)
        shutil.copyfile(slot, colony / "quick.lfc")
        shutil.copyfile(slot, out / "supplied.lfc")
    env = dict(os.environ)
    env.pop("DISPLAY", None)
    env.pop("WAYLAND_DISPLAY", None)
    target = "from probe_linux import play, Path, sys; play(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3], sys.argv[4] == 'gl')"
    with renderer():
        subprocess.run(["xvfb-run", "-a", "-s", "-screen 0 960x540x24", sys.executable,
                        "-c", target, str(launcher), str(out), mode, "gl" if args.compatibility else "native"],
                       cwd=ROOT / "tools", env=env, check=True)
    env["LF_PROFILE"] = str(out / "data")
    subprocess.run([ROOT / "tools/lf", "--headless", "-s", ROOT / "tools/probe_save.gd", "--", out, mode],
                   cwd=ROOT, env=env, check=True, timeout=60)


if __name__ == "__main__":
    main()
