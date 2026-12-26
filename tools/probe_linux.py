#!/usr/bin/env python3
"""Play an exported Linux game via its window inside a disposable X server."""

import argparse
import ctypes as ct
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
from package import FATAL, architecture, renderer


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


def play(launcher, out, mode="eva"):
    # Called only from the new xvfb-run child below. Every path is private.
    data = out / "data"
    env = dict(os.environ, XDG_CONFIG_HOME=str(out / "config"), XDG_CACHE_HOME=str(out / "cache"),
               XDG_DATA_HOME=str(data))
    command = [str(launcher), "--verbose", "--windowed", "--resolution", "960x540", "--display-driver", "x11",
               "--disable-vsync", "--audio-driver", "Dummy", "--fixed-fps", "6",
               "--max-physics-steps-per-frame", "20", "--", "--keep-window", "--quality=low"]
    save = data / "godot/app_userdata/Lunar Frontier/colonies/quick.lfc"

    def shot(tag):
        target = out / f"{tag}.png"
        subprocess.run(["import", "-window", "root", str(target)], check=True, timeout=12)
        print("View", target, flush=True)

    def fly(keys, game):
        # Both milestones write rotating autosaves through the ordinary
        # archive. Observe those writes to tolerate very slow renderers.
        start = save.parent / "auto1.lfc"
        landed = save.parent / "auto2.lfc"
        if start.exists() or landed.exists():
            raise RuntimeError("Expected a fresh profile with only the gallery quicksave")
        keys.press("e")
        time.sleep(3.)
        shot("desk")
        keys.press("Return")
        time.sleep(2.)
        shot("authorise")
        deadline = time.monotonic() + 30
        while game.poll() is None and time.monotonic() < deadline and not start.exists():
            keys.press("Return")
            time.sleep(1.)
        if not start.exists():
            raise RuntimeError("No launch autosave. See the desk and authorisation views")
        shot("commit")
        # Leave the full flight running. Avoid all keys, including Skip.
        deadline = time.monotonic() + 1800
        frame, next_view = 0, time.monotonic() + 7.
        while game.poll() is None and time.monotonic() < deadline and not landed.exists():
            if time.monotonic() >= next_view:
                shot(f"flight-{frame:03d}")
                frame += 1
                next_view = time.monotonic() + 12.
            time.sleep(.4)
        if not landed.exists():
            raise RuntimeError("No return autosave from the exported game")
        time.sleep(2.)
        shot("free-play")

    def visit(resume, log):
        def save_game(after=0):
            deadline = time.monotonic() + 240
            while time.monotonic() < deadline and game.poll() is None:
                keys.press("F5")
                time.sleep(2.)
                if save.exists() and save.stat().st_mtime_ns > after and save.stat().st_size > 48:
                    return save.stat().st_mtime_ns
            raise RuntimeError("Quick save did not arrive")

        with log.open("w") as target:
            game = subprocess.Popen(command, env=env, cwd=launcher.parent, stdout=target, stderr=subprocess.STDOUT)
        try:
            keys = Keys(game)
            time.sleep(3.)
            opening = {"eva": "title", "departure": "gallery-slot", "depot": "depot-slot"}
            shot("continue" if resume else opening[mode])
            if resume or mode != "eva":
                previous = save.stat().st_mtime_ns
                keys.press("Return")
                current = save_game(previous)
                time.sleep(4.)
                current = save_game(current)
                if mode == "depot":
                    time.sleep(4.)
                if resume:
                    shot("restored")
                elif mode == "depot":
                    shot("unloaded")
                    keys.press("e")
                    time.sleep(2.)
                    # Cycle from station to pack to rover, without transferring cargo.
                    keys.press("x")
                    keys.press("x")
                    time.sleep(2.)
                    shot("depot")
                    keys.press("Escape")
                    time.sleep(1.5)
                    save_game(current)
                else:
                    shot("gallery")
                    fly(keys, game)
                    save_game(current)
            else:
                keys.press("Return")
                time.sleep(1.)
                shot("mode")
                keys.press("Return")
                keys.press("Return")
                previous = save_game()
                # Wait for the opening transition before photographing the hatch.
                time.sleep(4.)
                previous = save_game(previous)
                shot("inside")
                keys.press("e")
                keys.press("w", True)
                # The first EVA milestone is saved just beyond the ramp.
                deadline = time.monotonic() + 180
                while time.monotonic() < deadline and game.poll() is None:
                    time.sleep(1.)
                    if list(save.parent.glob("auto*.lfc")):
                        break
                keys.press("w", False)
                save_game(previous)
                shot("surface")
            keys.press("Escape")
            time.sleep(1.6)
            prefix = "second-" if resume else ""
            shot(prefix + "pause")
            # Give the software renderer a frame between distinct actions.
            for action in ["Up", "Return", "Right"]:
                keys.press(action)
                time.sleep(1.25)
            shot(prefix + "quit")
            keys.press("Return")
            try:
                status = game.wait(timeout=60)
            except subprocess.TimeoutExpired:
                shot(prefix + "timeout")
                raise
        finally:
            if game.poll() is None:
                game.terminate()
                game.wait(timeout=15)
        report = log.read_text(encoding="utf-8", errors="replace")
        if status or FATAL.search(report):
            raise RuntimeError(f"Native exit code {status}. Inspect {log}")
        print("Exited via the menu. Native save", save, flush=True)

    visit(False, out / "engine.log")
    shutil.copyfile(save, out / "before.lfc")
    visit(True, out / "second.log")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    source = parser.add_mutually_exclusive_group()
    source.add_argument("--departure-from", type=Path, metavar="STEP",
                        help="launch from a passed campaign replay's 47-window_seat directory")
    source.add_argument("--depot-from", type=Path, metavar="STEP",
                        help="inspect an unloaded rover from 29-return_glass or 36-pit_road")
    args = parser.parse_args()
    launcher = args.folder.resolve() / "LunarFrontier.x86_64"
    architecture("Linux", launcher)
    out = Path(tempfile.mkdtemp(prefix="lf-native-"))
    print("Testing", launcher, "in", out, flush=True)
    mode = "eva"
    if args.departure_from or args.depot_from:
        import campaign
        mode = "departure" if args.departure_from else "depot"
        step = (args.departure_from or args.depot_from).resolve()
        choices = ("window_seat",) if args.departure_from else ("return_glass", "pit_road")
        if campaign.prior(step) not in [campaign.LEGS.index(leg) + 1 for leg in choices]:
            parser.error(f"Expected a verified campaign checkpoint from {', '.join(choices)}")
        colony = out / "data" / campaign.COLONIES
        colony.mkdir(parents=True)
        shutil.copyfile(campaign.slot(step), colony / "quick.lfc")
        if mode == "depot":
            shutil.copyfile(colony / "quick.lfc", out / "delivered.lfc")
    env = dict(os.environ)
    env.pop("DISPLAY", None)
    env.pop("WAYLAND_DISPLAY", None)
    target = "from probe_linux import play, Path, sys; play(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3])"
    flags = [] if mode == "eva" else ["--" + mode]
    with renderer():
        subprocess.run(["xvfb-run", "-a", "-s", "-screen 0 960x540x24", sys.executable,
                        "-c", target, str(launcher), str(out), mode], cwd=ROOT / "tools", env=env, check=True)
    env["LF_PROFILE"] = str(out / "data")
    subprocess.run([ROOT / "tools/lf", "--headless", "-s", ROOT / "tools/probe_save.gd", "--", out / "before.lfc", *flags],
                   cwd=ROOT, env=env, check=True, timeout=60)


if __name__ == "__main__":
    main()
