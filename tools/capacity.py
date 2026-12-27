#!/usr/bin/env python3
"""Reproduce the Frontier capacity pass from a Godot-imported Linux checkout.

python3 tools/capacity.py
python3 tools/capacity.py --renderer forward_plus --quality high --resolution 1920x1080 --stills
python3 tools/capacity.py --renderer gl_compatibility --xvfb --frames 30 --stills

Each size opens its own process and a fresh temporary colony profile. Captures
are outside the timed samples. No current player save or settings are loaded.
On Fedora run the rendered pass in the foreground with the display awake.
"""
import argparse
import datetime
import json
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
VIEWS = ("near", "remote", "interior")
SIZES = (100, 500, 2000)


def parse_args():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--sizes", type=int, nargs="+", choices=SIZES, default=SIZES)
    parser.add_argument("--renderer", choices=("headless", "gl_compatibility", "forward_plus"), default="headless")
    parser.add_argument("--quality", choices=("low", "medium", "high", "ultra"), default="low")
    parser.add_argument("--resolution", default="1280x720", help="Window dimensions. The selected preset sets internal scale.")
    parser.add_argument("--frames", type=int, default=180, help="Measured process frames per view")
    parser.add_argument("--warmup", type=int, default=12, help="Extra frames per view including the camera relocation")
    parser.add_argument("--sim-steps", type=int, default=120, help="Direct 100 ms simulation quanta")
    parser.add_argument("--xvfb", action="store_true", help="Use a private X display for software GL testing")
    parser.add_argument("--stills", action="store_true", help="Capture the last frame in each rendered view")
    parser.add_argument("--out", type=Path, help="New directory for the Markdown, JSON and run logs")
    opts = parser.parse_args()
    if len(set(opts.sizes)) != len(opts.sizes):
        parser.error("Choose each machine count once.")
    if not 30 <= opts.sim_steps <= 300 or not 10 <= opts.frames <= 1200 or not 1 <= opts.warmup <= 180:
        parser.error("Allowed ranges are 30–300 sim steps, 10–1200 frames and 1–180 warmup frames.")
    if not re.fullmatch(r"[1-9]\d{2,3}x[1-9]\d{2,3}", opts.resolution):
        parser.error("Use WIDTHxHEIGHT in pixels.")
    if opts.xvfb and (opts.renderer != "gl_compatibility" or not shutil.which("xvfb-run")):
        parser.error("--xvfb requires --renderer gl_compatibility and xvfb-run.")
    if opts.stills and opts.renderer == "headless":
        parser.error("--stills requires a graphical renderer.")
    if not (ROOT / ".godot/imported").is_dir():
        parser.error("Import the game in Godot before measuring it.")
    if not opts.out:
        now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%dT%H%M%SZ")
        opts.out = ROOT / "build/frontier/capacity" / f"{now}-{opts.renderer}-{opts.quality}"
    if opts.out.exists():
        parser.error(f"Choose an unused results directory. {opts.out} already exists.")
    return opts


def git(*args):
    if not shutil.which("git"):
        return None
    result = subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True)
    return result.stdout.strip() if result.returncode == 0 else None


def system():
    result = {"system": platform.system(), "kernel": platform.release(),
              "machine": platform.machine(), "cpu": platform.processor(),
              "available_cpus": len(os.sched_getaffinity(0)) if hasattr(os, "sched_getaffinity") else os.cpu_count(),
              "revision": git("rev-parse", "HEAD"),
              "runtime_changes": git("status", "--short", "--", "scripts/frontier")}
    for filename, pattern, key in [("/proc/cpuinfo", r"model name\s*:\s*(.*)", "cpu"),
                                   ("/proc/meminfo", r"MemTotal:\s*(.*)", "physical_memory"),
                                   ("/etc/os-release", r'PRETTY_NAME="?([^"\n]+)', "distribution")]:
        try:
            match = re.search(pattern, Path(filename).read_text())
        except OSError:
            continue
        if match:
            result[key] = match.group(1)
    return result


def run_case(opts, size):
    command = ["tools/lf", "--audio-driver", "Dummy", "--disable-render-loop", "--disable-vsync",
               "--fixed-fps", "60", "--single-threaded-scene"]
    if opts.renderer == "headless":
        command += ["--headless"]
    else:
        command += ["--rendering-method", opts.renderer, "--resolution", opts.resolution, "--windowed"]
    command += ["-s", "tests/frontier/capacity.gd", "--", f"--quality={opts.quality}",
                f"--cap-size={size}", f"--cap-sim={opts.sim_steps}", f"--cap-frames={opts.frames}",
                f"--cap-warm={opts.warmup}"]
    if opts.stills:
        command.append("--cap-stills")
    logfile = opts.out / f"{size}.log"
    with tempfile.TemporaryDirectory(prefix="lf-capacity-", dir="/tmp") as profile:
        env = dict(os.environ, LF_PROFILE=profile)
        if opts.xvfb:
            env.pop("DISPLAY", None)
            env.pop("WAYLAND_DISPLAY", None)
            env["LP_NUM_THREADS"] = "3"
            command = ["xvfb-run", "-a", "-s", f"-screen 0 {opts.resolution}x24", *command]
        print(f"Running {size:,} machines on {opts.renderer} · {opts.quality}", flush=True)
        started = time.monotonic()
        with logfile.open("wb") as out:
            result = subprocess.run(command, cwd=ROOT, env=env, stdout=out, stderr=subprocess.STDOUT)
        artifact = Path(profile, "capacity.json")
        report = json.loads(artifact.read_text()) if artifact.is_file() else {}
        report.update(command=command, wall_s=round(time.monotonic() - started, 3), exit_code=result.returncode)
        problems = []
        if result.returncode or not report.get("ok"):
            problems.append(report.get("error") or "Godot did not finish the measured run.")
        if re.search(r"^(?:SCRIPT )?ERROR:", logfile.read_text(errors="replace"), re.MULTILINE):
            problems.append("Godot reported an error.")
        if report.get("ok"):
            if opts.renderer != "headless" and report["renderer"] != opts.renderer:
                problems.append(f"Godot selected {report['renderer']} instead of {opts.renderer}.")
            if report["preset"].lower() != opts.quality:
                problems.append("Preset mismatch.")
            for view in VIEWS:
                sample = report["views"][view]
                if sample["physics_ticks"] != opts.frames + opts.warmup:
                    problems.append(f"Unexpected physics advance in {view}.")
                if opts.stills:
                    still = Path(profile, f"{view}.png")
                    if still.is_file():
                        shutil.copyfile(still, opts.out / f"{size}-{view}.png")
                    else:
                        problems.append(f"Missing {view} capture.")
        report["problems"] = problems
        (opts.out / f"{size}.json").write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
        if problems:
            raise RuntimeError(f"{' '.join(problems)} See {logfile}")
        return report


def stats(sample):
    return " | ".join(f"{sample[key]:.2f}" for key in ("p50_ms", "p95_ms", "p99_ms", "max_ms"))


def summary(out, host, runs):
    first = runs[0]
    target = first["adapter"] or "Headless simulation and CPU frame work"
    label = first["renderer"] if first["adapter"] else "No rendered frames"
    if first["adapter"]:
        width, height = first["resolution"]
        label += f" · {width}×{height} · {first['scale'] * 100:.0f}% 3D scale"
    text = [
        "# Frontier capacity", "",
        f"{first['engine']} · {first['preset']} · {label}", "",
        f"{target} · {host['cpu']} · {host['available_cpus']} available logical CPUs", "",
        "Each size runs in a fresh process using a staged sandbox. The machine count includes industrial equipment and its utilities. Two powered Hearths and two Switchback station sockets are additional consumers. Two loaded trains run between the observed districts.", "",
        "Sites and stock are staged directly. Active production, pressure, freight and saving use the normal simulation. Each run checks the restored machine buffers, route packets, trains, terrain edits, air, production totals, clock and IDs before resuming.", "",
        "| Machines | Powered | Running | Belts | Pipes | Power lines | Units delivered¹ | Loaded freight | Lit fixtures | Terrain edits |",
        "|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|",
    ]
    for run in runs:
        active = run["warmed"]
        links = active["connections"]
        delivered = active["transferred"] - run["before"]["transferred"]
        text.append(f"| {run['count']:,} | {active['powered']} | {active['running']} | {links['belt']} | {links['pipe']} | {links['power']} | {delivered} | {active['train_cargo']} | {run['after']['lamps']} | {active['edits']} |")
    text += [
        "", "¹ Deliveries across all belts and pipes during the direct simulation sample. The final interior view supplies the light count.", "",
        "## Simulation", "",
        "Wall time in milliseconds for one 100 ms simulation quantum. Every fifth update advances the grid, machines and transport packets. Power evaluation is one part of that update.", "",
        "| Machines | Sample | n | p50 | p95 | p99 | Max |", "|---:|:---|---:|---:|---:|---:|---:|",
    ]
    for run in runs:
        for key, name in (("tenth_second", "All"), ("without_grid", "Without grid"),
                          ("with_grid", "With grid"), ("power_evaluate", "Power evaluation"),
                          ("forecast_watch", "Sun forecast")):
            sample = run["simulation"][key]
            text.append(f"| {run['count']:,} | {name} | {sample['n']} | {stats(sample)} |")
    text += [
        "", "### Isolated network cost", "",
        "A copy of the final network advances twelve half-second ticks at fixed sunlight after the live run. These medians in milliseconds include machine preparation, electrical dispatch, machine operation and belt and pipe movement. The copy has one warmup tick.", "",
        "| Machines | Prepare | Power | Operate | Move |", "|---:|---:|---:|---:|---:|",
    ]
    for run in runs:
        phases = " | ".join(f"{run['network_probe'][key]['p50_ms']:.2f}" for key in ("prepare", "power", "operate", "move"))
        text.append(f"| {run['count']:,} | {phases} |")
    text += [
        "", "## Frame intervals", "",
        "Wall milliseconds between process frames with one fixed 60 Hz physics step per frame. The camera sweeps across each view. Entry is the worst separate warmup interval, including the deliberate jump between districts. Hitch counts exclude those transitions. The raw JSON contains every interval and timing details for stalls of 50 ms or longer.", "",
        "| Machines | View | Resident | n | p50 | p95 | p99 | Max | > 50 ms | Entry ms |",
        "|---:|:---|---:|---:|---:|---:|---:|---:|---:|---:|",
    ]
    for run in runs:
        for name in VIEWS:
            value = run["views"][name]
            sample = value["frames"]
            text.append(f"| {run['count']:,} | {name} | {value['resident_machines']} | {sample['n']} | {stats(sample)} | {sample['over_50000us']} | {value['entry']['max_ms']:.2f} |")
    text += [
        "", "### Largest measured stall by view", "",
        "Each row shows the longest interval of at least 50 ms after warmup with its power and solar forecast time in milliseconds. The last column counts new cached terrain rays. Entry hitches appear separately in the raw data.", "",
        "| Machines | View | Frame | Total | Power | Forecast | New rays |", "|---:|:---|---:|---:|---:|---:|---:|",
    ]
    for run in runs:
        for name in VIEWS:
            spikes = [row for row in run["views"][name]["hitches"] if not row["entry"]]
            if spikes:
                row = max(spikes, key=lambda value: value["us"])
                text.append(f"| {run['count']:,} | {name} | {row['index'] + 1} | {row['us'] / 1000:.2f} | {row['power_us'] / 1000:.2f} | {row['forecast_us'] / 1000:.2f} | {row['new_rays']} |")
    if first["adapter"]:
        text += [
            "", "### Render workload", "",
            "Median reported geometry and draw calls per sampled frame.", "",
            "| Machines | View | Draw calls | Primitives |", "|---:|:---|---:|---:|",
        ]
        for run in runs:
            for name in VIEWS:
                row = run["views"][name]
                text.append(f"| {run['count']:,} | {name} | {row['median_draw_calls']:,} | {row['median_primitives']:,} |")
    text += [
        "", "## Save, reload and memory", "",
        "The first and replacement saves include archive verification. Reload reads the current slot and recreates the world in the same process. The next process frame is measured separately. Godot's peak resident memory covers setup, reload and the three views before isolating the network.", "",
        "| Machines | Save ms | Replace ms | Reload ms | Next frame ms | File KiB | Final RSS MiB | Peak RSS MiB |",
        "|---:|---:|---:|---:|---:|---:|---:|---:|",
    ]
    for run in runs:
        end = run["memory"]["end"]
        memory = " | ".join(f"{end[key] / 2**20:.0f}" if key in end else "n/a" for key in ("VmRSS_bytes", "VmHWM_bytes"))
        text.append(f"| {run['count']:,} | {run['first_save_ms']:.1f} | {run['replace_save_ms']:.1f} | {run['reload_ms']:.1f} | {run['first_frame_ms']:.1f} | {run['save_bytes'] / 1024:.1f} | {memory} |")
    text += [
        "", "Nearest-rank percentiles are descriptive. Below 100 samples the reported p99 is the largest observation. These fixed-step timings describe this runner, adapter, settings and host. They do not predict interactive frame rates on another system.", "",
    ]
    (out / "summary.md").write_text("\n".join(text))


def main():
    opts = parse_args()
    opts.out.mkdir(parents=True, exist_ok=False)
    host = system()
    (opts.out / "host.json").write_text(json.dumps(host, indent=2, sort_keys=True) + "\n")
    runs = []
    for size in opts.sizes:
        result = run_case(opts, size)
        runs.append(result)
        summary(opts.out, host, runs)
        print(f"  {result['simulation']['with_grid']['p95_ms']:.2f} ms grid-step p95 · "
              f"{result['reload_ms'] / 1000:.2f} s reload · {result['save_bytes'] / 1024:.1f} KiB", flush=True)
    print(opts.out / "summary.md")


if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, OSError, ValueError) as exc:
        sys.exit(str(exc))
