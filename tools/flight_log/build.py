#!/usr/bin/env python3
"""Bind a complete Low campaign to its saves, stills and decoded audit."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import re
import shutil
import struct
import tempfile
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile

HERE = Path(__file__).resolve().parent
IDENTITY = HERE.parents[1] / "assets/identity"
TITLE = "Lunar-Frontier-Flight-Log"


def require(ok, why):
    if not ok:
        raise ValueError(why)


def digest(path):
    with path.open("rb") as stream:
        h = hashlib.sha256()
        for block in iter(lambda: stream.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def read_receipts(source, audit):
    report = json.loads((source / "report.json").read_text(encoding="utf-8"))
    lines = audit.read_text(encoding="utf-8").splitlines()
    require(lines and re.fullmatch(r"Campaign archive\s+\d+ checks\s+0 failures", lines[-1]),
            "Run tools/audit_frontier.gd with --complete and supply a passing log")
    summary, = [json.loads(line[8:]) for line in lines if line.startswith("JOURNEY ")]
    points = [json.loads(line[9:]) for line in lines if line.startswith("BOUNDARY ")]
    require(summary["source"] == report["commit"] and summary["seed"] == report["seed"] and
            not (report["dirty"] or summary["dirty"]) and summary["quality"] == report["quality"] == "low"
            and summary["standard"] and report["standard"], "Different or nonstandard campaign")
    require(len(report["legs"]) == len(points) == summary["chapters"] and
            sum(r["frames"] for r in points) == summary["frames"] and
            sum(r["checks"] for r in points) == summary["replay_checks"] and
            len(summary["flights"]) >= 3 and points[-1]["contracts"] >= 2, "Incomplete campaign")
    return report["legs"], {"summary": summary, "checkpoints": points}


def attach(source, out, legs, record):
    previous = None
    for i, (row, sample) in enumerate(zip(legs, record["checkpoints"], strict=True), 1):
        name = sample["chapter"]
        require(re.fullmatch("[a-z0-9_]+", name) and name == row["chapter"], "Invalid chapter")
        require(row["input"] == previous and row["checks"] == sample["checks"] and
                row["images"] == sample["frames"] and math.isfinite(sample["seconds"]), name)
        src = source / name
        target = out / f"checkpoints/{i:03}.lfc"
        shutil.copyfile(src / "quick.lfc", target)
        previous = digest(target)
        require(previous == row["output"] == sample["output"], f"Changed save in {name}")
        stills = list(src.glob("*.png"))
        # Names can repeat during a leg, in which case the final capture wins.
        # Sort using the recorded events, even if the files were copied later.
        log = (src / "session.log").read_text(encoding="utf-8")
        order = {tag: n for n, tag in enumerate(re.findall(r"^CHECKPOINT (\S+)\s", log, re.M))}
        require(set(order) == {p.stem for p in stills}, f"Unmatched capture in {name}")
        stills.sort(key=lambda path: order[path.stem])
        require(len(stills) == row["images"] and stills, f"Frame count mismatch in {name}")
        shots = []
        for shot in stills:
            require(re.fullmatch(r"[\w.-]+\.png", shot.name, re.ASCII), f"Invalid still {shot.name}")
            with shot.open("rb") as stream:
                head, width, height = struct.unpack(">16sII", stream.read(24))
            require(head == b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR" and width and height, "Invalid PNG")
            url = f"frames/{i:03}-{shot.name}"
            shutil.copyfile(shot, out / url)
            shots.append(url)
        sample["stills"] = shots
        sample["input"] = row["input"]


def build(source, audit, out):
    legs, record = read_receipts(source, audit)
    (out / "checkpoints").mkdir(parents=True)
    (out / "frames").mkdir()
    attach(source, out, legs, record)
    data = json.dumps(record, ensure_ascii=True, allow_nan=False, separators=(",", ":")).replace("<", r"\u003c")
    (out / "journey.json").write_text(data, encoding="utf-8")
    template = (HERE / "index.html").read_text(encoding="utf-8")
    require(template.count("@@JOURNEY@@") == 1, "Missing data slot")
    (out / "index.html").write_text(template.replace("@@JOURNEY@@", data), encoding="utf-8")
    for path in (IDENTITY / "patch.svg", IDENTITY / "meridian.ttf", IDENTITY / "transit.ttf",
                 HERE / "replay.py", HERE / "README.md"):
        shutil.copyfile(path, out / path.name)
    entries = sorted(f for f in out.rglob("*") if f.is_file())
    sums = {file.relative_to(out).as_posix(): digest(file) for file in entries}
    (out / "SHA256SUMS").write_text("".join(f"{value}  {path}\n" for path, value in sums.items()),
                                    encoding="utf-8")
    return sums


def bundle(out, archive, sums):
    with ZipFile(archive, "w") as z:
        for entry in [*sums, "SHA256SUMS"]:
            z.write(out / entry, f"{TITLE}/{entry}", ZIP_STORED if entry.endswith(".png") else ZIP_DEFLATED)
    with ZipFile(archive) as check:
        for path, expected in {**sums, "SHA256SUMS": digest(out / "SHA256SUMS")}.items():
            require(hashlib.sha256(check.read(f"{TITLE}/{path}")).hexdigest() == expected, "ZIP mismatch")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("campaign", type=Path)
    parser.add_argument("audit", type=Path)
    parser.add_argument("--dest", type=Path, default=Path("dist"))
    args = parser.parse_args()
    args.dest.mkdir(exist_ok=True, parents=True)
    name = TITLE + ".zip"
    if any((args.dest / n).exists() for n in (TITLE, name)):
        parser.error("Output already exists. Choose another directory with --dest.")
    with tempfile.TemporaryDirectory(prefix="flight-", dir=args.dest) as work:
        path = Path(work)
        sums = build(args.campaign, args.audit, path / TITLE)
        bundle(path / TITLE, path / name, sums)
        (path / TITLE).rename(args.dest / TITLE)
        (path / name).rename(args.dest / name)
    print(len(sums) + 1, "verified entries")
    print(digest(args.dest / name), name)


if __name__ == "__main__":
    main()
