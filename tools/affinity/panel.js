// Parts shared by the drawn screens (job_report.js, options.js): plates with a metal rim, paws and fills that darken
// from top to bottom. A script gets them with a line `// uses: panel`. Everything is drawn at twice its size on the screen.
const { GradientFill, GradientFillType } = require('/fills.js');
const { Gradient } = require('/colours.js');
const { TransformBuilder } = require('/geometry.js');
const { BlendMode } = require('affinity:common');

const K = 2; // pixels for a pixel of the screen
const GOLD = { rim: ['#ffd45c', '#f0ae34', '#c9811f'], edge: '#6e4c12' };
const IRON = { rim: ['#ccd2de', '#969db0', '#5d6377'], edge: '#30343f' };
const GREEN = { face: ['#86c94a', '#5aa631', '#38761f'], line: '#274f14' };
const RED = { face: ['#dd5c45', '#b63729', '#7a1c18'], line: '#4a0f0d' };
const PURPLE = { face: ['#7a5fa8', '#573f83', '#35265a'], line: '#21173b' };

/** Fill that gets darker from `top` to `bottom`, as on the cats. */
function shade(colors, top, bottom) {
  const gradient = Gradient.create(colors.map((color, i) => ({ colour: rgb(color), position: i / (colors.length - 1), midpoint: 0.5 })));
  const matrix = new TransformBuilder().scaleXY((bottom - top) * K, (bottom - top) * K).rotate(Math.PI / 2).translateXY(0, top * K).transform;
  return FillDescriptor.create(GradientFill.create(gradient, GradientFillType.Linear), true, matrix, BlendMode.Normal, false);
}
const big = (text) => place(text, 0, 0, 0, K);

/** Path text of a rectangle with round corners. */
function box(left, top, right, bottom, r) {
  const c = r * 0.45;
  return `M${left + r} ${top} L${right - r} ${top} C${right - c} ${top} ${right} ${top + c} ${right} ${top + r} L${right} ${bottom - r} C${right} ${bottom - c} ${right - c} ${bottom} ${right - r} ${bottom} `
    + `L${left + r} ${bottom} C${left + c} ${bottom} ${left} ${bottom - c} ${left} ${bottom - r} L${left} ${top + r} C${left} ${top + c} ${left + c} ${top} ${left + r} ${top} Z`;
}

/** A plate with a metal rim around a colored face. */
function plate(left, top, right, bottom, r, wide, metal, color) {
  draw('rim', big(box(left, top, right, bottom, r)), { fill: shade(metal.rim, top, bottom), pen: [metal.edge, 1.6 * K],
    effects: { bevel: [wide * 0.8 * K, 2 * K, 0.75], inner: [4 * K, 0.5], outer: [7 * K, 0, 0.6] } });
  draw('face', big(box(left + wide, top + wide, right - wide, bottom - wide, r - wide * 0.75)), { fill: shade(color.face, top + wide, bottom - wide), pen: [color.line, 1.2 * K],
    effects: { bevel: [Math.min(12, (bottom - top) / 8) * K, 8 * K, 0.45], inner: [7 * K, 0.5] } });
}

function paw(x, y, size, fill, effects) {
  const at = (cx, cy, rx, ry, turn) => blob(x + cx * size, y + cy * size, rx * size, ry * size, turn);
  draw('paw', big([
    `M${x} ${y - 0.02 * size} C${x + 0.2 * size} ${y - 0.02 * size} ${x + 0.42 * size} ${y + 0.28 * size} ${x + 0.36 * size} ${y + 0.45 * size} C${x + 0.3 * size} ${y + 0.6 * size} ${x + 0.12 * size} ${y + 0.5 * size} ${x} ${y + 0.5 * size} `
    + `C${x - 0.12 * size} ${y + 0.5 * size} ${x - 0.3 * size} ${y + 0.6 * size} ${x - 0.36 * size} ${y + 0.45 * size} C${x - 0.42 * size} ${y + 0.28 * size} ${x - 0.2 * size} ${y - 0.02 * size} ${x} ${y - 0.02 * size} Z`,
    at(-0.42, 0, 0.12, 0.17, -25), at(-0.16, -0.24, 0.125, 0.18, -8), at(0.16, -0.24, 0.125, 0.18, 8), at(0.42, 0, 0.12, 0.17, 25)].join(' ')), { fill, effects });
}

const wanted = (name) => !ONLY.length || ONLY.includes(name);
function picture(name, width, height, paint) {
  if (!wanted(name)) return;
  canvas(width * K, height * K);
  paint();
  png(name);
  save(name);
}

