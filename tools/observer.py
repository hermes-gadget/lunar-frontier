"""Step a Linux test run with display-only feedback. No gameplay API."""
from contextlib import contextmanager
import fcntl
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
LOCK = Path(os.environ.get("LF_LOCK", "/tmp/lf-heavy.lock"))

# A batch replay can lend its already exclusive Xvfb slot between frames.
# An open file description is the ticket. The OS releases it on exit even
# if the requesting terminal disappears. No monitor or daemon is needed.
PORT = Path.home() / ".cache/lunar-frontier/display"
PENDING = PORT / "pending"
GRANT = PORT / "grant"


def between_frames():
    try:
        with PENDING.open("r") as ticket:
            PENDING.replace(GRANT)
            fcntl.flock(ticket, fcntl.LOCK_EX)
    except FileNotFoundError:
        pass


@contextmanager
def display(new):
    with LOCK.open("a") as screen:
        if new or "LF_LOCK" in os.environ:
            fcntl.flock(screen, fcntl.LOCK_EX)
            yield
            return
        PORT.mkdir(mode=0o700, parents=True, exist_ok=True)
        with (PORT / "operator").open("a") as serial:
            fcntl.flock(serial, fcntl.LOCK_EX)
            GRANT.unlink(missing_ok=True)
            staging = PORT / "ticket"
            with staging.open("w") as ticket:
                fcntl.flock(ticket, fcntl.LOCK_EX)
                staging.replace(PENDING)
                try:
                    while not GRANT.exists():
                        try:
                            fcntl.flock(screen, fcntl.LOCK_EX | fcntl.LOCK_NB)
                            break
                        except BlockingIOError:
                            time.sleep(.025)
                    yield
                finally:
                    PENDING.unlink(missing_ok=True)
                    GRANT.unlink(missing_ok=True)


def running(pid):
    # Xvfb runs on Linux. A launcher awaiting collection can still have a
    # PID after quitting, but it can no longer submit a frame.
    try:
        state = Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()[0]
    except (FileNotFoundError, ProcessLookupError):
        return False
    return state not in {"Z", "X"}


def wait_for(path, pid):
    end = time.monotonic() + 600
    while not path.exists():
        if not running(pid):
            # The final reply may have been atomically renamed while the
            # launcher was exiting. Prefer it over the closed-window notice.
            if path.exists():
                return
            raise SystemExit(f"Observer closed without a frame. See {path.parent}/observer.log")
        if time.monotonic() > end:
            raise SystemExit(f"Check {path.parent}/observer.log before sending more inputs")
        time.sleep(0.035)


def session_folder(name):
    folder = Path(name).resolve()
    if not folder.is_dir() or not folder.name.startswith("lf-observer-") or folder.stat().st_uid != os.getuid():
        raise SystemExit("Choose the observer directory printed by open")
    return folder


def resume_saves(source, folder):
    # A fresh control channel and frame numbering keep the first pass
    # intact. The game still reads and validates its own save envelopes.
    relative = Path("godot/app_userdata/Lunar Frontier 3/colonies")
    origin = (source / relative).resolve()
    if not origin.is_relative_to(source) or not origin.is_dir():
        raise SystemExit("Observer has no private colony directory")
    slots = [p for p in sorted(origin.glob("*.lfc*")) if p.is_file()
             and not p.is_symlink() and p.name.endswith((".lfc", ".lfc.previous"))]
    if not slots:
        raise SystemExit("No saved colony in the selected observer")
    dest = folder / relative
    dest.mkdir(parents=True)
    for slot in slots:
        shutil.copy2(slot, dest / slot.name)
    # The separate run records are part of the profile. Resuming only
    # slot files could reset grace or resurrect a retired pilot.
    records = origin / "expeditions"
    if not records.is_symlink() and records.is_dir():
        for record in records.iterdir():
            if not re.fullmatch(r"[0-9a-f]{32}\.(grace|ended)(\.part)?", record.name):
                continue
            if record.is_symlink() or not record.is_file():
                continue
            (dest / "expeditions").mkdir(exist_ok=True)
            shutil.copy2(record, dest / "expeditions" / record.name)


@contextmanager
def controller(folder):
    # Recovery must not collect a live client's reply or need a display
    # lease. A local advisory lock is released even on terminal loss.
    with (folder / "controller").open("a") as handle:
        try:
            fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise SystemExit("Observer busy. The current client is still connected.")
        yield


def recover(folder):
    with controller(folder):
        reply = folder / "reply"
        if (folder / "input").exists() and not reply.exists():
            wait_for(reply, int((folder / "owner").read_text()))
        receive(reply)


def receive(reply):
    # Godot renames its finished reply into place, so an interrupted
    # controller can collect it without issuing another gameplay input.
    try:
        content = reply.read_text()
        reply.unlink()
    except FileNotFoundError:
        raise SystemExit("No completed reply. Check inputs.txt and observer.log before retrying.")
    print(content)


def main():
    if (len(sys.argv) < 2 or (sys.argv[1] == "resume" and len(sys.argv) < 3)
            or (sys.argv[1] == "receive" and len(sys.argv) != 3)):
        raise SystemExit("python3 tools/observer.py open [1280x720]\n"
                         "python3 tools/observer.py resume DIRECTORY [1280x720]\n"
                         "python3 tools/observer.py receive DIRECTORY\n"
                         "python3 tools/observer.py DIRECTORY [inputs ... | exit]")
    if sys.argv[1] == "--between-frames":
        return between_frames()
    if sys.argv[1] == "receive":
        return recover(session_folder(sys.argv[2]))
    resume = sys.argv[1] == "resume"
    new = resume or sys.argv[1] == "open"
    folder = Path(tempfile.mkdtemp(prefix="lf-observer-")) if new else session_folder(sys.argv[1])
    if resume:
        resume_saves(session_folder(sys.argv[2]), folder)
    size_at = 3 if resume else 2
    print(folder, flush=True)
    inbox = folder / "input"
    reply = folder / "reply"
    with controller(folder), display(new and not resume):
        if new:
            command = ["xvfb-run", "-a", "-s", "-screen 0 2560x1600x24", "tools/lf",
                       "--display-driver", "x11", "--audio-driver", "Dummy",
                       "--rendering-method", "forward_plus",
                       "--resolution", sys.argv[size_at] if len(sys.argv) > size_at else "1280x720",
                       "--windowed", "--disable-vsync", "--fixed-fps", "60",
                       "--single-threaded-scene", "--disable-render-loop",
                       "-s", "tools/observer.gd", "--", "--keep-window", "--quality=low"]
            with (folder / "observer.log").open("w") as output:
                job = subprocess.Popen(command, cwd=ROOT, env={**os.environ, "LF_PROFILE": str(folder)},
                                       stdin=subprocess.DEVNULL, stdout=output,
                                       stderr=subprocess.STDOUT, start_new_session=True)
                pid = job.pid
                (folder / "owner").write_text(str(pid))
        else:
            batch = " ".join(sys.argv[2:]).strip() or "see"
            pid = int((folder / "owner").read_text())
            if not running(pid):
                raise SystemExit(f"Observer already closed. See {folder}/observer.log")
            if inbox.exists() or reply.exists():
                raise SystemExit("Observer busy. If the previous client disconnected, run "
                                 f"python3 tools/observer.py receive {folder}")
            with (folder / "inputs.txt").open("a") as log:
                log.write(batch + "\n")
            temp = folder / "input.tmp"
            temp.write_text(batch)
            temp.replace(inbox)
        wait_for(reply, pid)
        receive(reply)


if __name__ == "__main__":
    main()
