// Clip 2: adding context. Take: takes/n2.mp4 (green theme), copied to public/add.mp4; times are its own clock,
// positions phone points. Long-press the goldfish post, Add Context, the note is typed (cut: the simulator's typing
// hides the keyboard, so the clip goes from the empty alert before the keyboard rises to the filled one, both centred),
// Submit: the post scrolls into view, readers' ratings count up, and the note goes live.
import {Clip} from '../clip';

const POST = {x: 167, y: 736};
const ADD_CONTEXT = {x: 119, y: 709};
const SUBMIT = {x: 269, y: 588};
const tapAt = (reaction: number) => reaction - 0.12;

export const add: Clip = {
  id: 'Add',
  src: 'add.mp4',
  segments: [
    {from: 2.5, to: 4.3}, // long-press the post, the menu
    {from: 4.3, to: 4.3, freeze: 1.9}, // Add Context lifts out of the menu
    {from: 13.2, to: 15.75}, // tap it: the alert, before the keyboard rises
    {from: 23.9, to: 25.2}, // the note typed
    {from: 33.7, to: 39.0}, // Submit: the post scrolls into view, 0 → 20 ratings, the note goes live
    {from: 39.0, to: 39.0, freeze: 2.0}, // the live note lifts out
    {from: 39.0, to: 39.6},
  ],
  rings: [
    {kind: 'long', at: 2.87, hold: 0.7, ...POST},
    {kind: 'tap', at: tapAt(13.5), ...ADD_CONTEXT},
    {kind: 'tap', at: tapAt(34.083), ...SUBMIT},
  ],
  pops: [
    {at: 4.3, hold: 1.75, rect: [12, 688, 219, 42], radius: 14, scale: 1.6, shine: true},
    {at: 39.0, hold: 1.85, rect: [18, 648, 308, 125], radius: 14, scale: 1.2, shine: true},
  ],
  faceId: [],
  framing: 'bottom',
  camera: [],
  hold: 1.0,
  transition: 1.3,
};
