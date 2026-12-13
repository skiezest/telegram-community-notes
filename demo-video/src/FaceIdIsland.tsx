import React from "react";
import {
  Img,
  OffthreadVideo,
  Sequence,
  staticFile,
  useCurrentFrame,
} from "remotion";
import { FACE_ID_PILL } from "./faceidPill";
import { SCREEN_W } from "./motion";

// Face ID in the Dynamic Island, as iOS shows it when an app asks for it: the island springs open into a wider pill
// (stretching down a little as it goes), the face glyph on the left and a ring that resolves into a green check on the
// right, then folds back. The simulator cannot show it, so it is drawn here frame by frame from a 60 fps recording of
// an iPhone 17 Pro (tools/faceid_pill.py): the pill's measured size (a capsule at every frame) and the recording's own
// glyph layer, narrowed by the 18 Pro's narrower island. It sits in the screen layer, under the bezel, so the bezel's
// island and lens stay on top as on a device. Screen px.
export const FACE_ID_FRAMES = FACE_ID_PILL.length;
const CX = SCREEN_W / 2;

// The status bar making way for it (tools/status_bake.py): a strip of the screen's status band, from its first frame.
const STATUS = { y: 62, h: 70, frames: 108 };

export const FaceIdIsland: React.FC<{ at: number; status?: string }> = ({
  at,
  status,
}) => {
  const i = useCurrentFrame() - at;
  const statusBar = status && i >= 0 && i < STATUS.frames && (
    <Sequence from={at} layout="none">
      <OffthreadVideo
        transparent
        muted
        src={staticFile(status)}
        style={{
          position: "absolute",
          left: 0,
          top: STATUS.y,
          width: SCREEN_W,
          height: STATUS.h,
        }}
      />
    </Sequence>
  );
  if (i < 0 || i >= FACE_ID_FRAMES) return statusBar || null;
  const [w, h, top] = FACE_ID_PILL[i];
  return (
    <>
      {statusBar}
      <div
        style={{
          position: "absolute",
          left: CX - w / 2,
          top,
          width: w,
          height: h,
          borderRadius: h / 2,
          overflow: "hidden",
          background: "#000",
        }}
      >
        <Img
          src={staticFile(`faceid/p_${String(i).padStart(3, "0")}.png`)}
          style={{
            position: "absolute",
            inset: 0,
            width: "100%",
            height: "100%",
          }}
        />
      </div>
    </>
  );
};
