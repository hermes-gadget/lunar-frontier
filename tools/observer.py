"""Step a Linux test run with display-only feedback. No gameplay API."""
from contextlib import contextmanager
import fcntl
import os
from pathlib import Path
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


def wait_for(path):
    end = time.monotonic() + 600
    while not path.exists():
        if time.monotonic() > end:
            raise SystemExit(f"Check {path.parent}/observer.log before sending more inputs")
        time.sleep(0.035)


def main():
    if len(sys.argv) < 2:
        raise SystemExit("python3 tools/observer.py open [1280x720]\n"
                         "python3 tools/observer.py DIRECTORY [inputs ... | exit]")
    if sys.argv[1] == "--between-frames":
        return between_frames()
    new = sys.argv[1] == "open"
    folder = Path(tempfile.mkdtemp(prefix="lf-observer-")) if new else Path(sys.argv[1]).resolve()
    if not folder.is_dir() or not folder.name.startswith("lf-observer-") or folder.stat().st_uid != os.getuid():
        raise SystemExit("Choose the observer directory printed by open")
    print(folder, flush=True)
    inbox = folder / "input"
    reply = folder / "reply"
    with display(new):
        if new:
            command = ["xvfb-run", "-a", "-s", "-screen 0 2560x1600x24", "tools/lf",
                       "--display-driver", "x11", "--audio-driver", "Dummy",
                       "--rendering-method", "forward_plus",
                       "--resolution", sys.argv[2] if len(sys.argv) > 2 else "1280x720",
                       "--windowed", "--disable-vsync", "--fixed-fps", "60",
                       "--single-threaded-scene", "--disable-render-loop",
                       "-s", "tools/observer.gd", "--", "--keep-window", "--quality=low"]
            with (folder / "observer.log").open("w") as output:
                job = subprocess.Popen(command, cwd=ROOT, env={**os.environ, "LF_PROFILE": str(folder)},
                                       stdin=subprocess.DEVNULL, stdout=output,
                                       stderr=subprocess.STDOUT, start_new_session=True)
                (folder / "owner").write_text(str(job.pid))
        else:
            batch = " ".join(sys.argv[2:]).strip() or "see"
            try:
                os.kill(int((folder / "owner").read_text()), 0)
            except ProcessLookupError:
                raise SystemExit(f"Observer already closed. See {folder}/observer.log")
            if inbox.exists() or reply.exists():
                raise SystemExit("Observer is busy or still has an unread reply")
            with (folder / "inputs.txt").open("a") as log:
                log.write(batch + "\n")
            temp = folder / "input.tmp"
            temp.write_text(batch)
            temp.replace(inbox)
        wait_for(reply)
        content = reply.read_text()
        reply.unlink()
        print(content)


if __name__ == "__main__":
    main()
