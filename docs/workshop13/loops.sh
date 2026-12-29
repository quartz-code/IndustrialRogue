#!/usr/bin/env bash
# Usage: bash docs/workshop13/loops.sh master.wav empty-output-directory
set -euo pipefail
mkdir -p "$2"
master=$1
dest=$2
loop() {
    # Cut just ahead of the downbeat to keep the attack of the next phrase out.
    ffmpeg -n -v error -i "$master" -af "atrim=start=$2:duration=$3,asetpts=PTS-STARTPTS,afade=t=in:d=0.002,afade=t=out:st=$(awk -v d="$3" 'BEGIN {print d-0.007}'):d=0.007" \
        -ar 48000 -ac 2 -c:a libvorbis -q:a 6 "$dest/$1.ogg"
}
loop steps 0 30
loop rails 29.985 30
# Repeat the hunt without the final two-bar pickup into the last movement.
loop blackout 59.985 26.25
loop runaway 89.985 30
