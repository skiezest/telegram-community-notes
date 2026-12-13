import sys, subprocess, numpy as np
f = sys.argv[1]
raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', f, '-vf', 'scale=96:96,format=gray', '-f', 'rawvideo', '-'], capture_output=True, check=True).stdout
d = np.frombuffer(raw, np.uint8).reshape(-1, 96, 96).astype(float)
m = d.mean((1, 2)); print('frames', len(d), 'mean lum min/median', m.min().round(1), np.median(m).round(1))
bad = [i for i in range(1, len(d) - 1) if m[i] < 0.75 * min(m[i - 1], m[i + 1]) or m[i] < 40]
print('dark/dropped frames:', bad)
diff = np.abs(np.diff(d, axis=0)).mean((1, 2))
runs, start = [], None
for i, v in enumerate(diff):
    if v < 0.02:
        start = i if start is None else start
    elif start is not None:
        if i - start >= 20: runs.append((start, i))
        start = None
print('frozen runs >= 20 frames:', runs)
print('biggest jumps:', sorted(((round(v, 1), i + 1) for i, v in enumerate(diff)), reverse=True)[:8])
