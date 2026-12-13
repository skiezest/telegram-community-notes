"""Displacement maps for the island's pulse wave: one per 60 fps frame of the wave, for an SVG feDisplacementMap over
the screen (1206 x 2622 px, drawn here at 1/4 and scaled up; the field is smooth). A ring travels out from the island,
fast then easing; across it the content is pushed along the radius by a derivative-of-gaussian profile, a lens that
reads as a wave, strong near the island and fading as it spreads. R and G hold x and y displacement: 0.5 + d / SCALE.
usage: python wave_maps.py <out_dir>    (constants mirrored in src/wave.ts)
"""
import sys, numpy as np
from PIL import Image
W, H, DOWN = 1206, 2622, 4
CX, CY = 603, 97
FRAMES = 66           # the wave's frames (1.1 s)
REACH = 2950          # px: past the far corner
SCALE = 160           # feDisplacementMap scale: ±80 px of displacement at most
out = sys.argv[1]
ys, xs = np.mgrid[0:H // DOWN + 1, 0:W // DOWN + 1].astype(np.float32) * DOWN
dx, dy = xs - CX, ys - CY
rho = np.hypot(dx, dy) + 1e-3
ux, uy = dx / rho, dy / rho
for k in range(FRAMES):
    p = k / (FRAMES - 1)
    r = REACH * (1 - (1 - p) ** 2.2)
    w = 60 + 150 * p
    amp = 52 * (1 - p) ** 1.3 * min(1.0, p * 10)
    u = (rho - r) / w
    d = amp * u * np.exp(0.5 - u * u / 2)     # peaks at ±amp a band's width either side of the front
    R = np.clip(0.5 + d * ux / SCALE, 0, 1)
    G = np.clip(0.5 + d * uy / SCALE, 0, 1)
    img = np.stack([R, G, np.full_like(R, 0.5)], -1)
    Image.fromarray((img * 255 + 0.5).astype(np.uint8)).save(f'{out}/w_{k:03d}.png')
print('wrote', FRAMES)
