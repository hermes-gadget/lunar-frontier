"""Render the clean, edited crew stems as mono radio cues.

The countdown and breaths stay sample-accurate. The short greeting is cut
in the original pause after Inez gives her name.
Run from anywhere with python3 and a build of FFmpeg containing libvorbis.
"""
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[3]
DEST = ROOT / "assets/audio/radio"
DEST.mkdir(exist_ok=True)
HEADSET = ("highpass=f=105:p=2,lowpass=f=8850:p=2,"
           "equalizer=f=2280:t=q:w=1.3:g=1.5,acompressor=threshold=0.07:"
           "ratio=2.5:attack=8:release=105:knee=3:link=average:detection=rms")
def render(stem, cue, trim=""):
    ff = ["ffmpeg", "-nostdin", "-hide_banner", "-nostats", "-i", str(stem)]
    chain = trim + HEADSET
    probe = subprocess.run(ff + ["-af", chain + ",loudnorm=print_format=json",
                           "-f","null","-"], capture_output=True, text=True, check=True)
    info = json.loads(probe.stderr[probe.stderr.rfind("{"):])
    goal = -22.5 if cue in {"sam_burn", "noor_farewell"} else -20.5
    gain = min(goal-float(info["input_i"]), -1.4-float(info["input_tp"]))
    output = DEST / (cue + ".ogg")
    subprocess.run(ff + ["-loglevel", "error", "-y", "-map_metadata", "-1", "-af",
        f"{chain},volume={gain:.2f}dB,alimiter=limit=0.69:level=disabled:latency=1",
        "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis",
        "-ar", "48000", "-ac", "1", "-q:a", "6", str(output)], check=True)
    print(f"{cue:20s}  {gain:+6.2f} dB")


if __name__ == "__main__":
    for source in sorted(Path(__file__).parent.glob("*.flac")):
        render(source, source.stem)
        if source.stem == "inez_ramp":
            render(source, "inez_aboard", "atrim=end=2.16,afade=t=out:st=2.06:d=0.1,")
