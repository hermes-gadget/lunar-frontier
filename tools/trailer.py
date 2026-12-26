#!/usr/bin/env python3
"""Cut the short Lunar Frontier gameplay trailer from existing showcase PNGs.

Run with python3 tools/trailer.py /tmp/lf-reel/frames after capturing the
corresponding takes with tools/showcase.py. Needs NumPy, Pillow and ffmpeg
with libx264 and AAC. No Godot instance, downloaded media or player save.
"""
import argparse
import math
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
IDENTITY = ROOT / "assets/identity"
FPS, RATE = 30, 48_000
SIZE = (1920, 1080)

# Label, Godot take, inclusive first and last frame. All shots play at 1x.
# Cut between the gallery and the close follow shot on the score.
SHOTS = [
    ("airlock", "hatch", 6, 95),
    ("eva", "ramp", 4, 106),
    ("cargo", "crane", 92, 157),
    ("habitat", "hearth", 4, 169),
    ("pilot", "crossing", 356, 443),
    ("chase", "crossing", 953, 1033),
    ("mine", "ice", 216, 278),
    ("truck", "tern", 546, 674),
    ("lift", "ignition", 80, 145),
    ("count", "ignition", 480, 718),
    ("climb", "ignition", 771, 803),
    ("valley", "ignition", 863, 907),
    ("orbit", "ignition", 1106, 1177),
]
START = {}
frames = 0
for label, _, first, last in SHOTS:
    START[label] = frames / FPS
    frames += last - first + 1
START["title"] = frames / FPS
TITLE_LENGTH = 97
TOTAL = frames + TITLE_LENGTH


def ease(x):
    x = max(0., min(1., x))
    return x * x * (3. - 2. * x)


def patch(width):
    """Take the insignia from the game's app icon, leaving out its tile."""
    paths = ET.parse(IDENTITY / "patch.svg").findall(".//{*}path")
    emblem = Image.new("RGB", (512, 400))
    ink = ImageDraw.Draw(emblem)
    for path in paths:
        # patch.svg contains absolute straight-sided polygons, M ... Z.
        for segment in re.findall(r"M([0-9 ]+)Z", path.attrib["d"]):
            ink.polygon(list(map(int, segment.split())), fill=path.attrib["fill"])
    emblem = emblem.crop(emblem.getbbox())
    height = round(width * emblem.height / emblem.width)
    return emblem.resize((width, height), Image.Resampling.LANCZOS)


def end_card(folder):
    """A return to the landing bench. Earth sits directly below the insignia."""
    with Image.open(folder / "ramp_00143.png") as source:
        skyline = source.convert("RGB").crop((0, 190, 1920, 526))
    # Shade the foreground and keep the original mountains and Earth intact.
    ramp = Image.new("L", (1, skyline.height))
    ramp.putdata([round(255 * (1 - .72 * ease((y - 190) / 146)))
                  for y in range(skyline.height)])
    skyline = Image.composite(skyline, Image.new("RGB", skyline.size),
                              ramp.resize(skyline.size))
    mark = patch(258)
    # Supersample the wordmark so individual letters can move by subpixels.
    scale = 4
    font = ImageFont.truetype(str(IDENTITY / "meridian.ttf"), scale * 127)
    title = "LUNAR FRONTIER"
    for i in range(TITLE_LENGTH):
        card = Image.new("RGB", SIZE)
        card.paste(skyline, (0, round(772 - 26 * ease(i / TITLE_LENGTH))))
        card.paste(mark, ((SIZE[0] - mark.width) // 2, 253))
        line = Image.new("L", (SIZE[0] * scale, 120 * scale))
        draw = ImageDraw.Draw(line)
        tracking = scale * (12 + 6 * ease(i / 80))
        x = (line.width - font.getlength(title) - tracking * (len(title) - 1)) / 2
        ivory = tuple(round(c * ease((i + 1) / 9)) for c in (242, 241, 232))
        for glyph in title:
            draw.text((round(x), 110 * scale), glyph, fill=255, font=font, anchor="ls")
            x += font.getlength(glyph) + tracking
        card.paste(ivory, (0, 511, SIZE[0], 631),
                   line.resize((SIZE[0], 120), Image.Resampling.LANCZOS))
        fade = ease((TITLE_LENGTH - 4 - i) / 15)
        if fade < 1:
            card = card.point([round(x * fade) for x in range(256)] * 3)
        yield card


def audio_source(name, offset=0., duration=0.):
    suffix = ".wav" if name.startswith("effects/") else ".ogg"
    path = ROOT / "assets/audio" / (name + suffix)
    command = ["ffmpeg", "-v", "error", "-threads", "1", "-filter_threads", "1",
               "-ss", str(offset), "-i", str(path)]
    if duration:
        command += ["-t", str(duration)]
    raw = subprocess.check_output(command + ["-ar", str(RATE), "-ac", "2", "-f", "f32le", "-"])
    return np.frombuffer(raw, "<f4").reshape(-1, 2).copy()


def mix_audio(destination):
    """Layer the score, three crew members and the game's mechanical sounds."""
    mix = np.zeros((TOTAL * RATE // FPS, 2), np.float32)

    def put(data, when):
        at = round(when * RATE)
        count = min(len(mix) - at, len(data))
        mix[at:at + count] += data[:count]

    def sound(name, when, level, length=0., *, skip=0., attack=.01, tail=.06, pan=0.):
        # Levels are dBFS RMS over the selected excerpt, before the master bus.
        data = audio_source(name, skip, length)
        if length and len(data) < round((length - .01) * RATE):
            raise ValueError(f"Short source for {name}")
        data *= 10 ** (level / 20) / max(.0001, math.sqrt(float(np.mean(data ** 2))))
        data *= np.sqrt([1 - pan, 1 + pan])
        for side, seconds in ((data, attack), (data[::-1], tail)):
            n = min(len(side) // 2, round(seconds * RATE))
            side[:n] *= np.linspace(0., 1., n, dtype=np.float32)[:, None]
        put(data, when)

    def score(offset, keys):
        # Absolute trailer time and gain in dB. Duck the busy sections around
        # the lines, then match the score's final release to the title cut.
        start = keys[0][0]
        data = audio_source("music/crossing", offset, keys[-1][0] - start)
        for (left, a), (right, b) in zip(keys, keys[1:]):
            part = data[round((left - start) * RATE):round((right - start) * RATE)]
            gain = np.linspace(a / 20, b / 20, len(part), endpoint=False, dtype=np.float32)
            part *= (10 ** gain)[:, None]
        put(data, start)

    t = START
    count, title = t["count"], t["title"]
    score(0., [
        (0., -65), (.25, 13), (2.5, 12), (3.7, 9), (5.4, 10), (6.2, 12),
        (10., 11), (11.7, 8), (14., 13), (16., 8), (17.9, 10), (20.5, 12),
        (21.8, 6), (22.3, -2), (25.45, -4), (25.9, 3), (count - .23, 1), (count, -65),
    ])
    score(96.8 - (title - count), [
        (count, -65), (count + .4, -5), (count + 2, -3), (count + 5.7, -7),
        (count + 6.6, -2), (title - 3., -.5), (title - 1., -2),
        (title - .28, -3), (title + .25, 6), (title + 2.6, 6), (TOTAL / FPS, -70),
    ])

    sound("loops/cabin", 0., -29, 3.35, attack=.08, tail=.63)
    sound("loops/suit", 1.3, -32, t["pilot"] - 1., attack=.65, tail=.36)
    sound("effects/latch", .28, -26)
    sound("effects/pressure_release", .48, -27)
    sound("effects/glove", .63, -34, pan=.23)
    sound("flight/clamp", 1.49, -32)
    sound("radio/sam_fresh", 3.94, -19)
    for i in range(5):
        sound(f"effects/deck_{1 + i % 3}", t["eva"] + .18 + .71 * i,
              -30, pan=(-1) ** i * .16)
    sound("effects/crane", t["cargo"] - .13, -25, 2.54, skip=2.65, pan=-.18, tail=.3)
    sound("effects/lock", t["cargo"] + 1.75, -29, pan=-.18)
    sound("effects/submit", t["habitat"] + .78, -28)
    sound("loops/plant", t["habitat"] + .88, -26, 4.73, attack=.24, tail=.33)
    sound("flight/collar", t["habitat"] + 4.56, -32)
    sound("loops/motor", t["pilot"] - .42, -23, t["mine"] - t["pilot"] + .8,
          attack=.65, tail=.54)
    sound("effects/regulator", t["chase"] - .12, -31)
    sound("loops/plant", t["mine"] - .35, -24, 2.92, skip=6.5, attack=.4, tail=.5, pan=.12)
    sound("loops/motor", t["truck"] - .14, -29, 4.8, skip=8., attack=.21, tail=.57, pan=-.18)
    sound("radio/inez_dispatch", t["truck"] + .25, -19)
    sound("flight/hoist", t["lift"] - .29, -29, 2.48, tail=.15)
    sound("flight/dog", count - .45, -32)
    sound("radio/noor_start", count, -19)
    sound("flight/clamp", count + 4.55, -33)
    sound("flight/engine", count + 5.79, -23, title - count - 5.75, attack=.13, tail=.22)
    sound("radio/noor_farewell", title - .84, -19)

    # Round only transient peaks. Keep enough headroom for AAC reconstruction.
    mix *= 1.12
    high = np.abs(mix) > .53
    peaks = mix[high]
    mix[high] = np.sign(peaks) * (.53 + .21 * np.tanh((np.abs(peaks) - .53) / .21))
    mix.astype("<f4", copy=False).tofile(destination)


def captions(destination):
    """Optional English captions for the radio. Playback defaults vary."""
    def at(time):
        return f"00:00:{int(time):02},{round(time * 1000) % 1000:03}"

    t = START
    lines = [
        (4., 5.8, "Sam: Welcome to the Moon."),
        (t["truck"] + .32, t["truck"] + 2.5, "Inez: There goes our first driverless truck."),
        (t["truck"] + 2.5, t["lift"], "Inez: I just waved at it."),
        (t["count"], t["count"] + 2., "Noor: Guide arms clear."),
        (t["count"] + 2., t["count"] + 5.6, "Noor: Three. Two. One."),
        (t["count"] + 5.6, t["count"] + 7., "Noor: Ignition."),
        (t["title"] - .79, t["title"] + .73, "Noor: Safe travels."),
        (t["title"] + .81, t["title"] + 2.69, "Noor: See you on Mars."),
    ]
    destination.write_text("".join(
        f"{i}\n{at(start)} --> {at(end)}\n{line}\n\n"
        for i, (start, end, line) in enumerate(lines, 1)
    ), encoding="utf-8")


def encode(folder, work):
    n = 0
    for _, take, first, last in SHOTS:
        for index in range(first, last + 1):
            source = folder / f"{take}_{index:05d}.png"
            if not source.is_file():
                raise FileNotFoundError(source)
            (work / f"{n:05d}.png").symlink_to(source)
            n += 1
    for card in end_card(folder):
        card.save(work / f"{n:05d}.png", compress_level=1)
        n += 1
    assert n == TOTAL
    mix_audio(work / "mix.raw")
    captions(work / "radio.srt")
    subprocess.run([
        "ffmpeg", "-v", "warning", "-xerror", "-filter_threads", "1",
        "-threads", "1", "-framerate", str(FPS), "-i", "%05d.png",
        "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "mix.raw", "-i", "radio.srt",
        "-map", "0:v", "-map", "1:a", "-map", "2:s",
        "-vf", "scale=out_color_matrix=bt709,format=yuv420p",
        "-c:v", "libx264", "-preset", "fast", "-crf", "16", "-threads:v", "2",
        "-x264-params", "rc-lookahead=10:sync-lookahead=1", "-g", "60",
        "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
        "-c:a", "aac", "-b:a", "320k", "-c:s", "mov_text", "-disposition:s:0", "0",
        "-metadata:s:s:0", "language=eng", "-metadata:s:a:0", "language=eng",
        "-metadata", "title=Lunar Frontier | Gameplay Trailer", "-movflags", "+faststart",
        "trailer.mp4",
    ], cwd=work, check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("frames", type=Path, help="Folder of captured Godot PNGs")
    parser.add_argument("--out", type=Path, default=ROOT / "dist/Lunar-Frontier-Trailer.mp4")
    args = parser.parse_args()
    args.out.parent.mkdir(exist_ok=True, parents=True)
    with tempfile.TemporaryDirectory(prefix="lf-trailer-") as temporary:
        work = Path(temporary)
        encode(args.frames.resolve(), work)
        shutil.move(work / "trailer.mp4", args.out)
    print(f"{args.out} ({TOTAL / FPS:.2f}s)")


if __name__ == "__main__":
    main()
