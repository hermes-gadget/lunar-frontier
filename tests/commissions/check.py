"""Run the commission monitor and desk in a private Godot project."""
import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[2]
OUT = Path(tempfile.gettempdir()) / "lf-art" / "commissions"


def prepare(root, names):
    pending = ["tests/commissions/" + name + ".gd" for name in names]
    if "works" in names:
        pending += [f"assets/terrain/polar_{i}.lfh" for i in range(4)]
    while pending:
        relative = pending.pop()
        file = root / relative
        if file.exists():
            continue
        file.parent.mkdir(exist_ok=True, parents=True)
        shutil.copyfile(ROOT / relative, file)
        if file.suffix == ".gd":
            pending.extend(re.findall(r'(?:preload\(|extends )"res://([^"]+)"', file.read_text()))
    (root / "project.godot").write_text(
        'config_version=5\n[application]\nconfig/name="Colony commissions"\n'
        '[rendering]\nrenderer/rendering_method="gl_compatibility"\n'
        '[threading]\nworker_pool/max_threads=4\n')


def exercise(dst, args):
    names = ["monitor"]
    if args.works:
        names.append("works")
    if args.panel:
        names.append("panel")
    project = dst / "isolated"
    prepare(project, names)
    env = os.environ.copy()
    for key in ("DISPLAY", "XAUTHORITY", "WAYLAND_DISPLAY", "DBUS_SESSION_BUS_ADDRESS"):
        env.pop(key, None)
    for key in ("HOME", "TMPDIR", "XDG_DATA_HOME", "XDG_CACHE_HOME", "XDG_RUNTIME_DIR",
                "XDG_CONFIG_HOME", "XDG_STATE_HOME"):
        (dst / key).mkdir(mode=0o700)
        env[key] = str(dst / key)
    env.update(OPENBLAS_NUM_THREADS="1", OMP_NUM_THREADS="1", LP_NUM_THREADS="3")
    engine = [args.godot, "--path", str(project), "--audio-driver", "Dummy"]
    commands = []
    if args.works or args.panel:
        commands.append(engine + ["--headless", "--editor", "--import"])
    for name in names:
        entry = ["--script", "res://tests/commissions/" + name + ".gd"]
        if name == "panel":
            commands.append(engine + ["--headless", "--check-only"] + entry)
            screen = ["xvfb-run", "-a", "-s", "-screen 0 1600x1200x24"]
            commands.append(screen + engine + ["--display-driver", "x11", "--resolution", "1280x720",
                                              "--quit-after", "220", "--rendering-method", "gl_compatibility"] + entry +
                            ["--", str(OUT), args.prefix])
        else:
            commands.append(engine + ["--headless", "--quit-after", "120"] + entry)
    for command in commands:
        result = subprocess.run(command, env=env, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, text=True, timeout=90)
        if result.returncode or "ERROR:" in result.stdout:
            print(result.stdout, flush=True)
            raise RuntimeError("Commission check failed")
        if "--script" in command and "--check-only" not in command:
            print(result.stdout, flush=True)
            if "Commission checks passed" not in result.stdout:
                raise RuntimeError("Missing verification result")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", default=shutil.which("godot"))
    parser.add_argument("--works", action="store_true")
    parser.add_argument("--panel", action="store_true")
    parser.add_argument("--prefix", default="desk-")
    options = parser.parse_args()
    OUT.mkdir(exist_ok=True, parents=True)
    with tempfile.TemporaryDirectory(dir=OUT) as folder:
        exercise(Path(folder), options)
