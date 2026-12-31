#!/usr/bin/env python3
"""Run native Lunar Frontier hardware comparisons with optional NVIDIA telemetry.

Extract the entire build first. Python 3.10+ is sufficient on Linux and Windows.
Use --smoke to validate the route, --quality all for the four-preset comparison.
"""
from __future__ import annotations

import argparse
import csv
import ctypes as ct
import datetime as dt
import json
import math
import os
from pathlib import Path
import re
import shutil
import statistics
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parent
LEVELS = ("low", "medium", "high", "ultra")
SUN = ("sun1", "sun4", "sun12", "bounce", "mirror", "returns")
IMAGE = ("fsr2", "dlss", "dlaa", "dlss-g", "motion")
SCENES = ("habitat", "factory", "construction", "crossing", "ignition")
MB = 1024**2
WINDOWS = sys.platform == "win32"


def native_data() -> Path:
    if WINDOWS:
        base = Path(os.environ["APPDATA"]) / "Godot"
    else:
        home = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share")
        base = home / "godot"
    return base / "app_userdata/Lunar Frontier 3/benchmarks"


class LinuxProbe:
    """Sample the game child only. No system-wide monitoring permissions needed."""

    def __init__(self, process):
        self.path = Path("/proc") / str(process.pid)
        self.hz = os.sysconf("SC_CLK_TCK")
        self.page_size = os.sysconf("SC_PAGE_SIZE")

    def read(self):
        # The executable name in parentheses can have spaces and parentheses.
        fields = (self.path / "stat").read_text().rsplit(")", 1)[1].split()
        user, system, resident = (int(fields[i - 3]) for i in [14, 15, 24])
        return (user + system) / self.hz, resident * self.page_size / MB

    def close(self):
        pass


class WindowsProbe:
    class Memory(ct.Structure):
        _fields_ = ([("cb", ct.c_uint32), ("faults", ct.c_uint32),
                     ("peak", ct.c_size_t), ("resident", ct.c_size_t)]
                    + [("counter" + str(i), ct.c_size_t) for i in range(6)])

    def __init__(self, process):
        self.api = ct.WinDLL("kernel32", use_last_error=True)
        self.api.OpenProcess.restype = ct.c_void_p
        self.handle = ct.c_void_p(self.api.OpenProcess(0x0400 | 0x0010, False, process.pid))
        if not self.handle:
            raise ct.WinError(ct.get_last_error())

    def read(self):
        stamps = [ct.c_uint64() for _ in range(4)]
        if not self.api.GetProcessTimes(self.handle, *(ct.byref(t) for t in stamps)):
            raise ct.WinError(ct.get_last_error())
        memory = self.Memory()
        memory.cb = ct.sizeof(memory)
        if not self.api.K32GetProcessMemoryInfo(self.handle, ct.byref(memory), memory.cb):
            raise ct.WinError(ct.get_last_error())
        return (stamps[2].value + stamps[3].value) * 1e-7, memory.resident / MB

    def close(self):
        self.api.CloseHandle(self.handle)


def cpu_samples(process, warnings):
    probe = None
    data = []
    try:
        probe = (WindowsProbe if WINDOWS else LinuxProbe)(process)
        last_cpu, _ = probe.read()
        last = time.monotonic()
        while process.poll() is None:
            try:
                process.wait(timeout=.5)
                break
            except subprocess.TimeoutExpired:
                pass
            cpu, resident = probe.read()
            now = time.monotonic()
            cores = (cpu - last_cpu) / (now - last)
            data.append({"unix": time.time(), "cores": round(cores, 4),
                         "machine_cpu_pct": round(100 * cores / (os.cpu_count() or 1), 3),
                         "resident_mib": round(resident, 3)})
            last_cpu, last = cpu, now
    except (OSError, ValueError, IndexError, AttributeError) as exc:
        if not data or process.poll() is None:
            warnings.append(f"Process counters unavailable. {exc}")
    finally:
        if probe:
            probe.close()
    return data


def start_nvidia(out, index, warnings):
    binary = shutil.which("nvidia-smi")
    if index < 0:
        return None
    if binary is None:
        warnings.append("nvidia-smi unavailable. No device utilization samples.")
        return None
    query = "timestamp,index,name,driver_version,utilization.gpu,memory.used,memory.total"
    command = [binary, f"--id={index}", "--query-gpu=" + query, "--format=csv,noheader,nounits", "--loop-ms=500"]
    try:
        with out.open("wb") as stream:
            return subprocess.Popen(command, stdout=stream, stderr=subprocess.STDOUT)
    except OSError as exc:
        warnings.append(f"NVIDIA counters unavailable. {exc}")
        return None


def parse_gpu(path, warnings):
    data = []
    if not path.exists():
        return data
    with path.open(encoding="utf-8", errors="replace") as stream:
        for row in csv.reader(stream, skipinitialspace=True):
            if len(row) != 7:
                continue
            try:
                date, index, name, driver, busy, used, capacity = [v.strip() for v in row]
                stamp = dt.datetime.fromisoformat(date.replace("/", "-")).timestamp()
                values = [float(v) for v in (busy, used, capacity)]
                if not all(math.isfinite(v) and v >= 0 for v in values):
                    continue
                data.append({"unix": stamp, "index": int(index), "adapter": name,
                             "driver": driver, "gpu_pct": values[0], "vram_mib": values[1],
                             "device_total_mib": values[2]})
            except (ValueError, OverflowError):
                continue
    if not data:
        warnings.append("No usable GPU samples. Check the selected adapter and NVIDIA log.")
    return data


def csv_file(target, rows):
    if not rows:
        return
    with target.open("w", newline="", encoding="utf-8") as stream:
        writer = csv.DictWriter(stream, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)


def matching(rows, start, end):
    return [r for r in rows if start <= r["unix"] <= end]


def metric(rows, key, function=statistics.fmean):
    if rows:
        return round(function(r[key] for r in rows), 3)
    return ""


def combine(report, cpu, gpu):
    results = []
    for name in report["order"]:
        item = report["results"][name]
        times = item["frame_ms"]
        start = report["start_unix"] + item["first_sample_ms"] / 1000
        end = report["start_unix"] + item["last_sample_ms"] / 1000
        core = matching(cpu, start, end)
        device = matching(gpu, start, end)
        ms = lambda value: round(value, 3) if value is not None else ""
        results.append({
            "route": report.get("route", "rook_v1"), "preset": report["preset"],
            "features": "+".join(report.get("requested_features", [])),
            "scene": name, "validation_only": report["validation_only"],
            "pixels_x": report["display"]["width"], "pixels_y": report["display"]["height"],
            "scale_3d": report["display"]["scale_3d"], "frames": times["samples"],
            "fps": ms(item["fps"]), "one_percent_low": ms(item["one_percent_low"]),
            "p50_ms": ms(times["p50"]), "p95_ms": ms(times["p95"]), "p99_ms": ms(times["p99"]),
            "max_ms": ms(times["worst"]), "render_cpu_ms": ms(item["viewport_cpu_ms"].get("mean")),
            "render_gpu_ms": ms(item["viewport_gpu_ms"].get("mean")), "cpu_samples": len(core),
            "process_cores": metric(core, "cores"), "process_pct_of_machine": metric(core, "machine_cpu_pct"),
            "peak_process_mib": metric(core, "resident_mib", max),
            "gpu_samples": len(device), "device_gpu_pct": metric(device, "gpu_pct"),
            "peak_device_vram_mib": metric(device, "vram_mib", max),
            "peak_engine_video_mib": ms(item["peak_video_mib"]),
            "peak_draw_calls": item["peak_draw_calls"], "peak_primitives": item["peak_primitives"],
            "peak_engine_textures_mib": ms(item.get("peak_textures_mib")),
            "peak_engine_buffers_mib": ms(item.get("peak_buffers_mib")),
            "draw_pipeline_compilations": (item.get("pipeline_compilations") or {}).get("draw", "")
        })
    return results


def visit(options, level, run):
    root = native_data()
    exe = options.game
    command = [str(exe), "--disable-vsync"]
    if options.silent:
        command += ["--audio-driver", "Dummy"]
    if options.fullscreen:
        command += ["--fullscreen"]
    else:
        command += ["--windowed", "--resolution", options.resolution]
    command += ["--", f"--benchmark={level}", "--keep-window"]
    command += ["--benchmark-feature=" + name for name in options.feature]
    if options.smoke:
        command.append("--benchmark-smoke")
    if options.captures:
        command.append("--benchmark-captures")
    if options.scene:
        command.append("--benchmark-only=" + options.scene)
    log = run / f"{level}-engine.log"
    device_log = run / f"{level}-device.log"
    notes = []
    print(f"Running {level}. Keep the game in the foreground. Escape stops the run.", flush=True)
    prior = set(root.glob("*/results.json"))
    with log.open("wb") as out:
        child = subprocess.Popen(command, cwd=exe.parent, stdout=out, stderr=subprocess.STDOUT)
        monitor = start_nvidia(device_log, options.gpu, notes)
        try:
            cpu = cpu_samples(child, notes)
            code = child.wait()
        finally:
            # Only the nvidia-smi sampler launched by this function.
            if monitor is not None and monitor.poll() is None:
                monitor.terminate()
                monitor.wait(timeout=10)
    paths = [p for p in root.glob(f"*-{level}-{child.pid}/results.json") if p not in prior]
    if code != 0:
        raise SystemExit(f"Game exited with status {code}. Inspect {log}")
    if len(paths) != 1:
        raise SystemExit(f"Missing unique report from {child.pid}. Check {log} and {root}")
    path = paths[0]
    data = json.loads(path.read_text(encoding="utf-8"))
    if not data["complete"] or data["process"] != child.pid or data["preset"].lower() != level:
        raise SystemExit(f"Incomplete benchmark in {path}")
    if data.get("requested_features", []) != options.feature:
        raise SystemExit(f"The executable did not confirm the requested features. Check {path}")
    has_display = data["system"].get("display_driver") != "headless"
    if has_display and data["display"]["vsync"]:
        notes.append("VSync is active. Treat comparisons as presentation-limited.")
    if has_display and not options.fullscreen:
        actual = str(data["display"]["width"]) + "x" + str(data["display"]["height"])
        if options.resolution != actual:
            notes.append("The resulting window size is " + actual + ". Check the desktop scaling and monitor.")
    gpu = parse_gpu(device_log, notes)
    if gpu and gpu[0]["adapter"] != data["system"].get("gpu"):
        notes.append("The selected NVIDIA name differs from the game adapter. Verify --gpu before using device numbers.")
    csv_file(run / f"{level}-process.csv", cpu)
    csv_file(run / f"{level}-gpu.csv", gpu)
    print(f"Game report {path}", flush=True)
    for note in notes:
        print(note, flush=True)
    return {"path": str(path), "warnings": notes, "summary": combine(data, cpu, gpu)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    default = ROOT / ("LunarFrontier.exe" if WINDOWS else "LunarFrontier.x86_64")
    parser.add_argument("--game", type=Path, default=default, help="Path to the native game executable")
    parser.add_argument("--quality", choices=(*LEVELS, "cinematic", "all"), default="all",
                        help="All compares Low through Ultra. Cinematic is a separate supersampled run.")
    parser.add_argument("--resolution", default="1920x1080", help="Windowed output, e.g. 2560x1440")
    parser.add_argument("--fullscreen", action="store_true", help="Use the current screen size instead")
    parser.add_argument("--scene", choices=SCENES, help="Run just one scenario")
    parser.add_argument("--feature", choices=SUN + IMAGE, action="append", default=[],
                        help="Add one solar variant and/or one image mode. Repeat for a pair.")
    parser.add_argument("--gpu", type=int, default=0, help="NVIDIA device index, or -1 to skip NVIDIA measurements")
    parser.add_argument("--smoke", action="store_true", help="Short functional check only")
    parser.add_argument("--silent", action="store_true", help="Use the dummy audio driver for QA in isolation")
    parser.add_argument("--captures", action="store_true", help="Save an image after each section")
    options = parser.parse_args()
    if any(sum(name in group for name in options.feature) > 1 for group in (SUN, IMAGE)):
        parser.error("Use at most one solar variant and one image mode per invocation.")
    if options.scene in (None, "ignition") and any(name != "fsr2" for name in options.feature):
        parser.error("Surface-only comparisons require --scene habitat, factory, construction or crossing.")
    options.game = options.game.expanduser().resolve()
    if not options.game.is_file():
        parser.error(f"Set --game to a Lunar Frontier executable. Missing {options.game}")
    if not re.fullmatch(r"[1-9][0-9]{2,4}x[1-9][0-9]{2,4}", options.resolution):
        parser.error("Expected a window size such as 1920x1080")
    name = dt.datetime.now(dt.timezone.utc).strftime("comparison-%Y%m%dT%H%M%SZ")
    run = native_data() / (name + "-" + str(os.getpid()))
    run.mkdir(parents=True)
    print("Comparison folder", run, flush=True)
    sequence = LEVELS if options.quality == "all" else [options.quality]
    results = {}
    for level in sequence:
        results[level] = visit(options, level, run)
        (run / "reports.json").write_text(json.dumps(results, indent=2) + "\n", encoding="utf-8")
        csv_file(run / "comparison.csv", [row for data in results.values() for row in data["summary"]])
    print("Complete", run / "comparison.csv")


if __name__ == "__main__":
    main()
