#!/usr/bin/env python3
"""Start a copy of one recorded Lunar Frontier checkpoint in a new Linux profile."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent


def prepare(folder, number):
    record = json.loads((folder / "journey.json").read_text(encoding="utf-8"))
    legs = record["checkpoints"]
    if not 1 <= number <= len(legs):
        raise ValueError(f"Choose a chapter between 1 and {len(legs)}.")
    slot = folder / f"checkpoints/{number:03}.lfc"
    data = slot.read_bytes()
    if hashlib.sha256(data).hexdigest() != legs[number - 1]["output"]:
        raise ValueError("The checkpoint does not match the expedition log.")
    # mkdtemp gives the run its own 0700 directory, even with parallel launches.
    # Leave it in place so that the player can recover a new save after quitting.
    temp = Path(tempfile.mkdtemp(prefix=f"lunar-chapter-{number:03}-")).resolve()
    colony = temp / "data/godot/app_userdata/Lunar Frontier 3/colonies"
    colony.mkdir(parents=True)
    (colony / "quick.lfc").write_bytes(data)
    env = dict(os.environ)
    for kind in ("data", "cache", "config", "state"):
        target = temp / kind
        target.mkdir(exist_ok=True)
        env[f"XDG_{kind.upper()}_HOME"] = str(target)
    return temp, env


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("chapter", type=int)
    parser.add_argument("game", type=Path, help="Path to your Linux build or LunarFrontier.x86_64")
    parser.add_argument("--compatibility", action="store_true", help="Use the OpenGL renderer")
    args = parser.parse_args()
    if sys.platform != "linux":
        parser.error("Isolated play requires Linux. The log itself opens on all platforms.")
    game = args.game.expanduser()
    if game.is_dir():
        game /= "LunarFrontier.x86_64"
    game = game.resolve()
    if game.name != "LunarFrontier.x86_64" or not game.is_file() or not os.access(game, os.X_OK):
        parser.error("Choose the executable in an extracted Linux package.")
    if not (game.parent / "LunarFrontier.pck").is_file():
        parser.error("Keep LunarFrontier.pck beside the executable.")
    if (game.parent / "_sc_").exists() or (game.parent / "._sc_").exists():
        parser.error("Use an unmodified package with normal application data paths.")
    try:
        temp, env = prepare(HERE, args.chapter)
    except (OSError, IndexError, KeyError, ValueError) as exc:
        parser.error(str(exc))
    print("Select Continue at the title screen. This is a separate temporary profile.", flush=True)
    print("Any new saves will be under", temp / "data", flush=True)
    options = ["--rendering-method", "gl_compatibility"] if args.compatibility else []
    return subprocess.run([game, *options], env=env, cwd=game.parent, check=False).returncode


if __name__ == "__main__":
    sys.exit(main())
