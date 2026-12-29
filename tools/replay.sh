#!/usr/bin/env bash
# Frame-selected real game input replay. Replaces no runtime asset or scene.
set -euo pipefail
cd "$(dirname "$0")/.."
out="${1:-$PWD/captures/flight}"
shift || true
mkdir -p "$out"
out="$(realpath "$out")"
size="${LF_SIZE:-1280x720}"
method="${LF_RENDERER:-forward_plus}"
trial="${LF_TRIAL:-tests/visual/flight.gd}"
export LF_PROFILE="${LF_PROFILE:-$(mktemp -d /tmp/lf-replay-XXXXXXXX)}"
if [[ -z "${LF_LOCK:-}" ]] && command -v python3 >/dev/null && [[ -f tools/observer.py ]]; then
    export LF_DISPLAY_QUEUE="$HOME/.cache/lunar-frontier/display/pending"
fi
# A script fault can abort just one coroutine. Godot can still run finish(),
# report zero failed assertions and return success after skipping the screens.
log="$(mktemp "${TMPDIR:-/tmp}/lf-render-XXXXXXXX")"
trap 'rm -f -- "$log"' EXIT
flock "${LF_LOCK:-/tmp/lf-heavy.lock}" xvfb-run -a -s "-screen 0 2560x1600x24" \
    tools/lf --verbose --display-driver x11 --audio-driver Dummy --rendering-method "$method" \
    --resolution "$size" --windowed --disable-vsync --fixed-fps 60 --disable-render-loop \
    --single-threaded-scene -s "$trial" -- --keep-window "--frames=$out" "$@" 2>&1 | tee "$log"
if grep -Eq '^(ERROR:|SCRIPT ERROR:|SHADER ERROR:|USER ERROR:|FATAL:|FAIL |ABORTED)|Leaked instance' "$log"; then
    printf 'Replay failed. Review the diagnostic above and the output in %s\n' "$out" >&2
    exit 1
fi
