import React from 'react';
import {useCurrentFrame} from 'remotion';
import {FPS, SPRING, clamp01, easeInCubic, easeInOutCubic, easeOutCubic, lerp, springBy} from './motion';

// Telegram's touch indicator (research/telegram-choreography.md): a soft translucent ring.
// - Tap: arrives at about 2x size, contracts onto the target (0.28 s, ease-out), is pressed briefly, then expands slightly
//   and fades (0.16 s). The UI reacts about 0.40 s after the ring first appears.
// - Long-press: the same arrival flares, then settles a little smaller and holds steady until the UI reacts.
// - Drag: the held ring follows the finger, with no trail and no blur, and vanishes at release.
export type RingPath = {t: number; x: number; y: number}[]; // seconds after `at`, canvas px

export const TapRing: React.FC<{
  x: number; // canvas px
  y: number;
  at: number; // frame the finger lands
  hold?: number; // seconds pressed: about 0.1 for a tap, longer for a long-press or a drag
  path?: RingPath; // a drag: where the finger is at each moment while pressed
  kind?: 'tap' | 'long' | 'drag';
}> = ({x, y, at, hold = 0.1, path, kind = 'tap'}) => {
  const frame = useCurrentFrame();
  const t = (frame - at) / FPS; // seconds since touch-down
  const approach = 0.28;
  const release = kind === 'drag' ? 0.0 : 0.16;
  if (t < -approach || t > hold + release) return null;

  // Measured: about 330 px outer diameter on the 1920 canvas (about 108 pt on the phone).
  const base = 330;
  const pressed = kind === 'tap' ? 0.92 : 0.84;

  let scale: number;
  let opacity: number;
  if (t < 0) {
    const p = springBy(t + approach, SPRING.ring);
    scale = lerp(2.0, 1.0, p);
    opacity = clamp01(lerp(0, 1, p * 1.4));
  } else if (t < hold) {
    scale = lerp(1.0, pressed, springBy(t, SPRING.ring));
    opacity = 1;
  } else {
    const p = clamp01((t - hold) / Math.max(release, 0.001));
    scale = lerp(pressed, 1.25, easeOutCubic(p));
    opacity = 1 - easeInCubic(p);
  }

  let cx = x;
  let cy = y;
  if (path && path.length > 0 && t >= path[0].t) {
    let i = 0;
    while (i + 1 < path.length && path[i + 1].t <= t) i++;
    const a = path[i];
    const b = path[Math.min(i + 1, path.length - 1)];
    const p = b.t > a.t ? easeInOutCubic(clamp01((t - a.t) / (b.t - a.t))) : 1;
    cx = lerp(a.x, b.x, p);
    cy = lerp(a.y, b.y, p);
  }

  const size = base * scale;
  const ring = size * 0.24;
  return (
    <div
      style={{
        position: 'absolute',
        left: cx - size / 2,
        top: cy - size / 2,
        width: size,
        height: size,
        borderRadius: '50%',
        opacity: opacity * 0.9,
        boxSizing: 'border-box',
        border: `${ring}px solid rgba(255,255,255,0.55)`,
        background: 'rgba(255,255,255,0.10)',
        boxShadow: '0 0 0 1.5px rgba(40,60,110,0.10), 0 6px 24px rgba(30,40,80,0.18), inset 0 0 0 1.5px rgba(40,60,110,0.08)',
        backdropFilter: 'blur(2px)',
        pointerEvents: 'none',
      }}
    />
  );
};
