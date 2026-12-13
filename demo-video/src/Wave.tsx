import React from 'react';
import {Img, staticFile} from 'remotion';
import {FPS, SCREEN_H, SCREEN_W, clamp01} from './motion';

// The island's pulse wave between clips (and at the loop): the Dynamic Island swells on a spring and sends a wave out
// across the screen. The wave is a real displacement of the screen's content, a ring-shaped lens travelling out from the
// island (public/wave/w_*.png, made by tools/wave_maps.py, whose constants these mirror), and the next clip comes in
// behind its front, through a soft edge the lens hides. `T`: seconds since the transition began.
export const WAVE = {
  pulseAt: 0.04, // the island starts to swell
  waveAt: 0.16, // the wave leaves it
  frames: 66, // 1.1 s
  reach: 2950,
  scale: 160,
  down: 4,
};
export const ISLAND = {x: SCREEN_W / 2, y: 97};

const waveP = (T: number) => clamp01((T - WAVE.waveAt) / ((WAVE.frames - 1) / FPS));
export const waveFront = (T: number) => {
  const p = waveP(T);
  return {p, r: WAVE.reach * (1 - Math.pow(1 - p, 2.2)), w: 60 + 150 * p, on: T >= WAVE.waveAt && p < 1};
};

const mapFile = (T: number) => `wave/w_${String(Math.round(waveP(T) * (WAVE.frames - 1))).padStart(3, '0')}.png`;

// The filter the screen uses while the wave runs; the hidden <Img> holds the render until the map has loaded.
export const WaveFilter: React.FC<{T: number}> = ({T}) => {
  if (!waveFront(T).on) return null;
  const href = staticFile(mapFile(T));
  const mapW = (Math.floor(SCREEN_W / WAVE.down) + 1) * WAVE.down;
  const mapH = (Math.floor(SCREEN_H / WAVE.down) + 1) * WAVE.down;
  return (
    <>
      <Img src={href} style={{position: 'absolute', width: 1, height: 1, opacity: 0}} />
      <svg width={0} height={0} style={{position: 'absolute'}}>
        <filter id="pulseWave" filterUnits="userSpaceOnUse" x={0} y={0} width={SCREEN_W} height={SCREEN_H} colorInterpolationFilters="sRGB">
          <feImage href={href} x={0} y={0} width={mapW} height={mapH} preserveAspectRatio="none" result="map" />
          <feDisplacementMap in="SourceGraphic" in2="map" scale={WAVE.scale} xChannelSelector="R" yChannelSelector="G" />
        </filter>
      </svg>
    </>
  );
};

// The next clip's side of the wave: everything inside the front, with a soft edge.
export const waveMask = (T: number, ox = 0, oy = 0) => {
  const {r, w} = waveFront(T);
  const inner = Math.max(0, r - 1.2 * w);
  return `radial-gradient(circle at ${ISLAND.x + ox}px ${ISLAND.y + oy}px, #000 ${inner}px, transparent ${r + 0.4 * w}px)`;
};

// Over the screen, under the bezel: the island's swell, and a faint sheen riding the front.
export const IslandPulse: React.FC<{T: number}> = ({T}) => {
  const k = T - WAVE.pulseAt;
  if (k < 0 || k > 1.6) return null;
  // Up and back on a spring: a fast swell that overshoots back a touch.
  const swell = Math.sin(Math.min(Math.PI * 1.5, k * 11)) * Math.exp(-k * 4.5);
  const w = 284 * (1 + 0.16 * swell);
  const h = 110 * (1 + 0.2 * swell);
  const {r, w: bw, p, on} = waveFront(T);
  const sheen = on ? 0.32 * (1 - p) * clamp01(p * 12) : 0;
  return (
    <>
      {sheen > 0.005 && (
        <div
          style={{
            position: 'absolute',
            inset: 0,
            mixBlendMode: 'soft-light',
            background: `radial-gradient(circle at ${ISLAND.x}px ${ISLAND.y}px, transparent ${Math.max(0, r - 1.6 * bw)}px, rgba(255,255,255,${sheen}) ${r}px, transparent ${r + 1.6 * bw}px)`,
          }}
        />
      )}
      {Math.abs(swell) > 0.002 && (
        <div
          style={{
            position: 'absolute',
            left: ISLAND.x - w / 2,
            top: ISLAND.y - h / 2,
            width: w,
            height: h,
            borderRadius: h / 2,
            background: '#000',
          }}
        />
      )}
    </>
  );
};
