#!/usr/bin/env python3
"""Replay a campaign by player input, taking a restorable copy at every stop.

Uses the source project. Godot gets a new, private XDG data directory per leg.
An optional --capture STEP/FRAME request draws just that leg on X11.
"""
from __future__ import annotations

import argparse
import hashlib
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
COLONIES = Path("godot/app_userdata/Lunar Frontier 3/colonies")
# Each script drives through the preceding section when run fresh. On a
# continuation it presses Continue and operates the next piece of machinery.
LEGS = """
haul second_order first_watch provision_board long_road
power_line second_haul road_shift signing ice_service dual_feed third_order
basalt ridge_mine ridge_return air_order nursery sam_watch
night_power lander_pickup fission_route reactor long_shadow
spur ilmenite return_spur glass silica return_glass tracking noor
flight_tools cryogenics pantry_run south_gate pit_road backstock
range_hardware first_consignment propellant high_line power_stop
commission_apron east_shelf second_manifest bring_cold window_seat halcyon
""".split()
# Stable, named review points in campaign order. Keep dynamic wait counts
# and condition-dependent recovery actions out of the visual contract.
GALLERY = """
earth+threshold+back_at_base docked watch_restored inez_watch lab_power
ice_belt turnaround watch_start departure bay_receipt merge_live basalt_need
ridge_sight basalt_taken basalt_received watch_start sam_report new_arrival
after_harvest crate_loaded fission_way_sight radiators optics
spur_sight stock+precious receive_ilmenite glass_sight crystalline receive_silica field_receipt+tracking flight_lead
cold_bill all_tools second_tray spur_end receive_ilmenite rack_space
flight_bill+range_kit rated_mass cryogens_bill transmission_sight linked_east
rated_dry pressurised cold_weight rated_liquid ready commit+plume+dock+burn+free_play+restored
""".split()
assert len(GALLERY) == len(LEGS)
FLAGS = {"second_order": ["--at-door"]}
FAIL = re.compile(r"^(?:SCRIPT ERROR|ERROR|SHADER ERROR|USER ERROR):|Leaked instance", re.M)
RESULT = re.compile(r"^.*?Checks\s+(\d+)\s+Errors\s+0\s*$", re.M)


def slot(folder: Path) -> Path:
    return folder / "profile" / COLONIES / "quick.lfc"


def digest(folder: Path) -> str:
    return hashlib.sha256(slot(folder).read_bytes()).hexdigest()


def prior(folder: Path) -> int:
    record = json.loads((folder / "passed.json").read_text(encoding="utf-8"))
    idx = LEGS.index(record["step"])
    if record["quick"] != digest(folder) or record["through"] != LEGS[:idx + 1]:
        raise ValueError("The selected checkpoint or the path leading to it has changed")
    return idx + 1


def run(leg: str, folder: Path, source: Path | None, frames: list[str], quality: str) -> int:
    script = f"tests/visual/{leg}.gd"
    profile = folder / "profile"
    profile.mkdir(parents=True)
    env = dict(os.environ, LF_PROFILE=str(profile))
    if source:
        origin = slot(source).parent
        destination = profile / COLONIES
        destination.mkdir(parents=True)
        for save in origin.glob("*.lfc*"):
            if save.is_file() and not save.is_symlink():
                shutil.copy2(save, destination / save.name)
    if frames:
        env["LF_TRIAL"] = script
        cmd = ["tools/replay.sh", str(folder / "captures"), "--select=" + ",".join(frames)]
    else:
        cmd = ["tools/lf", "--headless", "--fixed-fps", "60", "--single-threaded-scene",
               "--disable-render-loop", "-s", script, "--"]
    cmd.extend(["--quality=" + quality, *FLAGS.get(leg, [])])
    if source:
        cmd.append("--resume")
    print(" ".join(cmd), flush=True)
    log = folder / "input.log"
    start = time.monotonic()
    with log.open("wb") as output:
        status = subprocess.run(cmd, cwd=ROOT, env=env, stdout=output, stderr=subprocess.STDOUT)
    report = log.read_text(encoding="utf-8", errors="replace")
    results = RESULT.findall(report)
    if status.returncode or FAIL.search(report) or not results or not slot(folder).is_file():
        print("\n".join(report.splitlines()[-16:]), file=sys.stderr)
        raise ValueError(f"{leg} failed. Inspect {log}")
    for frame in frames:
        if not list((folder / "captures").glob(f"*_{frame}.png")):
            raise ValueError(f"Frame {frame} never appeared. Inspect {log}")
    seconds = round(time.monotonic() - start, 2)
    warnings = [line for line in report.splitlines() if line.startswith("WARNING:")]
    receipt = {"step": leg, "through": LEGS[:LEGS.index(leg) + 1], "source": str(source) if source else "",
               "checks": int(results[-1]), "quality": quality, "capture": frames,
               "seconds": seconds, "warnings": warnings, "quick": digest(folder)}
    (folder / "passed.json").write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    for warning in warnings:
        print(warning)
    print(f"Passed {results[-1]} checks in {seconds:g} s. Saved {folder}", flush=True)
    return int(results[-1])


def audit_gallery(chain: list[tuple[Path, dict]]) -> None:
    """Check the images requested by each original run, including extra captures."""
    try:
        from PIL import Image
    except ImportError as exc:
        raise ValueError("Install Pillow to verify the gallery PNGs") from exc

    seen: set[str] = set()
    count = 0
    for folder, record in chain:
        report = (folder / "input.log").read_text(encoding="utf-8", errors="replace")
        results = RESULT.findall(report)
        if FAIL.search(report) or not results or int(results[-1]) != record["checks"]:
            raise ValueError(f"Input log does not match {folder}")
        if not record["capture"]:
            raise ValueError(f"No graphical captures requested for {folder}")
        images = list((folder / "captures").glob("*.png"))
        for name in record["capture"]:
            matches = [p for p in images if p.stem.partition("_")[2] == name]
            if len(matches) != 1:
                raise ValueError(f"Expected one {name} capture in {folder}, found {len(matches)}")
            path = matches[0]
            with Image.open(path) as frame:
                frame.load()
                if frame.format != "PNG" or all(lo == hi for lo, hi in frame.convert("RGB").getextrema()):
                    raise ValueError(f"Blank or invalid capture at {path}")
            seen.add(hashlib.sha256(path.read_bytes()).hexdigest())
            count += 1
    print(f"Decoded {count} captures ({len(seen)} distinct files) from {len(chain)} input logs.", file=sys.stderr)


def audit(last: Path, gallery: bool = False) -> None:
    """Follow the actual quicksave chain, including any interrupted runs."""
    chain = []
    folder = last.resolve()
    for index in range(prior(folder), 0, -1):
        if prior(folder) != index:
            raise ValueError(f"Missing or unexpected predecessor of step {index + 1}")
        record = json.loads((folder / "passed.json").read_text(encoding="utf-8"))
        chain.append((folder, record))
        if bool(record["source"]) != (index > 1):
            raise ValueError(f"Bad source for {folder}")
        folder = Path(record["source"])
    chain.reverse()
    if gallery:
        audit_gallery(chain)
    complete = len(chain) == len(LEGS)
    paths = [str(slot(folder)) for folder, _ in chain]
    with tempfile.TemporaryDirectory(prefix="lf-replay-audit-") as profile:
        result = subprocess.run(
            ["tools/lf", "--headless", "-s", "tests/visual/campaign_audit.gd", "--",
             "final" if complete else "partial", *paths],
            cwd=ROOT, env=dict(os.environ, LF_PROFILE=profile), text=True,
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        )
    lines = [json.loads(line[8:]) for line in result.stdout.splitlines() if line.startswith("RECEIPT ")]
    if result.returncode or FAIL.search(result.stdout) or len(lines) != len(chain):
        raise ValueError(result.stdout[-1600:])
    for (folder, record), level in zip(chain, lines):
        level.update(step=folder.name, checks=record["checks"], quality=record["quality"])
        print(json.dumps(level))
    count = sum(line["checks"] for line in lines)
    print(f"Audited {len(lines)} campaign saves and {count} checks.", file=sys.stderr)


def main() -> None:
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--audit", type=Path, help="verify the chain through this step and report each primary save")
    cli.add_argument("--after", type=Path, help="continue from a previously passed step folder")
    cli.add_argument("--through", choices=LEGS, default=LEGS[-1])
    cli.add_argument("--quality", choices=["low", "medium", "high", "ultra"], default="low")
    cli.add_argument("--gallery", action="store_true", help="capture a review set on X11 at every step, or decode the recorded images with --audit")
    cli.add_argument("--capture", metavar="STEP/FRAME", action="append", default=[])
    opts = cli.parse_args()
    if opts.audit:
        audit(opts.audit, opts.gallery)
        return
    source = opts.after.resolve() if opts.after else None
    start = prior(source) if source else 0
    end = LEGS.index(opts.through) + 1
    if start >= end:
        cli.error("The last step must be later than the checkpoint")
    requests: dict[str, list[str]] = {}
    if opts.gallery:
        for index in range(start, end):
            requests[LEGS[index]] = GALLERY[index].split("+")
    for item in opts.capture:
        leg, _, label = item.partition("/")
        if leg not in LEGS[start:end] or not re.fullmatch(r"[a-zA-Z0-9_]+", label):
            cli.error(f"Expected STEP/FRAME on this run, got {item}")
        if label not in requests.setdefault(leg, []):
            requests[leg].append(label)
    trial = Path(tempfile.mkdtemp(prefix="lf-replay-campaign-")).resolve()
    print(f"Campaign evidence in {trial}", flush=True)
    checks = 0
    for idx in range(start, end):
        leg = LEGS[idx]
        folder = trial / f"{idx+1:02d}-{leg}"
        checks += run(leg, folder, source, requests.get(leg, []), opts.quality)
        source = folder
    print(f"Passed {end-start} steps and {checks} checks, through {opts.through}.")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError) as exc:
        sys.exit(str(exc))
