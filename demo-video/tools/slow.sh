#!/bin/bash
# slow.sh <take.mp4> <from s> <to s> <rate> <out.mp4>: a stretch of a take, slowed to <rate> (< 1) at 60 fps with
# blended in-between frames (no repeated frames, no motion-estimation warping). Its frame 0 is the take at <from>.
set -e
ffmpeg -v error -y -ss "$2" -t "$(python3 -c "print($3 - $2)")" -i "$1" \
  -vf "setpts=PTS/$4,framerate=fps=60:interp_start=0:interp_end=255" -c:v libx264 -crf 12 -preset slow -pix_fmt yuv420p "$5"
ffprobe -v error -show_entries format=duration -of csv=p=0 "$5"
