"""Private Godot checks for the service monitor and real workshop rows."""
from argparse import ArgumentParser
from pathlib import Path
import os
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(tempfile.gettempdir()) / "lf-art" / "condition"


def exercise(dst, args):
    project = dst / "mini"
    names = ["monitor"]
    if args.campaign:
        names.append("workshop")
    targets = ["tests/condition/" + name + ".gd" for name in names]
    files = list(targets)
    if args.campaign:
        files += ["assets/terrain/polar_%d.lfh" % i for i in range(4)]
    while files:
        relative = files.pop()
        target = project / relative
        if target.exists():
            continue
        target.parent.mkdir(parents=True, exist_ok=True)
        source = ROOT / relative
        shutil.copyfile(source, target)
        if target.suffix == ".gd":
            files.extend(re.findall(r'preload\("res://([^"]+)"\)', target.read_text()))
    (project / "project.godot").write_text(
        'config_version=5\n[application]\nconfig/name="Plant condition"\n'
        '[rendering]\nrenderer/rendering_method="gl_compatibility"\n'
        '[threading]\nworker_pool/max_threads=3\n')
    env = os.environ.copy()
    for key in ("DISPLAY", "XAUTHORITY", "WAYLAND_DISPLAY", "DBUS_SESSION_BUS_ADDRESS"):
        env.pop(key, None)
    for key in ("HOME", "TMPDIR", "XDG_DATA_HOME", "XDG_CACHE_HOME", "XDG_RUNTIME_DIR",
                "XDG_CONFIG_HOME", "XDG_STATE_HOME"):
        (dst / key).mkdir(mode=0o700)
        env[key] = str(dst / key)
    env.update(OPENBLAS_NUM_THREADS="1", OMP_NUM_THREADS="1")
    engine = [args.godot, "--path", str(project), "--headless", "--audio-driver", "Dummy"]
    commands = [["--script", "res://" + name] for name in targets]
    if args.campaign:
        commands.insert(0, ["--editor", "--import"])
    for command in commands:
        result = subprocess.run(engine + command, env=env, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, text=True, timeout=120)
        if result.returncode or "ERROR:" in result.stdout:
            print(result.stdout, flush=True)
            raise RuntimeError("Plant condition check failed")
        if command[0] == "--script":
            print(result.stdout, flush=True)
            if "Condition checks passed" not in result.stdout:
                raise RuntimeError("Missing verification result")


if __name__ == "__main__":
    parser = ArgumentParser()
    parser.add_argument("--godot", default=shutil.which("godot"))
    parser.add_argument("--campaign", action="store_true")
    options = parser.parse_args()
    OUT.mkdir(exist_ok=True, parents=True)
    with tempfile.TemporaryDirectory(dir=OUT) as folder:
        exercise(Path(folder), options)
