// template: cat01
// The start button that pops up over a stop of the level map once the van is there: a sign with cat ears in the gold of
// the medallions, whose tip points at the stop. The word on it is a label of the game, so it follows the language.
const { GradientFill, GradientFillType } = require('/fills.js');
const { Gradient } = require('/colours.js');
const { TransformBuilder } = require('/geometry.js');
const { BlendMode } = require('affinity:common');

const K = 2; // pixels for a pixel of the map
const GOLD_EDGE = '#6e4c12';

/** Fill that gets darker from `top` to `bottom`, as on everything on the map. */
function shade(colors, top, bottom) {
  const gradient = Gradient.create(colors.map((color, i) => ({ colour: rgb(color), position: i / (colors.length - 1), midpoint: 0.5 })));
  const matrix = new TransformBuilder().scaleXY((bottom - top) * K, (bottom - top) * K).rotate(Math.PI / 2).translateXY(0, top * K).transform;
  return FillDescriptor.create(GradientFill.create(gradient, GradientFillType.Linear), true, matrix, BlendMode.Normal, false);
}

/** Path text of a sign with round corners around the middle of the picture, and a tip at its lower edge. */
function sign(left, top, right, bottom, r, tip, half) {
  const c = r * 0.45;
  const middle = (left + right) / 2;
  const foot = tip ? `L${middle + half} ${bottom} C${middle + half * 0.5} ${bottom} ${middle + 3} ${tip} ${middle} ${tip} C${middle - 3} ${tip} ${middle - half * 0.5} ${bottom} ${middle - half} ${bottom} ` : '';
  return `M${left + r} ${top} L${right - r} ${top} C${right - c} ${top} ${right} ${top + c} ${right} ${top + r} L${right} ${bottom - r} C${right} ${bottom - c} ${right - c} ${bottom} ${right - r} ${bottom} ${foot}`
    + `L${left + r} ${bottom} C${left + c} ${bottom} ${left} ${bottom - c} ${left} ${bottom - r} L${left} ${top + r} C${left} ${top + c} ${left + c} ${top} ${left + r} ${top} Z`;
}
const big = (text) => place(text, 0, 0, 0, K);

canvas(220 * K, 116 * K);
for (const side of [-1, 1]) {
  const x = (far) => 110 + side * far;
  draw('ear', big(`M${x(88)} 44 C${x(90)} 26 ${x(88)} 12 ${x(83)} 6 C${x(81)} 4 ${x(78)} 4 ${x(75)} 6 C${x(64)} 12 ${x(54)} 22 ${x(48)} 34 L${x(52)} 48 Z`),
    { fill: shade(['#ffd45c', '#d9922a'], 4, 48), pen: [GOLD_EDGE, 1.6 * K], effects: { bevel: [5 * K, 3 * K, 0.75], inner: [4 * K, 0.45], outer: [5 * K, 0, 0.55] } });
  draw('ear_inside', big(`M${x(81)} 38 C${x(82)} 28 ${x(82)} 20 ${x(79)} 14 C${x(71)} 19 ${x(64)} 26 ${x(60)} 34 L${x(62)} 40 Z`), { fill: '#e98d92', effects: { inner: [4 * K, 0.5] } });
}
draw('rim', big(sign(12, 30, 208, 94, 21, 110, 19)), { fill: shade(['#ffd45c', '#f0ae34', '#c9811f'], 30, 110), pen: [GOLD_EDGE, 1.6 * K], effects: { bevel: [6 * K, 2 * K, 0.75], inner: [4 * K, 0.5], outer: [7 * K, 0, 0.6] } });
draw('face', big(sign(19.5, 37.5, 200.5, 86.5, 15)), { fill: shade(['#86c94a', '#5aa631', '#38761f'], 37, 87), pen: ['#274f14', 1.2 * K], effects: { bevel: [7 * K, 6 * K, 0.45], inner: [6 * K, 0.5] } });
draw('play', big('M38 49.5 C38 46.5 41 45.2 43.5 46.8 L62 59 C64.6 60.8 64.6 63.4 62 65.2 L43.5 77.2 C41 78.8 38 77.5 38 74.5 Z'), { fill: '#fff4d6', pen: ['#274f14', 1.2 * K], effects: { bevel: [4 * K, 3 * K, 0.6], inner: [3 * K, 0.4], outer: [3 * K, 0, 0.5] } });
png('map_start_button');
save('map_start_button');
