// Shapes with iOS's continuous corners.

type Pt = [number, number];
const SMOOTHING = 0.6;

// A rectangle with continuous corners (the figma-squircle construction: each corner a cubic, a circular arc, a cubic),
// as an SVG path with its top-left at (x, y).
export const smoothRectPath = (x: number, y: number, w: number, h: number, radius: number, smoothing = SMOOTHING) => {
  const budget = Math.min(w, h) / 2;
  const R = Math.min(radius, budget);
  let s = smoothing;
  let p = (1 + s) * R;
  if (p > budget) {
    s = Math.max(0, Math.min(s, budget / R - 1));
    p = budget;
  }
  const rad = (deg: number) => (deg * Math.PI) / 180;
  const arc = 90 * (1 - s);
  const L = Math.sin(rad(arc / 2)) * R * Math.SQRT2;
  const alpha = (90 - arc) / 2;
  const p34 = R * Math.tan(rad(alpha / 2));
  const beta = 45 * s;
  const c = p34 * Math.cos(rad(beta));
  const d = c * Math.tan(rad(beta));
  const b = (p - L - c - d) / 3;
  const a = 2 * b;
  // The top-right corner, in a frame at the corner: the top edge runs along -x, the right edge along +y.
  const q3: Pt = [-p + a + b + c, d];
  const e: Pt = [q3[0] + L, q3[1] + L];
  const local: Pt[] = [
    [-p, 0], [-p + a, 0], [-p + a + b, 0], q3, // cubic in
    e, // arc
    [e[0] + d, e[1] + c], [e[0] + d, e[1] + b + c], [e[0] + d, e[1] + a + b + c], // cubic out
  ];
  // Each corner is the top-right one turned a quarter turn clockwise per corner, so the path runs clockwise.
  const corners: {o: Pt; rot: (q: Pt) => Pt}[] = [
    {o: [x + w, y], rot: ([u, v]) => [u, v]},
    {o: [x + w, y + h], rot: ([u, v]) => [-v, u]},
    {o: [x, y + h], rot: ([u, v]) => [-u, -v]},
    {o: [x, y], rot: ([u, v]) => [v, -u]},
  ];
  const f = (n: number) => n.toFixed(2);
  let path = '';
  corners.forEach(({o, rot}, k) => {
    const P = local.map((q) => {
      const [u, v] = rot(q);
      return [o[0] + u, o[1] + v] as Pt;
    });
    path += `${k === 0 ? 'M' : 'L'}${f(P[0][0])},${f(P[0][1])}`;
    path += `C${f(P[1][0])},${f(P[1][1])} ${f(P[2][0])},${f(P[2][1])} ${f(P[3][0])},${f(P[3][1])}`;
    path += `A${f(R)},${f(R)} 0 0 1 ${f(P[4][0])},${f(P[4][1])}`;
    path += `C${f(P[5][0])},${f(P[5][1])} ${f(P[6][0])},${f(P[6][1])} ${f(P[7][0])},${f(P[7][1])}`;
  });
  return path + 'Z';
};
