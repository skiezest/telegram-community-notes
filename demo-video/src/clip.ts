// A clip: stretches of one simulator recording played back to back, with overlays keyed to the recording's own clock.
//
// The recording is made loosely by hand; the clip retimes it. Stills between interactions are cut, which is invisible
// because the frames on both sides are the same. That way the pacing follows research/telegram-choreography.md
// exactly, whatever the pace of the recording. All times below are seconds of the RECORDING; all positions are the
// phone's points (402 × 874).
import {FPS, PHONE_BOTTOM, PHONE_TOP, PX_PER_PT, SCREEN_LEFT, SCREEN_TOP} from './motion';

// A stretch of the recording; with `freeze`, its `from` frame held still for that many seconds (so a pop-out can lift
// before what it shows starts to move).
// A stretch of a take. `src`: another take than the clip's. `rate`: played faster (> 1: plain navigation) or slower
// (< 1: a feature, to grasp it); slower ones play `slowSrc`, the stretch pre-slowed with blended frames (tools/slow.sh),
// so they do not judder on repeated frames.
// `overlay`: drawn over the screen while the segment plays, a full-width strip from screen px `y`, `h` tall: a still (a
// clean plate hiding what the app does there) or a transparent video started with the segment (a baked effect).
export type Segment = {
  from: number;
  to: number;
  freeze?: number;
  src?: string;
  rate?: number;
  slowSrc?: string;
  overlay?: {src: string; y: number; h: number; video?: boolean};
};
export const segDur = (s: Segment) => s.freeze ?? (s.to - s.from) / (s.rate ?? 1);
export type Ring = {
  kind: 'tap' | 'long' | 'drag';
  at: number; // touch-down
  x: number;
  y: number;
  hold?: number; // seconds pressed
  path?: {t: number; x: number; y: number}[]; // drag: seconds after touch-down, points
};
export type Pop = {
  at: number;
  hold: number; // seconds of output from the lift to the drop
  rect: [number, number, number, number];
  radius?: number;
  scale?: number;
  shine?: boolean;
  bounce?: boolean; // a bouncier spring: the pop bursts out rather than lifts
  // An animated eye-slash over the row's own icon: its centre (points) and the menu colour behind it.
  hideIcon?: {x: number; y: number; bg: string};
  // The card burns away instead of dropping back (tools/burn.py bakes it): `at` seconds after the lift.
  burn?: import('./PopOut').PopBurn;
};
export type Framing = 'top' | 'mid' | 'bottom' | 'full' | 'hidden' | 'header' | 'sheet';
export type CameraMove = {at: number; to: Framing; dur?: number};

export type Clip = {
  id: string;
  src: string; // in public/
  segments: Segment[];
  rings: Ring[];
  pops: Pop[];
  faceId: number[]; // when the unlock starts (the tap's reaction)
  faceIdStatus?: string[]; // per Face ID: its status bar strip (tools/status_bake.py)
  framing: Framing; // at frame 0
  camera: CameraMove[];
  hold: number; // frozen on the last frame before the crossfade
  transition: number; // the island's pulse wave into the next clip's frame 0 (or this clip's own, to loop)
};

// Camera framings. 'top': the phone's top in view, the bottom bleeding off (Telegram's usual).
// 'bottom': scaled to 0.90 with the bottom bezel just above the canvas edge, for UI low on the screen (Telegram's
// Log in clip moves to exactly this inside an app transition).
export const framingTransform = (f: Framing) => {
  if (f === 'top') return {s: 1, dy: 0};
  // 'header': close on the navigation bar (its centre at y 80 pt), the island and the phone's top edge above it: a
  // chat's name, badge and picture, big.
  if (f === 'header') {
    const s = 1.7;
    return {s, dy: 900 - s * (SCREEN_TOP + 80 * PX_PER_PT)};
  }
  // 'hidden': close on the bottom of the screen, where the Hidden Messages screen lists them (y 645-832 pt).
  if (f === 'hidden') {
    const s = 1.35;
    return {s, dy: 960 - s * (SCREEN_TOP + 745 * PX_PER_PT)};
  }
  // 'full': the whole phone, centred.
  if (f === 'full') {
    const s = 1800 / (PHONE_BOTTOM - PHONE_TOP);
    return {s, dy: 60 - s * PHONE_TOP};
  }
  // 'sheet': 'bottom' zoomed out to 0.82, the bottom bezel where it was: a sheet from y 196 pt up shows whole, with
  // room above it.
  if (f === 'sheet') {
    const s = 0.82;
    return {s, dy: 1858 - s * PHONE_BOTTOM};
  }
  // 'mid': scaled to 0.80 with the island still in view and about 735 pt of the screen showing.
  if (f === 'mid') return {s: 0.8, dy: 70 - 0.8 * PHONE_TOP};
  const s = 0.9;
  return {s, dy: 1858 - s * PHONE_BOTTOM};
};

export const segmentStartsOut = (clip: Clip) => {
  const starts: number[] = [];
  let t = 0;
  for (const s of clip.segments) {
    starts.push(t);
    t += segDur(s);
  }
  return {starts, playEnd: t};
};

export const clipDuration = (clip: Clip) => segmentStartsOut(clip).playEnd + clip.hold + clip.transition;
export const clipFrames = (clip: Clip) => Math.round(clipDuration(clip) * FPS);

// Recording time → output time. A moment that was cut maps to where the cut is.
export const recToOut = (clip: Clip, rec: number) => {
  const {starts, playEnd} = segmentStartsOut(clip);
  for (let i = 0; i < clip.segments.length; i++) {
    const s = clip.segments[i];
    if (rec < s.from) return starts[i];
    if (s.freeze !== undefined) continue; // a moment at a freeze maps to the freeze's start, met just before
    if (rec <= s.to) return starts[i] + (rec - s.from) / (s.rate ?? 1);
  }
  return playEnd;
};

export const ptToCanvas = (x: number, y: number) => ({
  x: SCREEN_LEFT + x * PX_PER_PT,
  y: SCREEN_TOP + y * PX_PER_PT,
});
