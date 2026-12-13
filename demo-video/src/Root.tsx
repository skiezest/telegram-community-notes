import React from 'react';
import {Composition, Sequence} from 'remotion';
import {clipFrames} from './clip';
import {ClipView} from './ClipView';
import {film} from './clips';
import {FPS, SIZE} from './motion';

// The film: the clips of `src/clips/index.ts` back to back, each waving into the next one's first frame; the last waves
// back into the first, so it loops.

const FILM_FRAMES = film.reduce((n, c) => n + clipFrames(c), 0);

const Film: React.FC = () => {
  let at = 0;
  return (
    <>
      {film.map((clip, i) => {
        const from = at;
        at += clipFrames(clip);
        return (
          <Sequence key={clip.id} from={from} durationInFrames={clipFrames(clip)}>
            <ClipView clip={clip} next={film[(i + 1) % film.length]} filmFrom={from} filmFrames={FILM_FRAMES} />
          </Sequence>
        );
      })}
    </>
  );
};

export const Root: React.FC = () => (
  <>
    <Composition
      id="Film"
      component={Film}
      durationInFrames={FILM_FRAMES}
      fps={FPS}
      width={SIZE}
      height={SIZE}
    />
    {film.map((clip) => (
      <Composition key={clip.id} id={clip.id} component={ClipView} defaultProps={{clip}} durationInFrames={clipFrames(clip)} fps={FPS} width={SIZE} height={SIZE} />
    ))}
  </>
);
