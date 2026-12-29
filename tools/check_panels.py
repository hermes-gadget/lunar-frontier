#!/usr/bin/env python3
"""Review panel capture JSONL in window pixels. Reads the evidence in place."""

import argparse
from itertools import combinations
import json
from math import isfinite
from pathlib import Path
import re
import struct
import sys


def finite_number(value):
    if type(value) not in (int, float) or not isfinite(value):
        raise ValueError(f"expected a finite number, got {value!r}")
    return value


def dimensions(value):
    if not isinstance(value, list) or len(value) != 2:
        raise ValueError(f"expected dimensions, got {value!r}")
    if any(type(n) is not int or n <= 0 for n in value):
        raise ValueError(f"expected positive integer dimensions, got {value!r}")
    return tuple(value)


def png_size(path):
    with path.open("rb") as image:
        header = image.read(24)
    if len(header) != 24 or header[:16] != b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR":
        raise ValueError(f"{path.name} has no valid PNG header")
    return struct.unpack(">II", header[16:])


def coverage(row):
    if "schema" not in row:
        if re.search(r"(?:^|-)visor(?:-|$)", row["frame"]) or row["frame"] == "world-press":
            if row.get("page") or row["areas"] or row["texts"]:
                return "visor", False, False, "discarded stale legacy Book geometry"
            return "visor", False, False, "legacy visor geometry unavailable"
        if not row.get("page"):
            return "unspecified", False, False, "legacy frame has no recorded Book page"
        return row["page"], True, True, "legacy Book geometry"

    if row["schema"] != 2 or not isinstance(row.get("coverage"), dict):
        raise ValueError("unsupported measurement schema")
    text = row["coverage"]["texts"]
    targets = row["coverage"]["targets"]
    surface = row["surface"]
    if text not in (None, "copy_calls") or targets not in (None, "book_hit_areas", "incident_hit_areas"):
        raise ValueError("unknown measurement coverage")
    if (text is None and row["texts"]) or (targets is None and row["areas"]):
        raise ValueError("geometry is present for an unmeasured category")
    expected_targets = {"book": "book_hit_areas", "incident": "incident_hit_areas"}
    if (text and surface not in ("book", "visor", "incident")) or (targets and targets != expected_targets.get(surface)):
        raise ValueError("measurement coverage does not match the recorded surface")
    if surface == "visor" and (row.get("page") != "visor" or row.get("tab") is not None):
        raise ValueError("visor record refers to a Book page or tab")
    if surface == "incident" and (row.get("page") != "incident" or row.get("tab") is not None):
        raise ValueError("incident record refers to a Book page or tab")
    return surface, text is not None, targets is not None, row.get("reason", "")


def text_overlaps(texts, window):
    width, height = window
    bands = []
    for text in texts:
        x, y, w, px = (finite_number(text[key]) for key in ("x", "y", "w", "px"))
        label = text["s"]
        if not isinstance(label, str):
            raise ValueError("expected a text label")
        if w <= 0 or px <= 0 or not label.strip():
            continue
        # Anchor the estimate to the baseline and leave typical line spacing
        # clear to avoid flagging normal adjacent lines.
        bands.append((label, max(0, x), min(width, x + w),
                      max(0, y - .75 * px), min(height, y + .15 * px), w, px))
    for a, b in combinations(bands, 2):
        name_a, left_a, right_a, top_a, bottom_a, width_a, px_a = a
        name_b, left_b, right_b, top_b, bottom_b, width_b, px_b = b
        across = min(right_a, right_b) - max(left_a, left_b)
        if across < max(2, .15 * min(width_a, width_b)):
            continue
        down = min(bottom_a, bottom_b) - max(top_a, top_b)
        if down >= max(1, .20 * min(px_a, px_b)):
            yield f"text overlap candidate {name_a!r} / {name_b!r} (~{across:.1f}×{down:.1f} px)"


def small_targets(areas, threshold):
    for area in areas:
        w, h = (finite_number(area[key]) for key in ("w", "h"))
        if min(w, h) < threshold:
            yield f"{area['id']} {w:g}×{h:g}"


def check_frame(row, path, args):
    frame = row["frame"]
    if not isinstance(frame, str) or not frame or Path(frame).name != frame or frame in (".", ".."):
        raise ValueError(f"invalid frame name {frame!r}")
    window = dimensions(row["window"])
    if args.expect_window and window != tuple(args.expect_window):
        raise ValueError(f"recorded window {window} differs from expected {tuple(args.expect_window)}")
    if not all(isinstance(row[key], list) for key in ("areas", "texts")):
        raise ValueError("areas and texts must be lists")
    surface, text, targets, note = coverage(row)
    findings = list(text_overlaps(row["texts"], window)) if text else []
    small = list(small_targets(row["areas"], args.min_target_px)) if targets else []
    if small:
        findings.append(f"registered targets below {args.min_target_px:g} px · " + ", ".join(small))
    if args.check_png:
        pixel_size = png_size(path.with_name(frame + ".png"))
        if "image_size" in row and dimensions(row["image_size"]) != pixel_size:
            raise ValueError(f"PNG dimensions {pixel_size} differ from recorded image_size {row['image_size']}")
        if pixel_size != window:
            findings.append(f"PNG {pixel_size[0]}×{pixel_size[1]} differs from the window pixel grid")
    text_status = f"{len(row['texts'])} text draws" if text else "text unmeasured"
    target_status = f"{len(row['areas'])} targets" if targets else "targets unmeasured"
    print(f"{frame} [{window[0]}×{window[1]}, {surface}] · {text_status}, {target_status}"
          + (f" · {note}" if note else ""))
    for finding in findings:
        print("  " + finding)
    return len(findings)


def check_file(path, args):
    print(path)
    seen = set()
    findings = 0
    errors = 0
    with path.open(encoding="utf-8") as records:
        for line_no, line in enumerate(records, 1):
            if not line.strip():
                continue
            try:
                row = json.loads(line)
                if not isinstance(row, dict) or not isinstance(row.get("frame"), str):
                    raise ValueError("expected a panel record with a frame name")
                frame = row["frame"]
                if frame in seen:
                    raise ValueError(f"duplicate frame {frame!r}. Use a fresh capture directory.")
                seen.add(frame)
                findings += check_frame(row, path, args)
            except (KeyError, TypeError, ValueError, OSError) as error:
                print(f"{path}:{line_no} {error}", file=sys.stderr)
                errors += 1
    if not seen and not errors:
        print(f"{path} contains no panel records", file=sys.stderr)
        errors += 1
    return findings, errors


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("measurements", type=Path, nargs="+", help="paths to measure.jsonl")
    parser.add_argument("--min-target-px", type=float, default=24,
                        help="report registered targets below this shorter side (24 by default)")
    parser.add_argument("--check-png", action="store_true", help="compare sibling PNG dimensions with recorded dimensions")
    parser.add_argument("--expect-window", type=int, nargs=2, metavar=("WIDTH", "HEIGHT"),
                        help="require the same recorded window size for every row in this invocation")
    parser.add_argument("--fail-on-findings", action="store_true", help="return failure for advisory findings as well as malformed evidence")
    args = parser.parse_args()
    if not isfinite(args.min_target_px) or args.min_target_px < 0:
        parser.error("--min-target-px requires a finite nonnegative number")
    if args.expect_window and min(args.expect_window) <= 0:
        parser.error("--expect-window requires positive dimensions")
    total_findings = total_errors = 0
    for path in args.measurements:
        try:
            findings, errors = check_file(path, args)
        except (OSError, UnicodeError) as error:
            print(f"{path} {error}", file=sys.stderr)
            total_errors += 1
            continue
        total_findings += findings
        total_errors += errors
    print(f"{total_findings} advisory findings, {total_errors} evidence errors")
    return int(bool(total_errors or (args.fail_on_findings and total_findings)))


if __name__ == "__main__":
    sys.exit(main())
