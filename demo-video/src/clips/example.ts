import {Clip} from '../clip';

// A clip template. Every time is seconds of the TAKE (the simulator recording in public/); every position is the
// phone's points (402 × 874 on an iPhone 18 Pro). Fill it from `python ../scripts/events.py public/take1.mp4`, which
// prints the onset of every UI reaction: a tap's ring goes at `reaction − 0.12`.
// See the remotion-film skill (retiming) and the motion rules in the feature-film skill.
export const example: Clip = {
  id: 'Example',
  src: 'take1.mp4',
  segments: [
    // Plain navigation: play it, idle stretches cut (cuts between identical frames are invisible).
    {from: 0.0, to: 2.0},
    // The feature's entry point: hold the UI still while a pop-out lifts the new menu item.
    // {from: 2.0, to: 2.0, freeze: 1.85},
    // Navigation the viewer has seen a thousand times: quicker.
    // {from: 2.0, to: 4.0, rate: 1.4},
    // The hero effect: slowed, from a pre-slowed file with blended frames (tools/slow.sh), with a baked overlay.
    // {from: 4.0, to: 5.0, rate: 0.5, slowSrc: 'slow/hero.mp4', overlay: {src: 'burn/hero.webm', y: 1590, h: 488, video: true}},
  ],
  rings: [
    // {kind: 'long', at: 0.3, x: 200, y: 640, hold: 0.75},
    // {kind: 'tap', at: 1.6, x: 280, y: 687},
  ],
  pops: [
    // {at: 2.0, hold: 1.75, rect: [12, 688, 220, 42], radius: 14, scale: 1.6, shine: true},
  ],
  faceId: [], // take seconds where a Face ID unlock starts (the tap's reaction); drawn in the island
  framing: 'top',
  camera: [
    // {at: 3.0, to: 'mid'}, // only inside an app transition
  ],
  hold: 1.4, // seconds on the last frame before the wave into the next clip
  transition: 1.3, // the island's pulse wave
};
