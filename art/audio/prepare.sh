#!/usr/bin/env bash
# In-game stereo score masters and end fades. Keep the original takes intact.
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p assets/audio/music
ffmpeg -v error -y -i art/audio/highlands.flac -map_metadata -1 \
  -af 'afade=t=in:d=0.5,afade=t=out:st=82:d=6' -fflags +bitexact -flags:a +bitexact -c:a libvorbis -q:a 7 \
  -metadata title="Rook Highlands" -metadata album="Lunar Frontier" assets/audio/music/highlands.ogg

python3 art/audio/radio/prepare.py
bash art/audio/flight.sh
mkdir -p assets/audio/loops assets/audio/effects
# Cross the end over the beginning, leaving contiguous original samples at the seam.
python3 art/audio/seam.py cabin 27 1.0 28.5
python3 art/audio/seam.py motor 18 3.5 18.7
python3 art/audio/seam.py suit 13 0.4 23.2

extract_foley() {
    local input="$1" dest="$2" start="$3" duration="$4" gain="$5"
    local fade
    fade=$(awk "BEGIN {print $duration - 0.08}")
    ffmpeg -v error -y -ss "$start" -t "$duration" -i "art/audio/$input.flac" -ac 1 -ar 48000 -map_metadata -1 \
       -af "volume=${gain}dB,afade=t=in:d=0.012,afade=t=out:st=$fade:d=0.08" "assets/audio/effects/$dest.wav"
}
extract_foley hatch pressure_release 0.35 2.97 2.0
extract_foley hatch lock 0.37 0.93 1.5
extract_foley hatch latch 2.13 0.69 7.0
extract_foley boots heel_1 0.48 0.71 3
extract_foley boots heel_2 2.70 0.79 1
extract_foley boots heel_3 4.91 0.82 0
python3 art/audio/seam.py plant 0 1.5 18.4
extract_foley boots_deck deck_1 0.145 0.86 6
extract_foley boots_deck deck_2 1.15 0.88 6
extract_foley boots_deck deck_3 2.12 1.12 5
extract_foley fabric glove 0.56 1.42 5
extract_foley servos crane 0.1 5.6 32
extract_foley eva_release regulator 0 0.62 4
extract_foley keys select 1.28 0.28 -4
extract_foley keys submit 2.97 0.41 -3
extract_foley keys back 4.74 0.45 -5
extract_foley pulse scan 1.808 0.81 -4
for file in assets/audio/loops/*.ogg assets/audio/effects/*.wav assets/audio/music/highlands.ogg; do
    ffprobe -v error -show_entries format=duration -of csv=p=0 "$file" | awk 'BEGIN{d=0} {d=$1} END {exit !(d>0.01)}'
done
