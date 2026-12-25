#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
size="${LF_SIZE:-960x540}"
method="${LF_RENDERER:-forward_plus}"
exec flock "${LF_LOCK:-/tmp/lf-heavy.lock}" xvfb-run -a -s "-screen 0 2048x1200x24" \
    tools/lf --display-driver x11 --audio-driver Dummy --rendering-method "$method" \
    --resolution "$size" --windowed --disable-vsync -s tests/visual/study.gd -- "$@"
