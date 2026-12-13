import React, {useLayoutEffect, useRef} from 'react';
import {AbsoluteFill, Img, staticFile, useCurrentFrame} from 'remotion';

// The backdrop: a moving mesh gradient in the sky blue theme's family (deep blue, sky, ice, periwinkle, cyan). Five colour pools, each weighted by inverse distance
// to a high power so each reads as its own blob (a mesh, not a linear blend), through a gentle swirl; each pool drifts
// on a closed Lissajous path whose frequencies are whole numbers of turns per film, so it loops with the film. It is
// computed at 1/12 size and scaled up soft, with a fixed grain over it so it does not band once encoded.
const POOLS: {c: [number, number, number]; x: number; y: number; ax: number; ay: number; kx: number; ky: number; ph: number}[] = [
  {c: [34, 112, 206], x: 0.12, y: 0.82, ax: 0.16, ay: 0.1, kx: 1, ky: 2, ph: 0.0}, // deep blue
  {c: [86, 166, 236], x: 0.5, y: 0.45, ax: 0.2, ay: 0.16, kx: 2, ky: 1, ph: 1.3}, // sky
  {c: [176, 222, 248], x: 0.88, y: 0.14, ax: 0.12, ay: 0.14, kx: 1, ky: 1, ph: 2.1}, // ice
  {c: [112, 140, 232], x: 0.86, y: 0.78, ax: 0.14, ay: 0.12, kx: 1, ky: 2, ph: 3.7}, // periwinkle
  {c: [64, 182, 222], x: 0.16, y: 0.16, ax: 0.12, ay: 0.16, kx: 2, ky: 1, ph: 5.0}, // cyan
];
const N = 160;

export const MeshBackground: React.FC<{offset: number; period: number}> = ({offset, period}) => {
  const frame = useCurrentFrame() + offset;
  const ref = useRef<HTMLCanvasElement>(null);
  useLayoutEffect(() => {
    const ctx = ref.current?.getContext('2d');
    if (!ctx) return;
    const th = (2 * Math.PI * frame) / period;
    const pts = POOLS.map((p) => ({
      c: p.c,
      x: p.x + p.ax * Math.sin(p.kx * th + p.ph),
      y: p.y + p.ay * Math.cos(p.ky * th + p.ph * 0.7),
    }));
    const swirl = 0.9 + 0.35 * Math.sin(th);
    const img = ctx.createImageData(N, N);
    for (let j = 0; j < N; j++) {
      for (let i = 0; i < N; i++) {
        let u = i / (N - 1) - 0.5;
        let v = j / (N - 1) - 0.5;
        const r = Math.sqrt(u * u + v * v);
        const a = swirl * (0.6 - r) * (r < 0.6 ? 1 : 0);
        const cu = Math.cos(a);
        const su = Math.sin(a);
        [u, v] = [u * cu - v * su + 0.5, u * su + v * cu + 0.5];
        let R = 0;
        let G = 0;
        let B = 0;
        let W = 0;
        for (const p of pts) {
          const d2 = (u - p.x) ** 2 + (v - p.y) ** 2;
          const w = 1 / Math.pow(d2 + 0.004, 1.8);
          R += w * p.c[0];
          G += w * p.c[1];
          B += w * p.c[2];
          W += w;
        }
        const k = (j * N + i) * 4;
        img.data[k] = R / W;
        img.data[k + 1] = G / W;
        img.data[k + 2] = B / W;
        img.data[k + 3] = 255;
      }
    }
    ctx.putImageData(img, 0, 0);
  }, [frame, period]);
  return (
    <AbsoluteFill style={{overflow: 'hidden'}}>
      <canvas
        ref={ref}
        width={N}
        height={N}
        style={{position: 'absolute', left: -80, top: -80, width: 2080, height: 2080, filter: 'blur(36px)'}}
      />
      <Img
        src={staticFile('noise.png')}
        style={{position: 'absolute', inset: 0, width: '100%', height: '100%', objectFit: 'cover', opacity: 0.045}}
      />
    </AbsoluteFill>
  );
};

export const Stage: React.FC<{children: React.ReactNode; offset?: number; period?: number}> = ({children, offset = 0, period = 1800}) => (
  <AbsoluteFill style={{overflow: 'hidden', background: '#5aa0e6'}}>
    <MeshBackground offset={offset} period={period} />
    {children}
  </AbsoluteFill>
);
