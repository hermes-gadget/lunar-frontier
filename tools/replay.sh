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
scratch=""
if [[ -z "${LF_PROFILE:-}" ]]; then
    scratch="$(mktemp -d "${TMPDIR:-/tmp}/lf-replay-XXXXXXXX")"
    export LF_PROFILE="$scratch"
fi
if [[ -z "${LF_LOCK:-}" ]] && command -v python3 >/dev/null && [[ -f tools/observer.py ]]; then
    export LF_DISPLAY_QUEUE="$HOME/.cache/lunar-frontier/display/pending"
fi
# A script fault can abort just one coroutine. Godot can still run finish(),
# report zero failed assertions and return success after skipping the screens.
log="$(mktemp "${TMPDIR:-/tmp}/lf-render-XXXXXXXX")"
status=0
flock "${LF_LOCK:-/tmp/lf-heavy.lock}" xvfb-run -a -s "-screen 0 2560x1600x24" \
    tools/lf --verbose --display-driver x11 --audio-driver Dummy --rendering-method "$method" \
    --resolution "$size" --windowed --disable-vsync --fixed-fps 60 --disable-render-loop \
    --single-threaded-scene -s "$trial" -- --keep-window "--frames=$out" "$@" 2>&1 | tee "$log" || status=$?
if ((status)) || [[ ! -s "$log" ]] || grep -Eq '^(ERROR:|SCRIPT ERROR:|SHADER ERROR:|USER ERROR:|FATAL:|FAIL |ABORTED)|Leaked instance' "$log"; then
    printf 'Replay failed. Frames in %s\nProfile is %s\nLog is %s\n' "$out" "$LF_PROFILE" "$log" >&2
    if ((status)); then exit "$status"; fi
    exit 1
fi
# Only the profile created above belongs to this invocation. Caller-provided
# profiles often hold the starting checkpoint for the next leg of a campaign.
if [[ "${LF_KEEP_TEST_FILES:-0}" == 1 ]]; then
    printf 'Kept profile %s and log %s\n' "$LF_PROFILE" "$log"
else
    if [[ -n "$scratch" ]]; then rm -r -- "$scratch"; fi
    rm -- "$log"
fi
