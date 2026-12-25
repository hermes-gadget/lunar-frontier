#!/usr/bin/env bash
# In-game stereo score masters and end fades. Keep the original takes intact.
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p assets/audio/music
ffmpeg -v error -y -i art/audio/highlands.flac -map_metadata -1 \
  -af 'afade=t=in:d=0.5,afade=t=out:st=82:d=6' -c:a libvorbis -q:a 7 \
  -metadata title="Rook Highlands" -metadata album="Lunar Frontier" assets/audio/music/highlands.ogg
