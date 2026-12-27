#!/usr/bin/env python3
"""Generate the offline process book from an imported South Pole checkout."""
from __future__ import annotations

import argparse
import base64
import json
from pathlib import Path
import os
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
NAME = "Lunar-Frontier-Process-Book.html"
ASSETS = {
    "logo": ("expedition.svg", "image/svg+xml"),
    "parts": ("components.png", "image/png"),
    "rocks": ("hand_samples.png", "image/png"),
    "machines": ("designs.png", "image/png"),
    "title": ("apogee.ttf", "font/ttf"),
}


def catalogue(project: Path) -> dict:
    with tempfile.TemporaryDirectory(prefix="lf-process-") as slot:
        output = Path(slot, "catalogue.json")
        env = dict(os.environ, LF_PROFILE=slot, LF_CACHE=str(Path(slot, "cache")))
        subprocess.run(
            [str(project / "tools" / "lf"), "--headless", "--disable-render-loop",
             "--audio-driver", "Dummy", "--script", str(HERE / "catalogue.gd"),
             "--", str(output)],
            env=env, cwd=project, check=True, timeout=90,
        )
        return json.loads(output.read_text(encoding="utf-8"))


def standalone(project: Path, data: dict) -> str:
    def read(name: str) -> str:
        return (HERE / name).read_text(encoding="utf-8")

    html = read("index.html")
    values = {
        "css": read("style.css"),
        "data": json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("<", r"\u003c"),
        "math": read("line.js"),
        "ui": read("book.js"),
    }
    for key, (name, mime) in ASSETS.items():
        asset = (project / "assets" / "identity" / name).read_bytes()
        values[key] = f"data:{mime};base64," + base64.b64encode(asset).decode("ascii")
    for key, value in values.items():
        token = "{{" + key + "}}"
        if html.count(token) != 1:
            raise ValueError(f"Expected one {token} in the process book template")
        html = html.replace(token, value)
    return html


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", type=Path, default=HERE.parents[1])
    parser.add_argument("--out", type=Path, help=f"Default is dist/{NAME}")
    parser.add_argument("--check", action="store_true", help="Compare without overwriting")
    args = parser.parse_args()
    project = args.project.resolve()
    out = (args.out or project / "dist" / NAME).resolve()
    data = catalogue(project)
    html = standalone(project, data).encode("utf-8")
    if args.check:
        if not out.is_file() or out.read_bytes() != html:
            parser.error(f"Rebuild the process book at {out}")
    else:
        out.parent.mkdir(exist_ok=True, parents=True)
        with tempfile.TemporaryDirectory(dir=out.parent, prefix=".book-") as staging:
            temp = Path(staging, NAME)
            temp.write_bytes(html)
            temp.replace(out)
    print(f"{len(data['recipes'])} recipes, {len(data['items'])} materials, {len(html):,} bytes")
    print(out)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
