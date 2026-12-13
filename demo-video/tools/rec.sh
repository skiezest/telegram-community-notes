#!/bin/bash
# rec.sh start <name> | stop <name>
# Records the simulator, then writes takes/<name>.mp4 at a constant 60 fps (frames snapped to the 1/60 s grid, CRF 14).
#   SIM   simulator UDID or name (default: the booted one)
#   TAKES where the takes go (default: ./takes)
set -u
SIM="${SIM:-booted}"
TAKES="${TAKES:-$PWD/takes}"; RAW="${TMPDIR:-/tmp}/feature-film-rec"
mkdir -p "$TAKES" "$RAW"
case "${1:-}" in
  start)
    xcrun simctl io "$SIM" recordVideo --codec=h264 --force "$RAW/$2.mov" > "$RAW/$2.log" 2>&1 &
    sleep 1; echo "recording $2" ;;
  stop)
    pkill -INT -f "simctl io $SIM recordVideo"; sleep 2
    ffmpeg -v error -y -i "$RAW/$2.mov" -vf "fps=60:round=near" -c:v libx264 -preset slow -crf 14 -pix_fmt yuv420p \
      -r 60 -movflags +faststart "$TAKES/$2.mp4"
    ffprobe -v error -select_streams v -show_entries stream=width,height,r_frame_rate,nb_frames,duration -of csv=p=0 "$TAKES/$2.mp4"
    mv "$RAW/$2.mov" "$RAW/$2.log" ~/.Trash/ 2>/dev/null ;;
  *) echo "usage: rec.sh start|stop <name>"; exit 1 ;;
esac
