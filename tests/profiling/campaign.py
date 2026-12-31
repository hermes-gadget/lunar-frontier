#!/usr/bin/env python3
"""Exercise the five packaged scenes without ever opening a real profile."""
import argparse
import csv
import json
import os
from pathlib import Path
import struct
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
CASES = ("habitat", "factory", "construction", "crossing", "ignition")
SCENARIOS = dict(zip(CASES, ("transfer_fuel", "transfer_order", "transfer_order", "ore_express", "transfer_fuel")))


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def visit(profile, args):
    data = profile / "data"
    home = data / "godot/app_userdata/Lunar Frontier 3"
    slots = home / "colonies"
    slots.mkdir(parents=True)
    (home / "flight-options.json").write_text('{"cap":30,"music":5,"ui_scale":115}\n', encoding="utf8")
    # Real header and padding trigger 1.x retirement on an ordinary game start.
    # A benchmark must leave both the old generations and unknown files alone.
    for name in ("quick.lfc", "auto1.lfc", "slot1.lfc", "slot1.lfc.previous", "quick.lfc.part"):
        (slots / name).write_bytes(struct.pack("<II40x", 0x4C465231, 1) + name.encode())
    (slots / "unknown.lfc").write_bytes(b"unknown")

    def player_data():
        return {p: (p.stat().st_mtime_ns, p.read_bytes()) for p in home.rglob("*")
                if p.is_file() and ("colonies" in p.parts or p.name == "flight-options.json")}

    before = player_data()
    env = dict(os.environ, XDG_DATA_HOME=str(data), XDG_CONFIG_HOME=str(profile / "config"),
               XDG_CACHE_HOME=str(profile / "cache"), LF_PROFILE=str(data), LF_CACHE=str(profile))
    command = [str(args.game.resolve()), "--single-threaded-scene", "--audio-driver", "Dummy", "--fixed-fps", "60"]
    if args.capture:
        command += ["--windowed", "--resolution", "1280x720", "--disable-vsync",
                    "--rendering-method", "gl_compatibility"]
    else:
        command += ["--headless", "--disable-render-loop"]
    command += ["--", "--benchmark=low", "--keep-window"]
    if not args.full:
        command.append("--benchmark-smoke")
    if args.capture:
        command.append("--benchmark-captures")
    log = profile / "engine.log"
    with log.open("w") as f:
        run = subprocess.run(command, cwd=args.game.resolve().parent, env=env, stdout=f,
                             stderr=subprocess.STDOUT, timeout=1800)
    output = log.read_text(errors="replace")
    require(run.returncode == 0 and "LF_COMPLETE " in output and "LF_INCOMPLETE " not in output,
            f"Runner exited {run.returncode}\n{output[-2500:]}")
    for bad in ("SCRIPT ERROR", "ERROR:", "leaked at exit"):
        require(bad not in output, output[max(0, output.find(bad)-100):output.find(bad)+600])
    require(before == player_data(), "Benchmark changed a player slot or setting")
    paths = list((home / "benchmarks").glob("*/results.json"))
    require(len(paths) == 1, f"Expected one report, found {paths}")
    report = json.loads(paths[0].read_text(encoding="utf8"))
    require(report["complete"] and report["validation_only"] and report["route"] == "south_pole_v2",
            "Unexpected completion, validation or route flag")
    require(report["display"]["cap"] == 0 and report["smoke"] != args.full, "Wrong timing mode")
    require(tuple(report["order"]) == CASES, "Missing expansion scenes")
    for key in CASES:
        result = report["results"][key]
        game = result["game"]
        require(game["crew"] == 3 and game["source"] == SCENARIOS[key] and game["seed"] == 115810,
                f"{key} used the wrong colony")
        require(game["seconds_simulated"] > 0, f"Simulation stalled at {key}")
        with (paths[0].parent / (key + ".csv")).open(newline="") as f:
            rows = list(csv.DictReader(f))
        require(len(rows) == result["frame_ms"]["samples"] and len(rows) >= 8, f"Missing samples at {key}")
        require(all(r["scene"] == key and float(r["frame_ms"]) > 0 for r in rows), f"Corrupt {key} samples")
        if args.capture:
            image = paths[0].parent / (key + ".png")
            require(image.is_file() and image.stat().st_size > 10000, f"Missing capture at {key}")
        if key == "habitat":
            require(game["breathable"], "Habitat is in vacuum")
        elif key == "factory" and args.full:
            require(game["new_parcels"] > 0, "No workshop output")
        elif key == "construction":
            require(game["new_arrays"] == (8 if args.full else 1), "Incomplete array")
        elif key == "crossing":
            require(game["rail_m"] > (900 if args.full else .02), "No railway traversal")
        elif key == "ignition":
            require(game["launch_active"] and game["flight_seconds"] > 0, "No Mars tanker")
            if args.full:
                require(game["ignited"], "Sequence ended before ignition")
        print(key, len(rows), "samples", round(game["seconds_simulated"], 2), "simulated seconds")
    print("Verified five scenes, samples and untouched profile.", paths[0] if args.output else "")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--game", type=Path, default=ROOT / "tools/lf", help="Linux binary or source launcher")
    parser.add_argument("--full", action="store_true", help="Run the entire fixed-clock sequence")
    parser.add_argument("--capture", action="store_true", help="Use a display and collect Low images")
    parser.add_argument("--output", type=Path, help="Keep logs and captures in a NEW isolated folder")
    args = parser.parse_args()
    if args.output:
        args.output = args.output.resolve()
        args.output.mkdir(parents=True)
        visit(args.output, args)
    else:
        with tempfile.TemporaryDirectory(prefix="lf-profiler-") as path:
            visit(Path(path), args)


if __name__ == "__main__":
    main()
