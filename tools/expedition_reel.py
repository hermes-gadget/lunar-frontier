#!/usr/bin/env python3
"""Cut First Breath from consecutive, native 30 fps expedition captures.

Use --capture with a replay directory to record one or more groups. The cut
requires a clock.csv for each group. Every adjacent frame within a shot
must be exactly two physics ticks after its predecessor.
No interpolated frames, time remapping or sound library downloads.
"""
from __future__ import annotations

import argparse
import csv
import json
import os
import re
import shutil
import subprocess
import tempfile
from dataclasses import dataclass
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

if __package__:
    from . import frontier, teaser
else:
    import frontier
    import teaser

SIZE = (1280, 720)
NAME = "Lunar-Frontier-First-Breath"
FPS = teaser.FPS


@dataclass(frozen=True)
class Cut:
    at: int               # First output frame
    take: str
    frame: int            # First input frame
    numeral: str = ""


# Cuts are locked to the original, locally recorded radio and score.
CUTS = (
    Cut(0, "flight", 48, "3"),
    Cut(24, "flight", 398, "2"),
    Cut(48, "flight", 533, "1"),
    Cut(72, "down", 28),
    Cut(108, "down", 255),
    Cut(144, "scan", 5),
    Cut(168, "cutter", 3),
    Cut(192, "shell", 6),
    Cut(216, "liner", 13),
    Cut(236, "door", 40),
    Cut(264, "inside", 29),
    Cut(288, "drive", 36),
    Cut(336, "road", 24),
    Cut(384, "line", 2),
    Cut(432, "cave", 5),
    Cut(468, "train", 10),
    Cut(516, "flight", 115),
    Cut(564, "flight", 219),
    Cut(600, "flight", 431),
    Cut(630, "flight", 493),
    Cut(648, "flight", 629),
    Cut(720, "flight", 738),
    Cut(768, "flight", 834),
    Cut(816, "flight", 935),
    Cut(864, "flight", 1298),
    Cut(898, "flight", 1588),
    Cut(932, "flight", 2527),
    Cut(974, "flight", 2916),
)


def cuts():
    for i, shot in enumerate(CUTS):
        end = CUTS[i + 1].at if i + 1 < len(CUTS) else teaser.TITLE
        if end <= shot.at:
            raise ValueError(f"Invalid cut at {shot.at}")
        yield shot, end - shot.at


def inventory():
    frames: dict[str, list[tuple[int, int]]] = {}
    for shot, n in cuts():
        frames.setdefault(shot.take, []).append((shot.frame, shot.frame + n - 1))
    return {name: sorted(ranges) for name, ranges in frames.items()}


# The first two reels start without a save. Everything else continues the
# ordinary input replay using exactly the checkpoint whose hash appears in the replay log.
OPENING = ("scan", "cutter", "shell", "liner", "door", "inside")
SAVES = {
    "drive": ("rollout", 96),
    "road": ("bench_road", 76),
    "line": ("line", 54),
    "cave": ("descent", 46),
    "train": ("ore_express", 60),
    "flight": ("transfer_fuel", 3390),
}
GROUPS = ("down", "opening", *SAVES)


def folder_for(root, take):
    return root / ("opening" if take in OPENING else take)


def capture_flags(group):
    ranges = inventory()
    if group == "opening":
        trim = []
        for take in OPENING:
            (a, b), = ranges[take]
            trim.append(f"{take}:{a}-{b}")
        return ["--take=opening", "--only=" + ",".join(OPENING), "--trim=" + ",".join(trim)]
    flags = ["--take=opening", "--only=down"] if group == "down" else ["--take=" + group]
    if group in SAVES:
        flags.append(f"--count={SAVES[group][1]}")
    return flags + ["--sections=" + ",".join(f"{a}-{b}" for a, b in ranges[group])]


def checkpoint(campaign, group):
    if group not in SAVES:
        return None
    name = SAVES[group][0]
    path = campaign / name / "quick.lfc"
    report = json.loads((campaign / "report.json").read_text(encoding="utf-8"))
    leg = next((item for item in report["legs"] if item["chapter"] == name), None)
    if not leg or not path.is_file() or frontier.digest(path) != leg["output"]:
        raise ValueError(f"Missing or changed checkpoint {path}")
    return path


def capture(root, campaign, groups):
    # Reserve each group separately so interrupted jobs can resume without
    # touching other takes or the original campaign's save files.
    files = {g: checkpoint(campaign, g) for g in groups}
    for group, save in files.items():
        folder = root / group
        folder.mkdir(parents=True, exist_ok=False)
        command = ["tools/lf", "--resolution", "1280x720", "--rendering-method", "gl_compatibility",
                   "--audio-driver", "Dummy", "--single-threaded-scene", "--fixed-fps", "60",
                   "-s", "tests/frontier/field_reel.gd", "--", "--quality=medium", "--keep-window",
                   *capture_flags(group)]
        if not os.getenv("DISPLAY"):
            command[:0] = ["xvfb-run", "-a", "-s", "-screen 0 1920x1080x24"]
        command[:0] = ["flock", "/tmp/lf-heavy.lock"]
        print(f"Recording {group} in {folder}", flush=True)
        with tempfile.TemporaryDirectory(prefix="lf-film-", dir="/tmp") as profile:
            if save:
                target = Path(profile) / frontier.SAVE
                target.parent.mkdir(parents=True)
                shutil.copyfile(save, target)
            log = folder / "run.log"
            with log.open("w") as stream:
                env = dict(os.environ, LF_FRAMES=str(folder), LF_PROFILE=profile)
                result = subprocess.run(command, cwd=teaser.ROOT, env=env,
                                        stdout=stream, stderr=subprocess.STDOUT)
            record = log.read_text(errors="replace")
            if result.returncode or frontier.FAILURE.search(record) or not re.search(r"^Frontier integration +\d+ checks +0 failures$", record, re.M):
                raise RuntimeError(f"Review {log}")
        for shot, duration in cuts():
            if folder_for(root, shot.take) == folder:
                for _ in raw_frames(root, shot, duration, {}):
                    pass


def load_clock(folder: Path):
    clock = folder / "clock.csv"
    rows = {}
    with clock.open(newline="", encoding="utf-8") as f:
        for row in csv.DictReader(f):
            key = (row["take"], int(row["frame"]))
            if key in rows:
                raise ValueError(f"Duplicate frame {key} in {clock}")
            rows[key] = (int(row["tick"]), [float(row[k]) for k in ("x", "y", "z")])
    return rows


def raw_frames(root: Path, cut: Cut, count: int, clocks):
    folder = folder_for(root, cut.take)
    if folder not in clocks:
        clocks[folder] = load_clock(folder)
    before = None
    for index in range(cut.frame, cut.frame + count):
        src = folder / f"{cut.take}_{index:04d}.png"
        tick, _ = clocks[folder][(cut.take, index)]
        if before is not None and tick != before + 2:
            raise ValueError(f"Capture timing gap at {src}")
        before = tick
        pic = cv2.imread(str(src))
        if pic is None or pic.shape != (SIZE[1], SIZE[0], 3):
            raise ValueError(f"Missing or wrong-size capture {src}")
        yield pic


def travel_metrics(rows, shot, duration):
    positions = [rows[(shot.take, shot.frame + n)][1] for n in range(duration)]
    vectors = np.diff(np.asarray(positions), axis=0)
    step = np.linalg.norm(vectors, axis=1)
    if not np.isfinite(step).all() or not np.all(step > 0):
        raise ValueError(f"Transport camera stopped in {shot}")
    change = np.linalg.norm(np.diff(vectors, axis=0), axis=1)
    return {"metres": round(float(step.sum()), 4),
            "max_step_m": round(float(step.max()), 5),
            "max_vector_change_m": round(float(change.max()), 5),
            "at_frame": int(change.argmax()) + 2 + shot.at}


def counter(pic, masks, number, t):
    """Keep the centre of the shot clear during the three pickup counts."""
    alpha = masks[number]
    left, top = 76, 251
    width, height = 235, 198
    block = pic[top:top+height, left:left+width]
    fade = np.linspace(.46, 0., 505, dtype=np.float32)
    pic[:, :505] = np.uint8(pic[:, :505] * (1. - fade[None, :, None]))
    block[:] = (1. - alpha) * block + alpha * [227, 240, 243]
    start = left+47
    pic[454:464, start:start+round(146*(1.-t))] = (36, 107, 255)


def title_card():
    font = ImageFont.truetype(str(teaser.IDENTITY / "transit.ttf"), 25)
    plate = Image.new("L", (544, 44))
    ImageDraw.Draw(plate).text((272, 22), "F I R S T    B R E A T H", anchor="mm", fill=255, font=font)
    stamp = np.asarray(plate, dtype=np.float32)[:, :, None] / 255
    for i, original in enumerate(teaser.end_card()):
        frame = cv2.resize(original, SIZE, interpolation=cv2.INTER_AREA)
        level = min(1., max(0., (i - 10)/8.), max(0., (86 - i)/9.))
        if level:
            frame[540:584,368:912] = np.uint8(stamp * [53, 132, 254] * level)
        yield frame


def frames(root, report):
    masks = {n: cv2.resize(mask, (235, 198), interpolation=cv2.INTER_AREA)[:, :, None]
             for n, mask in teaser.slates().items()}
    clocks = {}
    for shot, duration in cuts():
        previous = None
        differences = []
        for offset, pic in enumerate(raw_frames(root, shot, duration, clocks)):
            thumb = cv2.resize(pic, (320,180), interpolation=cv2.INTER_AREA)
            if previous is not None:
                differences.append(float(cv2.absdiff(thumb, previous).mean()))
            previous = thumb
            image = cv2.LUT(pic, teaser.LIFT)
            if shot.numeral:
                counter(image, masks, shot.numeral, offset/duration)
            yield image
        report.append(dict(start=shot.at, take=shot.take, first=shot.frame, count=duration,
                           clock=True,
                           repeated=[i+1 for i,v in enumerate(differences) if v==0.],
                           mean_delta=round(float(np.mean(differences)),3),
                           largest_delta=round(max(differences),3),
                           largest_frame=1+int(np.argmax(differences))))
        if shot.take in ("drive", "road", "train"):
            if any(v == 0. for v in differences):
                raise ValueError(f"Duplicate transport frame in {shot}")
            report[-1]["travel"] = travel_metrics(clocks[folder_for(root, shot.take)], shot, duration)
    yield from title_card()


def verify_movie(movie: Path):
    """Check the delivered stream as well as the camera records used to make it."""
    command = ["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_frames",
               "-show_entries", "frame=pts_time", "-of", "json", str(movie)]
    pts = json.loads(subprocess.check_output(command))["frames"]
    if len(pts) != teaser.TOTAL or any(abs(float(f["pts_time"]) - i / FPS) > .000001
                                       for i, f in enumerate(pts)):
        raise ValueError("Movie frame count or display times do not match the cut")
    subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-xerror", "-threads", "2",
                    "-i", str(movie), "-map", "0", "-f", "null", "-"], check=True)
    starts = {c.at for c in CUTS}
    comparisons = 0
    stream = cv2.VideoCapture(str(movie))
    try:
        previous = None
        for i in range(teaser.TOTAL):
            ok, image = stream.read()
            if not ok or image.shape != (SIZE[1], SIZE[0], 3):
                raise ValueError(f"Cannot decode the expected picture at frame {i}")
            if i >= teaser.TITLE:
                continue  # The end card holds on the title by design.
            thumb = cv2.resize(image, (320, 180), interpolation=cv2.INTER_AREA)
            if i not in starts:
                comparisons += 1
                if np.array_equal(previous, thumb):
                    raise ValueError(f"Repeated in-shot frame at {i} ({i / FPS:.3f} s)")
            previous = thumb
    finally:
        stream.release()
    print(f"{len(pts)} frames at {FPS} fps, {len(starts)} shots, {comparisons} checked pairs")


def encode(source: Path, output: Path):
    output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output, prefix="reel-") as temp:
        work = Path(temp)
        teaser.mix_audio(work / "mix.raw")
        dest = work / f"{NAME}.mp4"
        command = [
            "ffmpeg", "-nostdin", "-v", "error", "-xerror", "-filter_threads", "1",
            "-f", "rawvideo", "-video_size", "1280x720", "-pix_fmt", "bgr24",
            "-framerate", str(FPS), "-threads", "1", "-i", "pipe:0",
            "-f", "f32le", "-ar", str(teaser.RATE), "-ac", "2", "-i", str(work / "mix.raw"),
            "-map", "0:v", "-map", "1:a", "-vf", "scale=out_color_matrix=bt709,format=yuv420p",
            "-c:v", "libx264", "-preset", "medium", "-crf", "15", "-threads:v", "3",
            "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
            "-g", "48", "-c:a", "aac", "-b:a", "320k", "-movflags", "+faststart",
            "-metadata", "title=Lunar Frontier | First Breath", "-metadata:s:a:0", "language=eng",
            "-y", str(dest)]
        report = []
        with subprocess.Popen(command, stdin=subprocess.PIPE) as pipe:
            try:
                count = 0
                for pic in frames(source, report):
                    pipe.stdin.write(pic.tobytes())
                    count += 1
            finally:
                pipe.stdin.close()
            if pipe.wait() or count != teaser.TOTAL:
                raise RuntimeError(f"Invalid encode after {count} frames")
        verify_movie(dest)
        (output / f"{NAME}.json").write_text(json.dumps(report, indent=2)+"\n")
        teaser.captions(output / f"{NAME}.en.srt")
        os.replace(dest, output / dest.name)
        print(output / dest.name, count, "frames")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("frames", type=Path, nargs="?")
    parser.add_argument("--out", type=Path, default=teaser.ROOT / "dist")
    parser.add_argument("--capture", type=Path, metavar="CAMPAIGN", help="Record takes from tools/frontier.py")
    parser.add_argument("--only", choices=GROUPS, nargs="+", help="Limit the capture to these groups")
    parser.add_argument("--verify", type=Path, metavar="MOVIE", help="Validate an encoded First Breath movie")
    options = parser.parse_args()
    if options.verify:
        if options.frames or options.capture or options.only:
            parser.error("--verify accepts a movie by itself")
        verify_movie(options.verify)
        return
    if options.only and not options.capture:
        parser.error("--only requires --capture")
    if options.capture:
        if not options.frames:
            parser.error("Choose an output directory for the frames")
        capture(options.frames.resolve(), options.capture.resolve(), options.only or GROUPS)
        return
    if options.frames is None:
        for take, ranges in inventory().items():
            print(take, "--sections=" + ",".join(f"{a}-{b}" for a,b in ranges))
        return
    encode(options.frames, options.out)


if __name__ == "__main__":
    main()
