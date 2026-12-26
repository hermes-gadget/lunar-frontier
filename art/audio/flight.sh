#!/usr/bin/env bash
# Flight has its own players so every channel can pause with the cinematic.
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p assets/audio/{music,flight}
encode_flight_audio() {
    local src="$1" key="$2" process="$3" title="$4"
    ffmpeg -v error -y -i "art/audio/${src}.flac" -map_metadata -1 \
        -af "$process" -fflags +bitexact -flags:a +bitexact -c:a libvorbis -q:a 7 \
        -metadata title="$title" -metadata album="Lunar Frontier" "assets/audio/${key}.ogg"
}
encode_flight_audio crossing music/crossing \
    'volume=8dB,afade=t=in:d=0.18,afade=t=out:st=103:d=3' 'One More Crossing'
# The raw transducer is quiet. Filter before adding gain to preserve the
# bottom octave without amplifying its high-frequency noise floor.
encode_flight_audio engines flight/engine \
    'atrim=start=0.56:end=11.92,asetpts=PTS-STARTPTS,highpass=f=33,lowpass=f=900,volume=67dB,afade=t=in:d=0.285,afade=t=out:st=6.35:d=4.96' 'Thrust frame'
encode_flight_audio feedline flight/hoist \
    'atrim=1.08:5.98,asetpts=PTS-STARTPTS,volume=6dB,afade=t=in:d=0.09,afade=t=out:st=4.56:d=0.34' 'Cargo lift'
encode_flight_audio feedline flight/clamp \
    'atrim=7.84:8.77,asetpts=PTS-STARTPTS,volume=-1dB,afade=t=in:d=0.04,afade=t=out:st=0.69:d=0.23' 'Clamp'
encode_flight_audio feedline flight/dog \
    'atrim=10.3:11.15,asetpts=PTS-STARTPTS,volume=-2dB,afade=t=in:d=0.025,afade=t=out:st=0.66:d=0.18' 'Capture ring'
encode_flight_audio feedline flight/valve \
    'atrim=13.02:13.9,asetpts=PTS-STARTPTS,volume=2dB,afade=t=in:d=0.035,afade=t=out:st=0.6:d=0.27' 'Inlet valve'
encode_flight_audio feedline flight/collar \
    'atrim=16.19:17.35,asetpts=PTS-STARTPTS,volume=1dB,afade=t=in:d=0.075,afade=t=out:st=0.9:d=0.25' 'Feed collar'
