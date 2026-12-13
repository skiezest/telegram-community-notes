import React from 'react';
import {clamp01, easeInOutCubic} from './motion';

// The Hide row's icon, animated with Telegram's own two icons (Images.xcassets, Chat/Context Menu): it starts as the
// row's icon, `Eye` (an eye with a slash); the slash rewinds into its top-left end, leaving `EyeOpen`; then it draws back
// across with a springy pop and it ends on `Eye` again, which then hands back to the recording's own icon. Drawn at the
// icon's real size (24 pt, 72 px) and colour over a patch of the row's colour. `t`: seconds since the pop-out's lift.

// Chat/Context Menu/Eye (eye_301.svg) and EyeOpen (eye_open_24.svg), 24 × 24.
const EYE =
  'M4.47024 3.52973C4.21054 3.27004 3.78948 3.27004 3.52979 3.52973C3.27009 3.78943 3.27009 4.21049 3.52979 4.47019L19.5298 20.4702C19.7895 20.7299 20.2105 20.7299 20.4702 20.4702C20.7299 20.2105 20.7299 19.7894 20.4702 19.5297L17.4681 16.5276C19.2332 15.3101 20.384 13.7481 20.9455 12.8656C21.3679 12.2017 21.3532 11.361 20.8984 10.7134C19.8408 9.20775 16.8814 5.73438 12.0002 5.73438C10.334 5.73438 8.89172 6.13908 7.67259 6.73209L4.47024 3.52973ZM8.67783 7.73733L9.87465 8.93415C10.4777 8.51528 11.2102 8.26977 12.0001 8.26977C14.0601 8.26977 15.7301 9.93974 15.7301 11.9998C15.7301 12.7896 15.4846 13.5221 15.0657 14.1252L16.5091 15.5686C18.1655 14.4907 19.2662 13.0274 19.8234 12.1516C19.9591 11.9382 19.9529 11.6812 19.81 11.4779C18.82 10.0684 16.2073 7.06438 12.0002 7.06438C10.7522 7.06438 9.64448 7.3287 8.67783 7.73733ZM14.1011 13.1606C14.2916 12.8166 14.4001 12.4209 14.4001 11.9998C14.4001 10.6743 13.3255 9.59977 12.0001 9.59977C11.579 9.59977 11.1832 9.70821 10.8392 9.89869L14.1011 13.1606ZM5.77358 7.91384C4.47869 8.91015 3.58879 10.0203 3.10194 10.7134C2.64713 11.361 2.63243 12.2017 3.05484 12.8656C4.0682 14.4583 7.00115 18.2644 12.0002 18.2644C13.2924 18.2644 14.4465 18.0101 15.4651 17.6054L14.4231 16.5634C13.6864 16.7961 12.879 16.9344 12.0002 16.9344C7.72658 16.9344 5.14002 13.6652 4.17696 12.1516C4.04117 11.9382 4.04746 11.6812 4.1903 11.4779C4.66401 10.8034 5.50924 9.76394 6.72289 8.86315L5.77358 7.91384ZM8.51844 10.6586C8.35801 11.0748 8.27006 11.527 8.27006 11.9998C8.27006 14.0598 9.94004 15.7298 12.0001 15.7298C12.4728 15.7298 12.925 15.6418 13.3412 15.4814L12.2471 14.3872C12.1659 14.3955 12.0835 14.3998 12.0001 14.3998C10.6746 14.3998 9.60006 13.3252 9.60006 11.9998C9.60006 11.9164 9.60431 11.834 9.61262 11.7528L8.51844 10.6586Z';
const EYE_OPEN_OUTLINE =
  'M3.64 11.09C4.94 9.25 7.72 6.4 12 6.4C16.28 6.4 19.06 9.25 20.36 11.09C20.66 11.52 20.67 12.07 20.39 12.51C19.39 14.08 16.6 17.6 12 17.6C7.4 17.6 4.61 14.08 3.61 12.51C3.33 12.07 3.34 11.52 3.64 11.09Z';

// The slash: from (4, 4) to (20, 20), 1.33 wide, with a 1-unit gap cut around it (as in `Eye`).
const SLASH_LEN = 16 * Math.SQRT2;

const ICON = 72; // px: 24 pt
const PATCH = 120; // px, a soft disc

// `handBack`: when (seconds since the lift) to hand back to the recording's own icon, once the card has landed at 1×,
// where the two are the same size: handing back while the card is still up shows the video's softer, enlarged icon
// replacing ours, a visible jump.
export const HideIcon: React.FC<{t: number; cx: number; cy: number; bg: string; ink?: string; handBack?: number}> = ({
  t,
  cx,
  cy,
  bg,
  ink = '#000',
  handBack = 1.8,
}) => {
  // The patch fades in over the recording's own identical icon, and out once the icon is back to it, still and at 1×.
  const patch = clamp01((t - 0.3) / 0.08) * (1 - clamp01((t - handBack) / 0.15));
  if (patch <= 0) return null;
  // The slash rewinds into its top-left end (the eye opens), holds a beat, then draws back out from that same end: one
  // loop, there and back.
  const rewind = easeInOutCubic(clamp01((t - 0.42) / 0.3));
  const redraw = 1 - Math.pow(1 - clamp01((t - 0.98) / 0.2), 3);
  const drawn = t < 0.98 ? 1 - rewind : redraw; // the share of the slash showing, always from (4, 4)
  // The icon pops as the slash lands, a damped bounce that is fully settled by 1.6 s.
  const k = t - 1.1;
  const pop = k > 0 ? 1 + 0.15 * Math.sin(Math.min(Math.PI * 2, k * 13)) * Math.exp(-k * 7) : 1;
  // Telegram's exact `Eye` stays underneath, opaque, at the start and from 1.62 s; the rebuilt icon is drawn over it while
  // it moves and dissolves into it once still (over an opaque copy, so no grey double), before the patch hands back.
  const exactUnder = t < 0.42 || t >= 1.62;
  const rebuilt = t < 0.42 ? 0 : 1 - clamp01((t - 1.62) / 0.1);
  const dashLen = SLASH_LEN * drawn;
  const dash = {strokeDasharray: `${dashLen} ${SLASH_LEN * 2}`, strokeDashoffset: 0};
  return (
    <div style={{position: 'absolute', left: cx - PATCH / 2, top: cy - PATCH / 2, width: PATCH, height: PATCH, pointerEvents: 'none', opacity: patch}}>
      <div style={{position: 'absolute', inset: 0, borderRadius: '50%', background: `radial-gradient(circle, ${bg} 55%, transparent 72%)`}} />
      <svg
        viewBox="0 0 24 24"
        width={ICON}
        height={ICON}
        style={{position: 'absolute', left: (PATCH - ICON) / 2, top: (PATCH - ICON) / 2, transform: `scale(${pop})`, overflow: 'visible', opacity: 0.92 /* Telegram's glyph renders a touch lighter */}}
      >
        <defs>
          <mask id={`gap-${Math.round(cx)}-${Math.round(cy)}`} maskUnits="userSpaceOnUse" x={-4} y={-4} width={32} height={32}>
            <rect x={-4} y={-4} width={32} height={32} fill="#fff" />
            {dashLen > 0.01 && <line x1={4} y1={4} x2={20} y2={20} stroke="#000" strokeWidth={3.33} strokeLinecap="round" {...dash} />}
          </mask>
        </defs>
        {exactUnder && <path d={EYE} fill={ink} fillRule="evenodd" />}
        <g opacity={rebuilt}>
          <g mask={`url(#gap-${Math.round(cx)}-${Math.round(cy)})`}>
            <path d={EYE_OPEN_OUTLINE} fill="none" stroke={ink} strokeWidth={1.33} strokeLinejoin="round" />
            <circle cx={12} cy={12} r={3.065} fill="none" stroke={ink} strokeWidth={1.33} />
          </g>
          {dashLen > 0.01 && <line x1={4} y1={4} x2={20} y2={20} stroke={ink} strokeWidth={1.33} strokeLinecap="round" {...dash} />}
        </g>
      </svg>
    </div>
  );
};
