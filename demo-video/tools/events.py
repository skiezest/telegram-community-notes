#!/usr/bin/env python3
"""events.py <video.mp4> [threshold]: the times at which the screen starts changing after being still.

Every tap, long press or drag makes the UI react within a frame or two (a row highlight, a menu, a scroll), so the
onset of each burst of change marks an interaction. Prints onset, end, and the changed area's bounding box in phone
points (402 x 874), so each event can be matched to the action that caused it.
"""
import subprocess, sys
import numpy as np

path = sys.argv[1]
thr = float(sys.argv[2]) if len(sys.argv) > 2 else 2.0
W, H = 201, 437  # half the phone's points: enough to see what changed, fast to diff
raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-vf", f"scale={W}:{H}", "-f", "rawvideo", "-pix_fmt", "gray", "-"],
                     capture_output=True, check=True).stdout
frames = np.frombuffer(raw, np.uint8).reshape(-1, H, W).astype(np.int16)
diff = np.abs(frames[1:] - frames[:-1])
score = diff.mean(axis=(1, 2))
moving = score > thr / 10
i, n = 0, len(moving)
while i < n:
    if moving[i]:
        j = i
        while j < n and (moving[j] or (j + 6 < n and moving[j:j + 6].any())):
            j += 1
        box = (diff[i:min(i + 4, j)] > 25).any(axis=0)
        ys, xs = np.nonzero(box)
        bbox = f"x {xs.min()*2}-{xs.max()*2} y {ys.min()*2}-{ys.max()*2}" if len(xs) else ""
        print(f"{(i + 1) / 60:7.3f} - {(j + 1) / 60:7.3f}  {bbox}")
        i = j
    i += 1
