#!/usr/bin/env python3
"""Build and audit the two native Godot packs from this checkout on Linux."""

import argparse
import contextlib
import fcntl
import hashlib
import os
from pathlib import Path
import re
import shutil
import stat
import struct
import subprocess
import tempfile
import time
import zipfile

if __package__:
    from . import compare_packs
else:
    import compare_packs

ROOT = Path(__file__).resolve().parents[1]
ENGINE = ROOT / "tools" / "lf"
PRESETS = {
    "Linux": ("Linux", "LunarFrontier.x86_64"),
    "Windows": ("Windows Desktop", "LunarFrontier.exe"),
}
FATAL = re.compile(r"^(SCRIPT ERROR|SHADER ERROR|ERROR|FATAL):", re.MULTILINE)
RAW_DATA = (".json", ".lfh")


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True).strip()


def checksum(path):
    with path.open("rb") as file:
        return stream_hash(file)


def stream_hash(file):
    digest = hashlib.sha256()
    for block in iter(lambda: file.read(1024 * 1024), b""):
        digest.update(block)
    return digest.hexdigest()


def shared_payload(platform, contents):
    # Both presets use the same desktop resources. Only the launcher and
    # its OS-specific startup / save instructions differ.
    expected = {"LunarFrontier.pck", "ENGINE-NOTICES.txt", "run_benchmark.py",
                "Guide/FRONTIER.md", "Guide/RECIPES.md", "Guide/BENCHMARK.md",
                "Guide/sky-data.json"}
    missing = sorted(expected.difference(contents))
    if missing:
        raise SystemExit(f"{platform} package is missing {', '.join(missing)}")
    return {path: digest for path, digest in contents.items()
            if path not in (PRESETS[platform][1], "README.txt", "SHA256SUMS")}


def compare_payloads(first, second):
    differences = sorted(path for path in first.keys() | second.keys() if first.get(path) != second.get(path))
    if differences:
        raise SystemExit("Desktop packages disagree on " + ", ".join(differences))
    print(f"Desktop packages agree on all {len(first)} shared files", flush=True)


@contextlib.contextmanager
def renderer():
    # One expensive import, frame capture or export at a time on this host.
    lock = Path(os.environ.get("LF_LOCK", "/tmp/lf-heavy.lock"))
    with lock.open("a") as handle:
        fcntl.flock(handle, fcntl.LOCK_EX)
        yield


def check_pack(options, output):
    # tools/lf sets --path to the checkout. A missing file in the PCK can
    # then resolve from disk, including a deliberately excluded editor hook.
    binary = shutil.which(os.environ.get("GODOT") or "godot")
    if not binary:
        raise SystemExit("Godot is required to check the desktop pack")
    with tempfile.TemporaryDirectory(prefix="lf-pck-") as temp:
        root = Path(temp)
        project = root / "empty"
        project.mkdir()
        env = os.environ.copy()
        for key, name in (("XDG_DATA_HOME", "data"), ("XDG_CONFIG_HOME", "config"), ("XDG_CACHE_HOME", "cache")):
            (root / name).mkdir()
            env[key] = str(root / name)
        return subprocess.call([Path(binary).absolute(), "--path", project, "--headless", *options],
                               cwd=project, env=env, stdout=output, stderr=subprocess.STDOUT)


def engine(log, *options):
    print("Godot", *options, flush=True)
    with log.open("w", encoding="utf-8") as output, renderer():
        if "--main-pack" in options:
            rc = check_pack(options, output)
        else:
            rc = subprocess.call([ENGINE, "--headless", *options], cwd=ROOT, stdout=output, stderr=subprocess.STDOUT)
    data = log.read_text(encoding="utf-8", errors="replace")
    if rc or FATAL.search(data):
        print("\n".join(line for line in data.splitlines() if FATAL.match(line) or line.startswith("FAIL  "))[:2400])
        raise SystemExit(f"Godot failed ({rc}), see {log}")
    for line in data.splitlines():
        if line.startswith(("WARNING:", "Pack audit.")):
            print(line, flush=True)
    return data


def inventory(path):
    # Imported source names, unimported data read directly by FileAccess,
    # and all runtime scenes, shaders and scripts. Ignore author-only inputs.
    runtime = []
    for base in ("assets", "scenes", "scripts", "shaders"):
        for source in sorted((ROOT / base).rglob("*")):
            if not source.is_file() or any((p / ".gdignore").exists() for p in source.parents if ROOT in p.parents):
                continue
            if source.suffix == ".import":
                source = source.with_suffix("")
                if not source.is_file():
                    raise SystemExit(f"Orphaned import: {source}")
            elif source.suffix not in {".gd", ".gdshader", ".gdshaderinc", ".res", ".tres", ".tscn", *RAW_DATA}:
                continue
            runtime.append("res://" + source.relative_to(ROOT).as_posix())
    if "res://scenes/main.tscn" not in runtime:
        raise SystemExit("Missing game scene in runtime inventory")
    path.write_text("\n".join(runtime) + "\n", encoding="utf-8")
    return len(runtime)


def audit_data(file, resources):
    """Compare the exported raw maps and tables with the files used for this build."""
    # A valid JSON document or readable terrain header could be an older
    # version on both platforms. Raw assets must match the checkout exactly.
    _, directory = compare_packs.entries(file)
    sources = {name.removeprefix("res://") for name in resources if name.endswith(RAW_DATA)}
    packed = {name for name in directory if name.endswith(RAW_DATA)}
    if sources != packed:
        raise ValueError("Raw file set differs on " + ", ".join(sorted(sources ^ packed)))
    size = 0
    for path in sorted(sources):
        entry = directory[path]
        source = ROOT / path
        if entry[1] == 0 or entry[1] != source.stat().st_size:
            raise ValueError(f"Raw data length mismatch in {path}")
        digest = hashlib.sha256(compare_packs.payload(file, entry, path)).hexdigest()
        if digest != checksum(source):
            raise ValueError(f"Raw data differs in {path}")
        size += entry[1]
    return len(sources), size


def architecture(platform, path):
    with path.open("rb") as image:
        header = image.read(64)
        if platform == "Linux":
            if header[:6] != b"\x7fELF\x02\x01" or struct.unpack_from("<H", header, 18)[0] != 62:
                raise SystemExit("Expected Linux x86-64 ELF")
            if not path.stat().st_mode & stat.S_IXUSR:
                raise SystemExit("Linux launcher is missing its executable bit")
            return
        image.seek(struct.unpack_from("<I", header, 60)[0])
        coff = image.read(28)
        if header[:2] != b"MZ" or coff[:6] != b"PE\0\0\x64\x86" or coff[24:26] != b"\x0b\x02":
            raise SystemExit("Expected Windows x86-64 PE32+")


def audit(platform, folder, logs):
    exe = folder / PRESETS[platform][1]
    architecture(platform, exe)
    pack = folder / "LunarFrontier.pck"
    paths = logs / "inventory.txt"
    total = inventory(paths)
    try:
        with pack.open("rb") as file:
            count, size = audit_data(file, paths.read_text(encoding="utf-8").splitlines())
    except (OSError, ValueError, struct.error) as exc:
        raise SystemExit(f"{platform} raw data verification failed · {exc}") from exc
    print(f"{platform}  {count} raw assets matched the checkout  {size:,} bytes", flush=True)
    output = engine(logs / f"audit-{platform}.log", "--main-pack", pack, "-s", ROOT / "tools/audit_release.gd",
                    "--", paths, folder / "ENGINE-NOTICES.txt")
    if f"Pack audit. Resources {total}  failures 0" not in output:
        raise SystemExit(f"Missing audit result for {platform}")
    # A stale scene can still resolve its private maps. Inspect actual
    # materials inside the export, including the runtime-only drill finishes.
    materials = engine(logs / f"materials-{platform}.log", "--main-pack", pack,
                       "-s", ROOT / "tests/residency/industry.gd", "--", "--from-pack")
    line = re.search(r"^LFI paths 6 bindings \d+ signature [0-9a-f]{64} failures 0$", materials, re.MULTILINE)
    if not line:
        raise SystemExit(f"Missing industrial material audit for {platform}")
    print(platform, line.group(), flush=True)
    print(f"{platform}  {exe.stat().st_size:,} byte launcher  {pack.stat().st_size:,} byte pack", flush=True)


def export(platform, target, logs):
    preset, launcher = PRESETS[platform]
    target.mkdir(parents=True)
    engine(logs / f"export-{platform}.log", "--export-release", preset, target / launcher)
    audit(platform, target, logs)


def manuals(folder, platform, revision):
    guides = folder / "Guide"
    guides.mkdir()
    shutil.copyfile(ROOT / "assets/orbit/manifest.json", guides / "sky-data.json")
    shutil.copyfile(ROOT / "tools/run_benchmark.py", folder / "run_benchmark.py")
    for name in ("FRONTIER", "RECIPES", "BENCHMARK"):
        src = ROOT / f"docs/{name}.md"
        text = src.read_text(encoding="utf-8")
        # Unlink developer and capture references in this offline copy.
        text = re.sub(r"\[([^\]]+)]\(\.\./[^)]+\)", r"\1", text)
        (guides / src.name).write_text(text, encoding="utf-8")
    exe = PRESETS[platform][1]
    if platform == "Linux":
        start = f"Run ./{exe} from this directory. If needed run chmod +x {exe} first."
        saves = "$XDG_DATA_HOME/godot/app_userdata/Lunar Frontier (typically ~/.local/share/godot/app_userdata/Lunar Frontier)"
        safe = f"./{exe} -- --safe-video"
    else:
        start = f"Open {exe}. This unsigned build needs no installer."
        saves = r"%APPDATA%\Godot\app_userdata\Lunar Frontier"
        safe = f"{exe} -- --safe-video"
    (folder / "README.txt").write_text(f"""LUNAR FRONTIER
South Pole   /   2.2   /   {platform} x86-64

Extract this entire folder before playing. Keep LunarFrontier.pck beside the launcher.
{start}

Back up the entire colonies folder before switching editions. South Pole
2.0 and 2.1 colonies and settings carry over. Older 1.x slots move to
colonies/legacy-1. The expeditions folder holds recovery and migration records.
Returning pilots have 60 active minutes to prove a working Hearth.

Choose New expedition, a mode and one of five landing districts. In Campaign
the pod is spent. You have 15 minutes of walking air or half that at a sprint.
Open Orders with Tab or View. Choose Oxygen station or Hearth. Select a frame to
read the recipe and scan for iron. Hold E or X at a surface sample. With two
iron, use C or Orders > Craft to make a frame. You can walk while it runs.
B or Y opens Build. Select a design to inspect its parts. Choose Place when
ready. I or D-pad right opens your pack. M or D-pad up opens the map.
Escape backs out of a tool or pauses in the field. F5 makes a quick save.
The clock keeps running in tools. A station refills your suit by hand at
the valve. Supply Hearth with water, power and a charged bank for its two
automatic tests. Death before proof ends the expedition across its slots.

In the field, press F12 or open Pause and choose Photo mode. On a controller
press Menu, then Y. Save a PNG with Enter or A. Look in the captures folder
under local player data. Guide/sky-data.json credits the terrain and star data.

Guide/FRONTIER.md covers controls, your first airlock, power, freight and flight.
Guide/RECIPES.md lists batch sizes, power demand and production per minute.
For optional hardware tests see Guide/BENCHMARK.md. Normal play and the built-in
benchmark require only the game. The external runner needs Python 3.10 or later.

Choose Settings at the title or while paused. If a display setting prevents
you from reaching it, close the game and start it from a terminal with
{safe}

Local player data is stored in
{saves}
Copy the colonies subfolder while the game is closed to back up your saves.

Built from {revision}
Godot and component licensing is available in ENGINE-NOTICES.txt.
""", encoding="utf-8")


def archive(folder, target, timestamp, contents):
    stamp = time.gmtime(timestamp)[:6]
    with zipfile.ZipFile(target, "w", allowZip64=True) as z:
        for source in sorted(folder.rglob("*")):
            if source.is_symlink():
                raise SystemExit(f"Unexpected link {source}")
            if not source.is_file():
                continue
            info = zipfile.ZipInfo.from_file(source, source.relative_to(folder.parent).as_posix())
            info.date_time = stamp
            info.create_system = 3
            info.compress_type = zipfile.ZIP_DEFLATED
            with source.open("rb") as src, z.open(info, "w", force_zip64=source.stat().st_size > 2**31 - 1) as dst:
                shutil.copyfileobj(src, dst, 1024 * 1024)
    with zipfile.ZipFile(target) as z:
        names = {f"{folder.name}/{path}": digest for path, digest in contents.items()}
        if sorted(z.namelist()) != sorted(names):
            raise SystemExit(f"Archive members changed in {target}")
        for file in z.infolist():
            # Reading to EOF also checks the ZIP entry's CRC.
            with z.open(file) as stream:
                if stream_hash(stream) != names[file.filename]:
                    raise SystemExit(f"Archived bytes changed for {file.filename}")
            if file.filename.endswith(".x86_64") and not (file.external_attr >> 16) & stat.S_IXUSR:
                raise SystemExit("ZIP lost executable permission")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--platform", choices=list(PRESETS), help="Export only one platform")
    parser.add_argument("--name", help="New subdirectory under dist (defaults to Git revision)")
    parser.add_argument("--skip-import", action="store_true", help="For an already imported checkout")
    parser.add_argument("--allow-dirty", action="store_true", help="Make a marked local test package with uncommitted files")
    args = parser.parse_args()
    requested = [args.platform] if args.platform else list(PRESETS)
    revision = git("rev-parse", "HEAD")
    timestamp = int(git("log", "-1", "--format=%ct"))
    name = args.name or revision[:12]
    if not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9_.-]*", name):
        parser.error("Use a simple folder name")
    dist = ROOT / "dist"
    dist.mkdir(exist_ok=True)
    dest = dist / name
    if dest.exists():
        parser.error(f"{dest} already exists. Set --name to keep both builds.")
    (ROOT / "build").mkdir(exist_ok=True)
    logs = Path(tempfile.mkdtemp(prefix="package-", dir=ROOT / "build"))
    print("Logs", logs, flush=True)
    if not args.skip_import:
        engine(logs / "import.log", "--import")
    index = engine(logs / "recipes.log", "--script", "tools/formulary.gd", "--", "--check")
    if "Process book verified" not in index:
        raise SystemExit("Missing process index verification")
    dirty = bool(git("status", "--porcelain"))
    if dirty and not args.allow_dirty:
        parser.error("The checkout includes changes. Use --allow-dirty for a test build.")
    label = revision + (" with local changes (test build)" if dirty else "")
    with tempfile.TemporaryDirectory(prefix=".building-", dir=dist) as tmp:
        stage = Path(tmp) / "release"
        stage.mkdir()
        hashes = []
        shared = None
        for platform in requested:
            folder = stage / f"LunarFrontier-{platform}-x86_64"
            export(platform, folder, logs)
            manuals(folder, platform, label)
            members = [file for file in sorted(folder.rglob("*")) if file.is_file()]
            contents = {file.relative_to(folder).as_posix(): checksum(file) for file in members}
            payload = shared_payload(platform, contents)
            if shared is not None:
                compare_payloads(shared, payload)
            shared = payload
            index_path = folder / "SHA256SUMS"
            index_path.write_text("".join(f"{digest}  {path}\n" for path, digest in contents.items()), encoding="utf-8")
            contents[index_path.name] = checksum(index_path)
            target = folder.with_suffix(".zip")
            print("Verifying", target.name, flush=True)
            archive(folder, target, timestamp, contents)
            hashes.append(f"{checksum(target)}  {target.name}\n")
        (stage / "SHA256SUMS").write_text("".join(hashes), encoding="utf-8")
        (stage / "SOURCE.txt").write_text(label + "\n", encoding="utf-8")
        if git("rev-parse", "HEAD") != revision or (not dirty and git("status", "--porcelain")):
            raise SystemExit("Checkout changed during the export. Rebuild from a stable revision.")
        if dest.exists():
            raise SystemExit(f"Publication target now exists: {dest}")
        stage.rename(dest)
    print("".join(hashes) + f"Verified local packages in {dest}")


if __name__ == "__main__":
    main()
