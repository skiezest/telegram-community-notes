import React from 'react';
import {AbsoluteFill, Freeze, Img, OffthreadVideo, Sequence, staticFile, useCurrentFrame} from 'remotion';
import {Clip, clipFrames, framingTransform, ptToCanvas, recToOut, segmentStartsOut} from './clip';
import {FaceIdIsland} from './FaceIdIsland';
import {HideIcon} from './HideIcon';
import {FPS, PX_PER_PT, SCREEN_H, SCREEN_LEFT, SCREEN_TOP, SCREEN_W, SPRING, clamp01, easeInOutCubic, lerp, springBy} from './motion';
import {PhoneFrame} from './Phone';
import {POP_LANDED, PopOut} from './PopOut';
import {Stage} from './Stage';
import {IslandPulse, WAVE, WaveFilter, waveFront, waveMask} from './Wave';
import {TapRing} from './TapRing';

const f = (sec: number) => Math.round(sec * FPS);

// The recording at a moment of its own clock, cropped to the screen and offset by (ox, oy).
const ScreenVideo: React.FC<{src: string; startFrom: number; rate?: number; ox?: number; oy?: number; frozen?: boolean}> = ({src, startFrom, rate = 1, ox = 0, oy = 0, frozen}) => {
  const video = (
    <OffthreadVideo
      src={staticFile(src)}
      startFrom={startFrom}
      playbackRate={rate}
      muted
      style={{position: 'absolute', left: ox, top: oy, width: SCREEN_W, height: SCREEN_H}}
    />
  );
  // Remotion's Freeze adds the enclosing Sequence's own `from` to the frame it holds, so it gets a Sequence of its
  // own at 0: then frame 0 is the video's first frame, the one `startFrom` names, however deep it is nested.
  return frozen ? (
    <Sequence from={0} layout="none">
      <Freeze frame={0}>{video}</Freeze>
    </Sequence>
  ) : (
    video
  );
};

// The screen as the clip plays it: its segments back to back, frozen on the last frame, then the wave into `next`.
// The phone shows it, and so does every pop-out (offset to its crop), so a lifted card keeps playing across cuts.
const ScreenTimeline: React.FC<{clip: Clip; next: Clip; ox?: number; oy?: number; wave?: boolean}> = ({clip, next, ox = 0, oy = 0, wave}) => {
  const frame = useCurrentFrame();
  const {starts, playEnd} = segmentStartsOut(clip);
  const last = clip.segments[clip.segments.length - 1];
  const T = frame / FPS - (playEnd + clip.hold);
  const front = waveFront(T);
  return (
    <div style={{position: 'absolute', inset: 0, filter: wave && front.on ? 'url(#pulseWave)' : undefined}}>
      {/* Each segment runs to the next one's (rounded) start, so rounding never leaves an empty frame between them. */}
      {clip.segments.map((s, i) => (
        <Sequence key={i} from={f(starts[i])} durationInFrames={Math.max(1, f(starts[i + 1] ?? playEnd) - f(starts[i]))}>
          <ScreenVideo
            src={s.slowSrc ?? s.src ?? clip.src}
            startFrom={s.slowSrc ? 0 : f(s.from)}
            rate={s.slowSrc ? 1 : s.rate}
            ox={ox}
            oy={oy}
            frozen={s.freeze !== undefined}
          />
          {s.overlay &&
            (s.overlay.video ? (
              <OffthreadVideo
                transparent
                muted
                src={staticFile(s.overlay.src)}
                style={{position: 'absolute', left: ox, top: oy + s.overlay.y, width: SCREEN_W, height: s.overlay.h}}
              />
            ) : (
              <Img src={staticFile(s.overlay.src)} style={{position: 'absolute', left: ox, top: oy + s.overlay.y, width: SCREEN_W, height: s.overlay.h}} />
            ))}
        </Sequence>
      ))}
      <Sequence from={f(playEnd)}>
        <ScreenVideo src={last.src ?? clip.src} startFrom={f(last.freeze !== undefined ? last.from : last.to) - 1} ox={ox} oy={oy} frozen />
      </Sequence>
      {T >= WAVE.waveAt && (
        <div style={{position: 'absolute', inset: 0, ...(front.on ? {maskImage: waveMask(T, ox, oy), WebkitMaskImage: waveMask(T, ox, oy)} : {})}}>
          <ScreenVideo src={next.segments[0].src ?? next.src} startFrom={f(next.segments[0].from)} ox={ox} oy={oy} frozen />
        </div>
      )}
    </div>
  );
};

const useCamera = (clip: Clip, next: Clip) => {
  const t = useCurrentFrame() / FPS;
  let cur = framingTransform(clip.framing);
  const ease = (start: number, to: ReturnType<typeof framingTransform>) => {
    const p = springBy(t - start, SPRING.camera);
    cur = {s: lerp(cur.s, to.s, p), dy: lerp(cur.dy, to.dy, p)};
  };
  for (const move of clip.camera) {
    const start = recToOut(clip, move.at);
    if (t < start) break;
    ease(start, framingTransform(move.to));
  }
  const {playEnd} = segmentStartsOut(clip);
  const transitionStart = playEnd + clip.hold;
  if (t > transitionStart) ease(transitionStart, framingTransform(next.framing));
  return cur;
};

// One clip, ending in the island's wave into `next`'s first frame (itself by default, so a lone clip loops).
// `filmFrom`, `filmFrames`: where the clip sits in the film and the film's length, so the backdrop runs on the film's
// clock and loops with it.
export const ClipView: React.FC<{clip: Clip; next?: Clip; filmFrom?: number; filmFrames?: number}> = ({clip, next = clip, filmFrom = 0, filmFrames}) => {
  const frame = useCurrentFrame();
  const {playEnd} = segmentStartsOut(clip);
  const cam = useCamera(clip, next);
  const T = frame / FPS - (playEnd + clip.hold);

  return (
    <Stage offset={filmFrom} period={filmFrames ?? clipFrames(clip)}>
      <AbsoluteFill style={{transform: `translateY(${cam.dy}px) scale(${cam.s})`, transformOrigin: '960px 0px'}}>
        <PhoneFrame>
          <WaveFilter T={T} />
          <ScreenTimeline clip={clip} next={next} wave />
          {clip.faceId.map((at, i) => (
            <FaceIdIsland key={i} at={f(recToOut(clip, at))} status={clip.faceIdStatus?.[i]} />
          ))}
          <IslandPulse T={T} />
        </PhoneFrame>

        {/* Pop-outs: the screen, cropped to the element, lifted off the phone. */}
        {clip.pops.map((p, i) => {
          const tl = ptToCanvas(p.rect[0], p.rect[1]);
          const rect = {x: tl.x, y: tl.y, w: p.rect[2] * PX_PER_PT, h: p.rect[3] * PX_PER_PT};
          const icon = p.hideIcon;
          return (
            <PopOut
              key={`p${i}`}
              rect={rect}
              radius={(p.radius ?? 14) * PX_PER_PT}
              at={f(recToOut(clip, p.at))}
              hold={p.hold}
              scale={p.scale}
              shine={p.shine}
              bounce={p.bounce}
              burn={p.burn}
              overlay={icon ? (t) => <HideIcon t={t} cx={(icon.x - p.rect[0]) * PX_PER_PT} cy={(icon.y - p.rect[1]) * PX_PER_PT} bg={icon.bg} handBack={p.hold + POP_LANDED} /> : undefined}
            >
              <ScreenTimeline clip={clip} next={next} ox={SCREEN_LEFT - rect.x} oy={SCREEN_TOP - rect.y} />
            </PopOut>
          );
        })}

        {/* Touch indicators. */}
        {clip.rings.map((r, i) => {
          const c = ptToCanvas(r.x, r.y);
          const path = r.path?.map((p) => ({t: p.t, ...ptToCanvas(p.x, p.y)}));
          return <TapRing key={`r${i}`} kind={r.kind} x={c.x} y={c.y} at={f(recToOut(clip, r.at))} hold={r.hold} path={path} />;
        })}
      </AbsoluteFill>
    </Stage>
  );
};
