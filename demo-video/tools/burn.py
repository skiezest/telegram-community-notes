"""Bakes the hide effect as a burn: a ragged front sweeps across the element left to right, the paper chars ahead of
it, its edge glows (with bloom), and sparks and ash lift off it. Output: a transparent VP9 webm, 60 fps.

  card:   python burn.py card <frame.png> <y0> <y1> <radius px> <scale> <frames> <out.webm>
          The element is the full-width strip y0..y1 of the frame, cut to a continuous-cornered card, and burns away
          entirely (card and all) to transparency. Output size: the card at `scale`, plus margins for the embers.
  bubble: python burn.py bubble <frame.png> <plate.png> <y0> <y1> <frames> <out.webm>
          The strip y0..y1, 1:1, opaque: the bubble (what differs from `plate`) burns down to `plate`, a frame where
          it is gone. Embers rise into a transparent margin above.

Both print the margins (left, top) so the video can be placed.
Take the frames with `scripts/frame.sh` (BT.709, accurate rounding), so the plate and the card match the take exactly.
"""
import sys, math, subprocess
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

FPS = 60
rng_master = np.random.default_rng(11)


def smooth_rect_mask(w, h, R, smoothing=0.6, ss=4):
    """Alpha of a continuous-cornered rectangle (the figma-squircle construction), supersampled."""
    budget = min(w, h) / 2
    R = min(R, budget)
    s = smoothing
    p = (1 + s) * R
    if p > budget:
        s = max(0, min(s, budget / R - 1))
        p = budget
    rad = math.radians
    arc = 90 * (1 - s)
    L = math.sin(rad(arc / 2)) * R * math.sqrt(2)
    alpha = (90 - arc) / 2
    p34 = R * math.tan(rad(alpha / 2))
    beta = 45 * s
    c = p34 * math.cos(rad(beta))
    d = c * math.tan(rad(beta))
    b = (p - L - c - d) / 3
    a = 2 * b
    q3 = (-p + a + b + c, d)
    e = (q3[0] + L, q3[1] + L)
    cub_in = [(-p, 0), (-p + a, 0), (-p + a + b, 0), q3]
    cub_out = [e, (e[0] + d, e[1] + c), (e[0] + d, e[1] + b + c), (e[0] + d, e[1] + a + b + c)]

    def bez(P, n=24):
        return [tuple((1 - t) ** 3 * np.array(P[0]) + 3 * (1 - t) ** 2 * t * np.array(P[1]) + 3 * (1 - t) * t * t * np.array(P[2]) + t ** 3 * np.array(P[3])) for t in np.linspace(0, 1, n)]

    # the arc from q3 to e, centre (q3[0], q3[1] + R) rotated... found as the circle through both, radius R, bulging out
    mx, my = (q3[0] + e[0]) / 2, (q3[1] + e[1]) / 2
    dx, dy = e[0] - q3[0], e[1] - q3[1]
    half = math.hypot(dx, dy) / 2
    off = math.sqrt(max(R * R - half * half, 0))
    nx, ny = -dy / (2 * half), dx / (2 * half)
    cx, cy = mx + nx * off, my + ny * off  # centre on the inner side
    a0, a1 = math.atan2(q3[1] - cy, q3[0] - cx), math.atan2(e[1] - cy, e[0] - cx)
    if a1 < a0:
        a1 += 2 * math.pi
    arcpts = [(cx + R * math.cos(t), cy + R * math.sin(t)) for t in np.linspace(a0, a1, 16)]
    local = bez(cub_in) + arcpts + bez(cub_out)
    corners = [((w, 0), lambda u, v: (u, v)), ((w, h), lambda u, v: (-v, u)), ((0, h), lambda u, v: (-u, -v)), ((0, 0), lambda u, v: (v, -u))]
    poly = []
    for (ox, oy), rot in corners:
        for (u, v) in local:
            ru, rv = rot(u, v)
            poly.append(((ox + ru) * ss, (oy + rv) * ss))
    im = Image.new('L', (w * ss, h * ss), 0)
    ImageDraw.Draw(im).polygon(poly, fill=255)
    return np.asarray(im.resize((w, h), Image.LANCZOS)).astype(float) / 255


def value_noise(h, w, cell, rng):
    gh, gw = h // cell + 3, w // cell + 3
    g = rng.random((gh, gw))
    z = ndimage.zoom(g, cell, order=3)
    return z[:h, :w]


def fbm(h, w, rng):
    n = 0.11 * value_noise(h, w, 110, rng) + 0.05 * value_noise(h, w, 45, rng) + 0.022 * value_noise(h, w, 16, rng) + 0.01 * value_noise(h, w, 6, rng)
    return n - n.mean()


def ease(p):
    return 0.5 - 0.5 * math.cos(math.pi * min(max(p, 0), 1))


def splat(buf, x, y, r, col, k):
    """Adds a soft round spot (gaussian, radius r) of colour col*k into buf (H, W, 3)."""
    H, W, _ = buf.shape
    R = int(math.ceil(r * 2.5))
    x0, x1, y0, y1 = int(x) - R, int(x) + R + 1, int(y) - R, int(y) + R + 1
    if x1 <= 0 or y1 <= 0 or x0 >= W or y0 >= H:
        return
    yy, xx = np.mgrid[max(y0, 0):min(y1, H), max(x0, 0):min(x1, W)]
    g = np.exp(-((xx - x) ** 2 + (yy - y) ** 2) / (2 * r * r)) * k
    buf[max(y0, 0):min(y1, H), max(x0, 0):min(x1, W)] += g[..., None] * np.array(col)[None, None, :]


def bake(content, shape, plate, margin_top, margin_side, frames, out, burn_frac=0.75, band_px=24):
    """content: RGB (h, w) of the element; shape: its alpha; plate: RGB to reveal (None: transparency)."""
    h, w = shape.shape
    H, W = h + margin_top + margin_side, w + 2 * margin_side
    oy, ox = margin_top, margin_side
    rng = np.random.default_rng(5)
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    D = (xx / w) * 0.92 + (1 - yy / h) * 0.08 + fbm(h, w, rng)  # where the front reaches first: low D
    band = band_px / w
    spots = value_noise(h, w, 9, rng)
    char_col = np.array([34, 17, 8], float)
    scorch = np.array([0.86, 0.68, 0.46])
    sparks, ash = [], []
    prng = np.random.default_rng(23)
    proc = subprocess.Popen(['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', f'{W}x{H}', '-r', str(FPS), '-i', '-',
                             # BT.709 and accurate rounding, matching how the takes are read (extract frames with
                             # scale=in_color_matrix=bt709:in_range=tv:flags=accurate_rnd+full_chroma_int): a plate then
                             # meets the take without a seam.
                             '-vf', 'format=rgba,scale=out_color_matrix=bt709:out_range=tv:flags=accurate_rnd+full_chroma_int,format=yuva420p',
                             '-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'bt709',
                             '-c:v', 'libvpx-vp9', '-pix_fmt', 'yuva420p', '-b:v', '0', '-crf', '18', '-row-mt', '1', '-auto-alt-ref', '0', out],
                            stdin=subprocess.PIPE)
    lo, hi = D.min() - 2 * band, D.max() + 3 * band
    for n in range(frames):
        p = n / (frames * burn_frac)
        f = lo + (hi - lo) * ease(p)
        s = (D - f) / band  # < 0 burnt, the front at 0
        keep = np.clip((s + 0.3) / 0.6, 0, 1)
        keep = keep * keep * (3 - 2 * keep)
        a_c = shape * keep
        lit = min(max(p / 0.08, 0), 1)  # nothing scorched before it catches
        dark = np.exp(-np.clip(s, 0, None) / 1.3) * (s > -0.5) * lit
        tint = np.exp(-np.clip(s, 0, None) / 5.5) * 0.28 * lit
        col = content * (1 - tint[..., None] * (1 - scorch)[None, None, :])
        col = col * (1 - 0.94 * dark[..., None]) + char_col * 0.94 * dark[..., None]
        # The glowing edge, a hot core along the front and embers dying behind it.
        line = np.exp(-((s - 0.05) / 0.55) ** 2) * shape
        behind = np.clip(1 + s / 3.5, 0, 1) * (s < 0) * shape
        embers = behind * np.clip((spots - 0.62) / 0.2, 0, 1) * (0.6 + 0.4 * math.sin(n * 0.7))
        heat = line + 0.55 * embers
        E = np.zeros((H, W, 3))
        core = np.clip(heat - 0.55, 0, 1) / 0.45
        Ein = heat[..., None] * np.array([255, 120, 28])[None, None, :] * 1.25 + (core ** 2)[..., None] * np.array([255, 235, 170])[None, None, :]
        E[oy:oy + h, ox:ox + w] += Ein
        bloom_src = np.zeros((H, W))
        bloom_src[oy:oy + h, ox:ox + w] = line
        E += (ndimage.gaussian_filter(bloom_src, 9) * 1.0 + ndimage.gaussian_filter(bloom_src, 26) * 1.4)[..., None] * np.array([255, 110, 30])[None, None, :]
        # Sparks and ash: born on the front, lifted by the heat.
        fy, fx = np.where((np.abs(s) < 0.6) & (shape > 0.5))
        if len(fx) and p < 1.02:
            for k in prng.choice(len(fx), size=min(len(fx), 14), replace=False):
                sparks.append([fx[k] + ox, fy[k] + oy, prng.normal(10, 50), -prng.uniform(90, 330), 0.0, prng.uniform(0.3, 0.8), prng.uniform(1.0, 2.2)])
            for k in prng.choice(len(fx), size=min(len(fx), 3), replace=False):
                ash.append([fx[k] + ox, fy[k] + oy, prng.normal(0, 30), -prng.uniform(40, 140), 0.0, prng.uniform(0.6, 1.3), prng.uniform(2.2, 4.5)])
        dt = 1 / FPS
        A = np.zeros((H, W, 3))  # ash: dark, drawn over
        live = []
        for q in sparks:
            q[4] += dt
            if q[4] >= q[5]:
                continue
            q[3] -= 140 * dt  # heat lifts them faster
            q[2] += prng.normal(0, 90) * dt
            q[0] += q[2] * dt
            q[1] += q[3] * dt
            life = q[4] / q[5]
            hot = np.array([255, 185 - 125 * life, 70 - 60 * life])  # yellow-orange cooling to red
            splat(E, q[0], q[1], q[6], hot, 0.95 * (1 - life) ** 1.4)
            live.append(q)
        sparks = live
        live = []
        for q in ash:
            q[4] += dt
            if q[4] >= q[5]:
                continue
            q[3] -= 30 * dt
            q[2] += prng.normal(0, 60) * dt
            q[0] += q[2] * dt
            q[1] += q[3] * dt
            life = q[4] / q[5]
            splat(A, q[0], q[1], q[6], [1, 1, 1], 0.55 * (1 - life))
            live.append(q)
        ash = live
        ash_a = np.clip(A[..., 0], 0, 0.8)
        # Composite (premultiplied), the glow added as light.
        base = np.zeros((H, W, 3))
        alpha = np.zeros((H, W))
        if plate is not None:
            base[oy:oy + h, ox:ox + w] = plate * (1 - a_c[..., None]) + col * a_c[..., None]
            alpha[oy:oy + h, ox:ox + w] = 1
        else:
            base[oy:oy + h, ox:ox + w] = col * a_c[..., None]
            alpha[oy:oy + h, ox:ox + w] = a_c
        rgbp = base + E
        glow_a = np.clip(E.max(2) / 255, 0, 1)
        alpha = np.clip(alpha + glow_a * (1 - alpha), 0, 1)
        ash_col = np.array([46, 38, 34])
        rgbp = rgbp * (1 - ash_a[..., None]) + ash_col * ash_a[..., None]
        alpha = alpha + ash_a * (1 - alpha)
        rgbp = np.minimum(rgbp, 255 * alpha[..., None])
        rgb = np.where(alpha[..., None] > 1e-4, rgbp / np.maximum(alpha[..., None], 1e-4), 0)
        frame = np.dstack([np.clip(rgb, 0, 255), np.clip(alpha * 255, 0, 255)]).round().astype(np.uint8)
        proc.stdin.write(frame.tobytes())
        if n in (0, frames // 4, frames // 2, 3 * frames // 4):
            Image.fromarray(frame).save(out.replace('.webm', f'_{n:03d}.png'))
    proc.stdin.close()
    proc.wait()
    print('size', W, H, 'margins left', margin_side, 'top', margin_top)


mode = sys.argv[1]
if mode == 'card':
    src, y0, y1, R, scale, frames, out = sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), float(sys.argv[5]), float(sys.argv[6]), int(sys.argv[7]), sys.argv[8]
    im = Image.open(src).convert('RGB')
    strip = im.crop((0, y0, im.width, y1))
    w, h = round(strip.width * scale), round(strip.height * scale)
    content = np.asarray(strip.resize((w, h), Image.LANCZOS)).astype(float)
    shape = smooth_rect_mask(w, h, R * scale)
    bake(content, shape, None, margin_top=round(260 * scale), margin_side=round(60 * scale), frames=frames, out=out, band_px=26 * scale)
else:
    src, plate_p, y0, y1, frames, out = sys.argv[2], sys.argv[3], int(sys.argv[4]), int(sys.argv[5]), int(sys.argv[6]), sys.argv[7]
    a = np.asarray(Image.open(src).convert('RGB')).astype(float)[y0:y1]
    b = np.asarray(Image.open(plate_p).convert('RGB')).astype(float)[y0:y1]
    m = np.abs(a - b).mean(2) > 14
    m = ndimage.binary_closing(m, iterations=6)
    m = ndimage.binary_fill_holes(m)
    m = ndimage.binary_opening(m, iterations=2)
    shape = ndimage.gaussian_filter(ndimage.binary_dilation(m, iterations=2).astype(float), 1.0)
    bake(a, shape, b, margin_top=300, margin_side=0, frames=frames, out=out)
