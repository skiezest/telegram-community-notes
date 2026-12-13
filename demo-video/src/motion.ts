// Motion constants measured from Telegram's blog videos (research/telegram-video-analysis.md).
export const FPS = 60;
export const SIZE = 1920;

// Phone: Apple's product bezel (black titanium, 1350 × 2760 at 3x, from the Opal app's StoreDemoBezel), drawn at 1:1 as
// in Telegram's videos: screen 1206 px wide (3 px per point, so the 3x recording maps pixel for pixel), centred,
// screen top at y = 125, the bottom bleeding off the frame.
export const PHONE = {
  img: {w: 1350, h: 2760, left: 285, top: 56},
  screenInImg: {x: 72, y: 69}, // the transparent opening, 1206 × 2622
  bandInImg: {top: 21, bottom: 2737},
  screenPt: {w: 402, h: 874},
};
export const PX_PER_PT = 3;
export const SCREEN_W = PHONE.screenPt.w * PX_PER_PT;
export const SCREEN_H = PHONE.screenPt.h * PX_PER_PT;
export const SCREEN_LEFT = PHONE.img.left + PHONE.screenInImg.x;
export const SCREEN_TOP = PHONE.img.top + PHONE.screenInImg.y;
export const PHONE_TOP = PHONE.img.top + PHONE.bandInImg.top;
export const PHONE_BOTTOM = PHONE.img.top + PHONE.bandInImg.bottom;

// A critically damped spring fits Telegram's pop-out rise: zeta ≈ 1, omega ≈ 22 rad/s (stiffness ≈ 480, damping ≈ 44).
export const springCritical = (tSec: number, omega = 22) => {
  if (tSec <= 0) return 0;
  const a = omega * tSec;
  return 1 - (1 + a) * Math.exp(-a);
};

export const clamp01 = (x: number) => Math.min(1, Math.max(0, x));
export const easeInCubic = (x: number) => x * x * x;
export const easeOutCubic = (x: number) => 1 - Math.pow(1 - x, 3);
export const easeInOutCubic = (x: number) => (x < 0.5 ? 4 * x * x * x : 1 - Math.pow(-2 * x + 2, 3) / 2);
export const lerp = (a: number, b: number, t: number) => a + (b - a) * t;

// A damped spring from 0 to 1 (unit mass): `omega` the natural frequency in rad/s, `zeta` the damping ratio
// (1 critical, below 1 a small overshoot). Everything that moves in the film moves on one of these.
export const spring01 = (tSec: number, omega: number, zeta = 1) => {
  if (tSec <= 0) return 0;
  if (zeta >= 1) {
    const a = omega * tSec;
    return 1 - (1 + a) * Math.exp(-a);
  }
  const wd = omega * Math.sqrt(1 - zeta * zeta);
  return 1 - Math.exp(-zeta * omega * tSec) * (Math.cos(wd * tSec) + ((zeta * omega) / wd) * Math.sin(wd * tSec));
};

// The film's springs: a lift that overshoots a touch, and a settle that does not.
export const SPRING = {
  pop: {omega: 15, zeta: 0.62}, // a pop-out rising
  burst: {omega: 9, zeta: 0.5}, // an element bursting out of the phone: unhurried, overshoots about 16%, settles in ~0.8 s
  drop: {omega: 17, zeta: 1}, // and going back
  camera: {omega: 11, zeta: 1},
  ring: {omega: 22, zeta: 0.8},
};
export const springBy = (tSec: number, s: {omega: number; zeta: number}) => spring01(tSec, s.omega, s.zeta);
