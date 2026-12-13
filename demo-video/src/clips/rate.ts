// Rating a note. Take: takes/n6.mp4 (sky blue theme), copied to public/rate.mp4; times are its own clock, positions phone
// points. The official Community Notes bot says a post you reacted to got a
// note, quoting it; the link's View Message opens the channel at the post; Rate it opens the sheet, its mark arriving; the writer's row opens their card; Helpful flies
// the note back into the post, which now says "Rated helpful".
import {Clip} from '../clip';

const VIEW_MESSAGE = {x: 179, y: 751};
const RATE_IT = {x: 212, y: 492};
const HELPFUL = {x: 84, y: 798};
const AUTHOR = {x: 201, y: 587}; // the sheet's Written by row
const CARD = {x: 201, y: 641}; // anywhere on the writer's card closes it
const tapAt = (reaction: number) => reaction - 0.12;

export const rate: Clip = {
  id: 'Rate',
  src: 'rate.mp4',
  segments: [
    {from: 0.15, to: 0.15, freeze: 0.5}, // the notice quoting the note, a beat before the tap
    {from: 0.15, to: 2.35}, // tap View Message, the channel opens at the post
    {from: 2.35, to: 2.35, freeze: 1.9}, // the note under the post lifts out
    {from: 8.267, to: 11.2}, // tap Rate it: the note flies into the sheet, the mark arrives; Written by Calm Otter
    {from: 16.05, to: 18.85}, // tap the writer: their card springs out (alias, Top writer, record, why anonymous)
    {from: 23.35, to: 24.25}, // tap: the card goes back
    {from: 31.083, to: 33.25}, // tap Helpful: the note flies back, the badge rolls to Rated helpful
  ],
  rings: [
    {kind: 'tap', at: tapAt(0.983), ...VIEW_MESSAGE},
    {kind: 'tap', at: tapAt(8.6), ...RATE_IT},
    {kind: 'tap', at: tapAt(16.45), ...AUTHOR},
    {kind: 'tap', at: tapAt(23.65), ...CARD},
    {kind: 'tap', at: tapAt(31.433), ...HELPFUL},
  ],
  pops: [{at: 2.35, hold: 1.9, rect: [20, 480, 310, 137], radius: 6, scale: 1.5, shine: true}], // exactly the note's box
  faceId: [],
  framing: 'bottom', // close on the lower screen from the start, where the notice and the note are
  camera: [
    {at: 8.65, to: 'sheet'}, // the sheet rises: zoom out so all of it shows, with room above
    {at: 31.53, to: 'bottom'}, // back in as it closes
  ],
  hold: 1.2,
  transition: 1.3,
};
