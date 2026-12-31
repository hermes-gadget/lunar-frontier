#!/usr/bin/env python3
"""Replay contiguous player journeys across cold starts. Preserve the evidence."""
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
SAVE = Path("godot/app_userdata/Lunar Frontier 3/colonies/quick.lfc")
LEGS = {
    "hearth": ("field_run", []),
    "line": ("foundations", []),
    "storey": ("upper_deck", ["--from-line"]),
    "order": ("rover_order", []),
    "foundry": ("foundry", []),
    "workcell": ("workcell", []),
    "assembly": ("assembly", []),
    "rollout": ("rollout", []),
    "survey": ("survey_drive", []),
    "heavy": ("heavy", []),
    "quarters": ("quarters", []),
    "shore": ("life_support", []),
    "provisions": ("provision", []),
    "trail": ("ice_trail", []),
    "ice": ("frozen", []),
    "haul": ("first_load", []),
    "return": ("homeward", []),
    "treatment": ("treatment", []),
    "water": ("waterworks", []),
    "shadow": ("shadow_shift", []),
    "kit": ("tern_kit", []),
    "resupply": ("kit_delivery", []),
    "service": ("first_service", []),
    "roster": ("roster", []),
    "cultivation": ("cultivation", []),
    "research": ("research_wing", []),
    "optics": ("spectrometer", []),
    "discovery": ("discovery", []),
    "remodel": ("lab_remodel", []),
    "study": ("analysis_bench", []),
    "reclamation": ("reclamation", []),
    "relays": ("relays", []),
    "outfit": ("west_kit", []),
    "bench_road": ("west_trail", ["--bench"]),
    "ridge_road": ("west_trail", ["--ridge"]),
    "west": ("west_trail", []),
    "ilmenite": ("west_mine", []),
    "alloy_load": ("west_load", []),
    "east_ridge": ("eastbound", ["--ridge"]),
    "east_bench": ("eastbound", ["--bench"]),
    "yard_return": ("eastbound", []),
    "shields": ("shields", []),
    "medical": ("medical", []),
    "clinic": ("recovery_room", []),
    "packing": ("packing", []),
    "outcrops": ("field_supply", []),
    "drive_parts": ("survey_works", []),
    "borer": ("survey_load", []),
    "pack_rover": ("rim_pack", []),
    "apron": ("east_drive", ["--east=650"]),
    "escarpment": ("east_drive", ["--east=1550"]),
    "crossing": ("east_drive", ["--east=2850"]),
    "east_bowl": ("east_drive", ["--east=4250"]),
    "lowland": ("east_drive", ["--east=5650"]),
    "foothills": ("east_drive", ["--east=6750"]),
    "northglass": ("east_drive", ["--east=7550"]),
    "descent": ("east_rig", ["--mouth"]),
    "drive_test": ("east_rig", []),
    "nickel": ("gallery_ore", ["--first"]),
    "relocate": ("gallery_ore", []),
    "zircon": ("gallery_ore", ["--second"]),
    "ore_deck": ("return_ore", []),
    "uphill": ("return_ore", ["--west=6750"]),
    "desert": ("return_ore", ["--west=5650"]),
    "back_bowl": ("return_ore", ["--west=4250"]),
    "cross_home": ("return_ore", ["--west=2850"]),
    "westbound": ("return_ore", ["--west=1550"]),
    "near_rim": ("return_ore", ["--west=650"]),
    "east_gate": ("return_ore", ["--west=177"]),
    "unload_ore": ("separation", ["--stores"]),
    "separator": ("separation", []),
    "smelting": ("separation", ["--process"]),
    "bits": ("separation", ["--shipment"]),
    "core_parts": ("industrial_grid", []),
    "heat_pipes": ("industrial_grid", ["--pipe"]),
    "first_core": ("industrial_grid", ["--first"]),
    "twin_cores": ("industrial_grid", ["--second"]),
    "intertie": ("intertie", []),
    "quarry_kit": ("quarry", []),
    "basalt_pit": ("pit", []),
    "stone_belt": ("stone_belt", []),
    "stone_power": ("stone_power", []),
    "stone_delivery": ("stone_delivery", []),
    "dewar": ("dewar", []),
    "cold_fit": ("cold_fit", []),
    "liquefier": ("liquefier", []),
    "cold_start": ("cold_start", []),
    "cold_storage": ("cold_storage", []),
    "polymer": ("polymer", []),
    "film_stock": ("film_stock", []),
    "avionics": ("avionics", []),
    "flight_racks": ("flight_racks", []),
    "silica_kit": ("silica_kit", []),
    "northern_glass": ("northern_glass", []),
    "glass_trunk": ("glass_trunk", []),
    "glass_power": ("glass_power", []),
    "glass_delivery": ("glass_delivery", []),
    "orbital_works": ("orbital_works", []),
    "cold_overflow": ("cold_overflow", []),
    "orbital_shift": ("orbital_shift", []),
    "integration_hall": ("integration_hall", []),
    "launch_bench": ("launch_bench", []),
    "upper_intake": ("upper_intake", []),
    "tanker_tooling": ("tanker_tooling", []),
    "tanker_shift": ("tanker_shift", []),
    "ground_crew": ("ground_crew", []),
    "harrier": ("harrier", []),
    "switchyard_order": ("switchyard_order", []),
    "switchyard_shift": ("switchyard_shift", []),
    "switchyard": ("switchyard", []),
    "lineman": ("lineman", []),
    "pass_signals": ("traction", []),
    "west_line": ("traction", ["--west"]),
    "high_wire": ("high_wire", []),
    "grid_return": ("high_wire", ["--return"]),
    "rail_parts": ("rail_parts", []),
    "rail_delivery": ("rail_parts", ["--deliver"]),
    "ore_express": ("west_line", []),
    "ore_arrival": ("west_line", ["--arrive"]),
    "service_order": ("turnaround", []),
    "filter_return": ("turnaround", ["--filters"]),
    "service_tanker": ("turnaround", ["--dry"]),
    "service_fuel": ("turnaround", ["--fuel"]),
    "repeat_service": ("turnaround", ["--second"]),
    "transfer_order": ("turnaround", []),
    "transfer_tanker": ("turnaround", ["--dry"]),
    "transfer_fuel": ("turnaround", ["--fuel"]),
    "mars_departure": ("turnaround", ["--third"]),
    "rover_contract": ("after_mars", []),
    "rover_handover": ("after_mars", ["--hand-in"]),
    "shield_contract": ("after_mars", []),
    "shield_handover": ("after_mars", ["--hand-in"]),
}
OPTIONAL = {"discovery", "remodel", "study", "reclamation"}
FAILURE = re.compile(r"^(?:ERROR:|SCRIPT ERROR:|FAIL |ABORTED)|Leaked instance", re.M)
SIDE_TRIPS = {
    "line": ("duplicate_line",),
    "rollout": ("ride_pin", "road_test", "roadside"),
    "provisions": ("cornering",),
    "optics": ("stock_finder",),
    "ilmenite": ("haul",),
    "transfer_tanker": ("gas_relief",),
}


def digest(save):
    return hashlib.sha256(save.read_bytes()).hexdigest()


def run_leg(name, previous, out, config, opening=None):
    trial, flags = opening or (("inspection", ["--keep-window"]) if config.review else LEGS[name])
    chapter = out / name
    chapter.mkdir()
    command = ["tools/lf", "--single-threaded-scene", "--audio-driver", "Dummy", "--fixed-fps", "60"]
    if config.quality == "headless":
        command += ["--headless", "--disable-render-loop"]
    else:
        if not os.environ.get("DISPLAY"):
            command[:0] = ["xvfb-run", "-a", "-s", "-screen 0 1920x1080x24"]
        command += ["--rendering-method", "gl_compatibility" if config.quality == "low" else "forward_plus"]
        if config.review:
            command += ["--windowed", "--resolution", "1600x900", "--disable-vsync", "--disable-render-loop"]
    command += ["-s", f"tests/frontier/{trial}.gd", "--"]
    if config.quality in ("headless", "low"):
        command.append("--preview")
    if config.quality != "headless":
        command.append("--quality=" + config.quality)
    command += flags
    log = chapter / "session.log"
    print(f"Playing {name} · {log}", flush=True)
    start = time.monotonic()
    with tempfile.TemporaryDirectory(prefix="lf-replay-", dir="/tmp") as profile:
        save = Path(profile) / SAVE
        if previous:
            save.parent.mkdir(parents=True)
            shutil.copyfile(previous, save)
        env = dict(os.environ, LF_PROFILE=profile, LF_FRAMES=str(chapter))
        with log.open("w") as stream:
            result = subprocess.run(command, cwd=ROOT, env=env, stdout=stream, stderr=subprocess.STDOUT)
        text = log.read_text(errors="replace")
        check = re.search(r"Frontier integration\s+(\d+) checks\s+0 failures", text)
        if result.returncode or not check or FAILURE.search(text) or not save.exists():
            sys.exit(f"{name} did not complete. See {log}.\n" + "\n".join(text.splitlines()[-12:]))
        checkpoint = chapter / "quick.lfc"
        shutil.copyfile(save, checkpoint)
    count = len(list(chapter.glob("*.png")))
    if config.quality != "headless" and not count:
        sys.exit(f"No screenshots written. See {log}.")
    entry = dict(chapter=name, command=command, checks=int(check.group(1)), images=count,
                 input=digest(previous) if previous else None, output=digest(checkpoint),
                 wall_seconds=round(time.monotonic() - start, 2),
                 warnings=[line for line in text.splitlines() if line.startswith("WARNING:")])
    if trial == "field_run":
        world_seed = re.search(r"FIELD SEED\s+(\d+)", text)
        performance = re.search(r"SIMULATION TIME\s+([\d.]+) s / WALK ([\d.]+) m", text)
        if not world_seed or not performance:
            sys.exit(f"Missing landing telemetry. See {log}.")
        entry.update(seed=int(world_seed[1]), elapsed=round(float(performance[1]), 2),
                     walked=round(float(performance[2]), 2))
    print(f"Passed {entry['checks']} checks · {count} frames · {entry['wall_seconds']} s", flush=True)
    return checkpoint, entry


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--quality", choices=["headless", "low", "high"])
    source_option = parser.add_mutually_exclusive_group()
    source_option.add_argument("--review", type=Path, help="Capture stills at an existing journey's saved chapters")
    source_option.add_argument("--resume", type=Path, help="Continue from the last verified chapter of an earlier journey")
    source_option.add_argument("--branches", type=Path, help="Run independent side trips from verified campaign saves")
    source_option.add_argument("--landings", action="store_true",
                               help="Play two independent opening routes in each of the five districts")
    parser.add_argument("--through", choices=LEGS, default=list(LEGS)[-1])
    parser.add_argument("--after", choices=LEGS,
                        help="Resume an earlier verified checkpoint in the --resume report")
    parser.add_argument("--standard", action="store_true",
                        help="Use only standard recipes, skipping the optional specimen expedition")
    parser.add_argument("--output", type=Path, help="New folder under which to keep logs, saves and stills")
    config = parser.parse_args()
    if config.after and not config.resume:
        parser.error("--after requires a --resume report")
    config.quality = config.quality or ("high" if config.review else "headless")
    if config.standard and (config.review or config.branches or config.landings or config.through in OPTIONAL):
        parser.error("Use --standard on a campaign journey with a required endpoint")
    if config.review and config.quality == "headless":
        parser.error("Stills need a graphical renderer")
    source_path = config.review or config.resume or config.branches
    if source_path:
        source = json.loads((source_path / "report.json").read_text())
        saves = {row["chapter"]: row["output"] for row in source["legs"]}
        if source.get("seed") != 115810 or not saves or any(name not in LEGS for name in saves):
            parser.error("Choose a campaign report with a matching seed and recognised chapters")
        if config.resume:
            final = config.after or next(reversed(saves))
            if final not in saves:
                parser.error(f"No verified {final} checkpoint in this report")
            if source.get("standard"):
                config.standard = True
            history = list(saves)[:list(saves).index(final)+1]
            if config.standard and (config.through in OPTIONAL or OPTIONAL.intersection(history)):
                parser.error("Resume a standard route before the optional expedition or after bypassing it")
            if list(LEGS).index(final) >= list(LEGS).index(config.through):
                parser.error(f"Choose an endpoint after {final}")
    out = (config.output or ROOT / "build/frontier" / time.strftime("journey-%Y%m%d-%H%M%S")).resolve()
    out.mkdir(parents=True, exist_ok=False)
    manifest = {
        "quality": config.quality,
        "commit": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(),
        "dirty": bool(subprocess.check_output(["git", "status", "--porcelain"], cwd=ROOT)),
        "seed": 115810,
        "standard": config.standard,
        "legs": [],
    }
    if config.branches:
        for checkpoint, trials in SIDE_TRIPS.items():
            if checkpoint not in saves:
                continue
            previous = source_path / checkpoint / "quick.lfc"
            for trial in trials:
                if digest(previous) != saves[checkpoint]:
                    sys.exit(f"Save changed after recording. Check {previous}.")
                _, entry = run_leg(trial, previous, out, config, (trial, []))
                entry["parent"] = checkpoint
                if digest(previous) != entry["input"] or entry["input"] != saves[checkpoint]:
                    sys.exit(f"Source checkpoint changed during {trial}.")
                manifest["legs"].append(entry)
                (out / "report.json").write_text(json.dumps(manifest, indent=2) + "\n")
        if not manifest["legs"]:
            sys.exit("No checkpoint available for a side trip")
        print(f"Side trips complete · {sum(row['checks'] for row in manifest['legs'])} checks · {out}")
        return
    if config.landings:
        del manifest["seed"]
        for site, key in [("north", 48211), ("east", 5464)]:
            for district in range(5):
                flags = [f"--landing={district}", f"--run-seed={key}"]
                if site == "east":
                    flags.append("--east-site")
                _, entry = run_leg(f"{site}-{district+1}", None, out, config, ("field_run", flags))
                entry.update(district=district, site=site)
                manifest["legs"].append(entry)
                (out / "report.json").write_text(json.dumps(manifest, indent=2) + "\n")
        worlds = [{r["seed"] for r in manifest["legs"] if r["site"] == site} for site in ("north", "east")]
        if any(len(seeds) != 1 for seeds in worlds) or not worlds[0].isdisjoint(worlds[1]):
            sys.exit("District comparisons must share a seed, with different seeds for the two routes.")
        print(f"Ten landings complete · {sum(row['checks'] for row in manifest['legs'])} checks · {out}")
        return
    previous = None
    start_at = 0
    if config.resume:
        previous = config.resume / final / "quick.lfc"
        if digest(previous) != saves[final]:
            sys.exit(f"Save changed after recording. Check {previous}.")
        manifest["resume"] = {"chapter": final, "digest": saves[final], "commit": source["commit"]}
        start_at = list(LEGS).index(final) + 1
    elif config.review:
        start_at = list(LEGS).index(next(iter(saves)))
    for name in list(LEGS)[start_at:]:
        if config.standard and name in OPTIONAL:
            continue
        if config.review:
            if name not in saves:
                continue
            previous = config.review / name / "quick.lfc"
            if digest(previous) != saves[name]:
                sys.exit(f"Save changed after recording. Check {previous}.")
        previous, entry = run_leg(name, previous, out, config)
        if config.review and entry["input"] != entry["output"]:
            sys.exit(f"Review changed the copied checkpoint in {name}.")
        manifest["legs"].append(entry)
        (out / "report.json").write_text(json.dumps(manifest, indent=2) + "\n")
        if name == config.through:
            break
    if not manifest["legs"]:
        sys.exit("No matching journey checkpoints")
    print(f"Journey complete · {sum(row['checks'] for row in manifest['legs'])} checks · {out}")


if __name__ == "__main__":
    main()
