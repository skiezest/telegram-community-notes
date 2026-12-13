"""The status bar making way for the Face ID pill, as iOS does it (measured from an iPhone 17 Pro recording, 60 fps):
as the island starts to open, every status item blurs out; they come back in the expanded layout (the leading group
37 px further out at 0.94×, anything the pill would cover left hidden: the cellular bars), the
battery first, then wifi and the time, each blurring in while it slides the last few px out. When the pill folds back
the leading group slides back, and the hidden items blur back in once it has.

The simulator's status bar never does this, so it is rebuilt over the take, frame by frame (the page under it may
change meanwhile: a push): each item's glyph is lifted off the frame as its difference from the background (the rows
just above and below, interpolated), the glyph's place is filled with that background, and the glyph is drawn back
moved, scaled, blurred and faded. Output: a transparent VP9 strip of the screen's status band, n = 0 at the pill's
first frame (FaceIdIsland's `at`).

usage: python status_bake.py <take.mp4> <pill start, take seconds> <out.webm> [still, take seconds]
(with `still`, every frame is that one frame of the take: for a take held still under the whole unlock)
"""
import sys, math, subprocess
import numpy as np
from PIL import Image
from scipy import ndimage

take, at, out = sys.argv[1], float(sys.argv[2]), sys.argv[3]
still = float(sys.argv[4]) if len(sys.argv) > 4 else None
W, Y0, Y1 = 1206, 62, 132  # the strip (screen px)
G0, G1 = 72, 123  # glyph rows; the background is read just outside them
FRAMES = 108
# Our status items (x ranges, screen px), what each does, and its anchor for scaling.
ITEMS = [
    {'x': (184, 296), 'dx': -37, 's': 0.94, 'back': (21, 29), 'anchor': 'left'},  # the time
    {'x': (826, 897), 'hide': True, 'back': (96, 103)},  # cellular: under the pill
    {'x': (912, 979), 'dx': 0, 's': 1, 'back': (21, 29)},  # wifi
    {'x': (994, 1090), 'dx': 0, 's': 1, 'back': (11, 21)},  # battery
]
OUT_END = 7  # all blurred out by n = 7 (the island starts to open at n = 1)
SLIDE = (7, 29)  # the move to the expanded layout, mostly unseen
FOLD = (76, 93)  # the pill folds back: the layout slides back


def ease(p):
    p = min(max(p, 0), 1)
    return p * p * (3 - 2 * p)


def ramp(n, a, b):
    return ease((n - a) / (b - a))


# The takes are BT.709, limited range. Convert both ways with that matrix and accurate rounding, so an untouched pixel
# comes back bit for bit: ffmpeg's defaults turned the take's white (Y 235) into Y 233, a visible grey box.
FROM_TAKE = 'scale=in_color_matrix=bt709:in_range=tv:flags=accurate_rnd+full_chroma_int,format=rgb24'
TO_STRIP = 'format=rgba,scale=out_color_matrix=bt709:out_range=tv:flags=accurate_rnd+full_chroma_int,format=yuva420p'
frames = subprocess.run(['ffmpeg', '-v', 'error', '-ss', f'{(still if still is not None else at):.4f}', '-i', take, '-frames:v', str(1 if still is not None else FRAMES), '-vf', f'crop={W}:{Y1 - Y0}:0:{Y0},' + FROM_TAKE,
                         '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'], capture_output=True, check=True).stdout
H = Y1 - Y0
frames = np.frombuffer(frames, np.uint8).reshape(-1, H, W, 3).astype(float)
g0, g1 = G0 - Y0, G1 - Y0
proc = subprocess.Popen(['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', f'{W}x{H}', '-r', '60', '-i', '-',
                         '-vf', TO_STRIP, '-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'bt709',
                         '-c:v', 'libvpx-vp9', '-pix_fmt', 'yuva420p', '-b:v', '0', '-crf', '14', '-auto-alt-ref', '0', out], stdin=subprocess.PIPE)
for n in range(FRAMES):
    I = frames[min(n, len(frames) - 1)]
    top = I[g0 - 4:g0].mean(0)
    bot = I[g1:g1 + 4].mean(0)
    far = np.abs(bot - top).max(1) > 30  # something else below (the photo): hold the colour above
    w = ((np.arange(H) - (g0 - 2)) / ((g1 + 2) - (g0 - 2))).clip(0, 1)[:, None, None]
    plate_rows = top[None] + (np.where(far[:, None], 0, bot - top))[None] * w
    plate = I.copy()
    alpha = np.zeros((H, W))
    acc = np.zeros((H, W, 3))
    for it in ITEMS:
        x0, x1 = it['x']
        plate[g0:g1, x0:x1] = plate_rows[g0:g1, x0:x1]
    for it in ITEMS:
        x0, x1 = it['x']
        diff = np.zeros((H, x1 - x0, 3))
        diff[g0:g1] = I[g0:g1, x0:x1] - plate[g0:g1, x0:x1]
        b0, b1 = it['back']
        if it.get('hide'):
            vis = 1 - ramp(n, 1, OUT_END) if n < b0 else ramp(n, b0, b1)
            dx, s = 0.0, 1.0
        else:
            vis = 1 - ramp(n, 1, OUT_END) if n < b0 else ramp(n, b0, b1)
            k = ramp(n, *SLIDE) * (1 - ramp(n, *FOLD))
            dx, s = it['dx'] * k, 1 + (it['s'] - 1) * k
        blur = 9 * (1 - vis)
        img = diff
        if s != 1:
            zw = max(1, round((x1 - x0) * s))
            zh = max(1, round(H * s))
            z = np.stack([np.asarray(Image.fromarray(img[..., c].astype(np.float32), 'F').resize((zw, zh), Image.BICUBIC)) for c in range(3)], 2)
            img = np.zeros_like(diff)
            oy = (H - zh) // 2
            img[oy:oy + zh, :zw] = z if it.get('anchor') == 'left' else z
        if blur > 0.05:
            img = np.stack([ndimage.gaussian_filter(img[..., c], blur) for c in range(3)], 2)
        ix = int(math.floor(dx))
        fx = dx - ix
        shifted = np.zeros((H, W, 3))
        for off, wt in ((ix, 1 - fx), (ix + 1, fx)):
            a, b = x0 + off, x1 + off
            ca, cb = max(a, 0), min(b, W)
            shifted[:, ca:cb] += wt * img[:, ca - a:cb - a]
        acc += shifted * vis
        lo, hi = min(x0, x0 + it.get('dx', 0)) - 12, max(x1, x1 + it.get('dx', 0)) + 12
        # Feathered at the sides too: any colour drift through the codec then fades out instead of drawing a box.
        xs = np.arange(W)
        alpha = np.maximum(alpha, np.clip(np.minimum(xs - lo, hi - xs) / 12, 0, 1)[None, :])
    rgb = np.clip(plate + acc, 0, 255)
    if n >= FRAMES - 2:
        alpha[:] = 0  # back to the take itself (identical by now)
    # Soft vertical edges so the strip melts into the frame.
    edge = np.clip(np.minimum(np.arange(H), H - 1 - np.arange(H)) / 6, 0, 1)[:, None]
    a8 = (alpha * edge * 255).round().astype(np.uint8)
    proc.stdin.write(np.dstack([rgb.round().astype(np.uint8), a8]).tobytes())
proc.stdin.close()
proc.wait()
print('strip y', Y0, 'h', H, 'frames', FRAMES)
