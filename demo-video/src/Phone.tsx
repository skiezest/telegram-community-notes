import React from 'react';
import {Img, staticFile} from 'remotion';
import {PHONE, SCREEN_H, SCREEN_LEFT, SCREEN_TOP, SCREEN_W} from './motion';

// The screen recording, under Apple's product bezel. The bezel image carries the Dynamic Island (with its lens), which
// sits exactly over the simulator's own island in the recording, so there is one cutout, not two.
export const PhoneFrame: React.FC<{children: React.ReactNode}> = ({children}) => (
  <>
    <div
      style={{
        position: 'absolute',
        left: SCREEN_LEFT,
        top: SCREEN_TOP,
        width: SCREEN_W,
        height: SCREEN_H,
        borderRadius: 60 * 3,
        overflow: 'hidden',
        background: '#000',
      }}
    >
      {children}
    </div>
    <Img
      src={staticFile('bezel.png')}
      style={{position: 'absolute', left: PHONE.img.left, top: PHONE.img.top, width: PHONE.img.w, height: PHONE.img.h}}
    />
  </>
);
