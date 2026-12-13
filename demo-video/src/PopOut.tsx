import React from 'react';
import {Freeze, OffthreadVideo, Sequence, staticFile, useCurrentFrame} from 'remotion';
import {FPS, SPRING, clamp01, lerp, springBy} from './motion';
import {smoothRectPath} from './shape';

// When (seconds after the drop starts) the card is back at 1×, still: the drop spring has settled to within 1%.
export const POP_LANDED = 0.42;

// A burn baked by tools/burn.py: the card itself (its content, background and continuous corners) burning away, with
// its embers, at `scale` × the card's own px, with margins (baked px) around it for the embers.
export type PopBurn = {src: string; at: number; frames: number; scale: number; left: number; top: number; w: number; h: number};

const easeInOutSine = (p: number) => 0.5 - 0.5 * Math.cos(Math.PI * clamp01(p));

// The card's shadow: five soft layers, each about twice the last (a smooth falloff rather than one hard-edged blur), in
// the backdrop's violet.
const smoothShadow = (k: number) =>
  [
    [1, 2, 0.05],
    [3, 7, 0.06],
    [8, 18, 0.07],
    [18, 40, 0.09],
    [38, 84, 0.11],
  ]
    .map(([y, b, a]) => `0 ${y * k}px ${b * k}px rgba(46,22,104,${(a * k).toFixed(3)})`)
    .join(', ');

// "Jumping out of the screen": a copy of a UI element lifts off the phone on a spring that overshoots a touch, stays
// up long enough to read, then settles back on a critically damped one; or, with `burn`, burns away where it is.
//
// `children` renders the content as underneath, laid out so it lines up with `rect`; `overlay` draws on top of it in
// the card's own unscaled px (an animated icon); `shine` runs a glint across once the card is up.
export const PopOut: React.FC<{
  rect: {x: number; y: number; w: number; h: number}; // canvas px, before the lift
  radius: number;
  at: number; // frame the lift starts
  hold: number; // seconds from the lift's start to the drop's
  scale?: number;
  shine?: boolean;
  bounce?: boolean; // burst out on a bouncier spring
  burn?: PopBurn;
  overlay?: (tSec: number) => React.ReactNode;
  children: React.ReactNode;
}> = ({rect, radius, at, hold, scale = 1.4, shine, bounce, burn, overlay, children}) => {
  const frame = useCurrentFrame() - at;
  const t = frame / FPS;
  const end = burn ? burn.at + burn.frames / FPS : hold + 0.7;
  if (t < 0 || t > end) return null;

  const up = springBy(t, bounce ? SPRING.burst : SPRING.pop);
  const down = !burn && t > hold ? springBy(t - hold, SPRING.drop) : 0;
  const lift = up * (1 - down);
  const s = lerp(1, scale, lift);

  // Keep the lifted card inside the frame.
  const margin = 50;
  const cx = rect.x + rect.w / 2;
  const half = (rect.w * scale) / 2;
  const dx = Math.min(0, 1920 - margin - (cx + half)) + Math.max(0, margin - (cx - half));

  // A burn takes the shadow with it, as the card goes.
  const burnt = burn ? easeInOutSine((t - burn.at) / ((burn.frames / FPS) * 0.75)) : 0;
  const shadowK = lift * (1 - burnt);

  // The glint: once, left to right, eased in and out, a soft (blurred) band of light added to the card.
  const sweep = easeInOutSine((t - 0.2) / 1.05);
  const shape = smoothRectPath(0, 0, rect.w, rect.h, radius);

  const burnFrame = burn ? Math.max(0, frame - Math.round(burn.at * FPS)) : 0;
  return (
    <div
      style={{
        position: 'absolute',
        left: rect.x,
        top: rect.y,
        width: rect.w,
        height: rect.h,
        transform: `translateX(${dx * lift}px) scale(${s})`,
        transformOrigin: '50% 50%',
      }}
    >
      {shadowK > 0.001 && (
        <div style={{position: 'absolute', inset: 2, borderRadius: radius * 1.12, boxShadow: smoothShadow(shadowK)}} />
      )}
      {burn ? (
        <div
          style={{
            position: 'absolute',
            left: -burn.left / burn.scale,
            top: -burn.top / burn.scale,
            width: burn.w / burn.scale,
            height: burn.h / burn.scale,
          }}
        >
          <Sequence from={0} layout="none">
            <Freeze frame={burnFrame}>
              <OffthreadVideo transparent src={staticFile(burn.src)} muted style={{width: '100%', height: '100%'}} />
            </Freeze>
          </Sequence>
        </div>
      ) : (
        <div style={{position: 'absolute', inset: 0, clipPath: `path('${shape}')`, overflow: 'hidden'}}>
          {children}
          {overlay?.(t)}
          {shine && sweep > 0 && sweep < 1 && (
            <div
              style={{
                position: 'absolute',
                top: '-40%',
                height: '180%',
                width: rect.w * 0.5,
                left: lerp(-rect.w * 0.6, rect.w * 1.1, sweep),
                transform: 'skewX(-20deg)',
                filter: 'blur(14px)',
                mixBlendMode: 'plus-lighter',
                opacity: Math.sin(Math.PI * sweep),
                background:
                  'linear-gradient(90deg, rgba(255,255,255,0) 0%, rgba(205,185,255,0.18) 32%, rgba(255,255,255,0.34) 50%, rgba(205,185,255,0.18) 68%, rgba(255,255,255,0) 100%)',
              }}
            />
          )}
        </div>
      )}
    </div>
  );
};
