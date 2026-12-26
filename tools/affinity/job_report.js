// template: cat01
// folder: report
// The parts of the screen after a battle: a clipboard for the client's review, signs with cat ears for a job done and
// mouse ears for a job lost, buttons, medals for a new colleague or the mouse that got through, and a note.
// Everything is drawn at twice its size on the screen. The words are labels of the game, so they follow the language.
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

picture('report_board', 820, 540, () => {
  draw('board', big(box(20, 16, 800, 518, 26)), { fill: shade(['#c58447', '#96592b', '#633618'], 16, 518), pen: ['#3d200d', 1.8 * K],
    effects: { bevel: [11 * K, 4 * K, 0.65], inner: [9 * K, 0.5], outer: [12 * K, 0, 0.6] } });
  draw('sheet_below', big(place(box(-358, -226, 358, 226, 5), 412, 269, -1.1)), { fill: shade(['#efdfbb', '#d9c08c'], 40, 500), effects: { bevel: [2 * K, 2 * K, 0.5], outer: [5 * K, 0, 0.45] } });
  draw('sheet', big('M56 38 L764 38 L764 440 L712 494 L56 494 Z'), { fill: shade(['#fffaf0', '#fdf2da', '#f0ddb4'], 38, 494), effects: { bevel: [2.5 * K, 2 * K, 0.5], outer: [6 * K, 0, 0.5] } });
  paw(640, 372, 150, rgb('#e2c995', 90));
  draw('fold', big('M712 494 C716 474 716 456 710 444 C726 448 746 446 764 440 Z'), { fill: shade(['#fffdf6', '#dcc290'], 440, 494), effects: { bevel: [3 * K, 3 * K, 0.5], outer: [5 * K, 0, 0.5] } });
});

function ears(kind, width) {
  for (const side of [-1, 1]) {
    const x = (far) => width / 2 + side * far;
    if (kind === 'cat') {
      const at = width / 2 - 20;
      draw('ear', big(`M${x(at - 16)} 80 C${x(at - 10)} 50 ${x(at - 13)} 26 ${x(at - 21)} 14 C${x(at - 24)} 10 ${x(at - 30)} 10 ${x(at - 35)} 13 C${x(at - 54)} 24 ${x(at - 72)} 42 ${x(at - 82)} 64 L${x(at - 76)} 86 Z`),
        { fill: shade(['#ffd45c', '#d9922a'], 10, 86), pen: [GOLD.edge, 1.6 * K], effects: { bevel: [8 * K, 5 * K, 0.7], inner: [6 * K, 0.45], outer: [7 * K, 0, 0.55] } });
      draw('ear_inside', big(`M${x(at - 27)} 70 C${x(at - 24)} 54 ${x(at - 24)} 40 ${x(at - 29)} 29 C${x(at - 43)} 38 ${x(at - 55)} 50 ${x(at - 62)} 64 L${x(at - 58)} 76 Z`), { fill: '#e98d92', effects: { inner: [6 * K, 0.5] } });
    } else {
      const at = x(width / 2 - 74);
      draw('ear', big(blob(at, 52, 46, 44)), { fill: shade(['#d8d3d6', '#a39ba2', '#756d77'], 8, 96), pen: [IRON.edge, 1.6 * K], effects: { bevel: [10 * K, 6 * K, 0.65], inner: [7 * K, 0.5], outer: [7 * K, 0, 0.55] } });
      draw('ear_inside', big(blob(at + side * 2, 52, 29, 28)), { fill: shade(['#f0b3b6', '#cf7f88'], 24, 80), effects: { inner: [8 * K, 0.5] } });
    }
  }
}
picture('report_sign_won', 640, 190, () => { ears('cat', 640); plate(16, 56, 624, 172, 34, 11, GOLD, GREEN); });
picture('report_sign_lost', 640, 190, () => { ears('mouse', 640); plate(16, 56, 624, 172, 34, 11, IRON, RED); });
picture('report_button', 330, 112, () => plate(10, 8, 320, 100, 28, 9, GOLD, GREEN));
picture('report_button_side', 290, 100, () => plate(10, 8, 280, 88, 25, 8, GOLD, PURPLE));

function medal(metal, color) {
  draw('ring', big(blob(160, 156, 144, 144)), { fill: shade(metal.rim, 12, 300), pen: [metal.edge, 2 * K], effects: { bevel: [12 * K, 3 * K, 0.75], inner: [6 * K, 0.5], outer: [11 * K, 0, 0.6] } });
  draw('disc', big(blob(160, 156, 118, 118)), { fill: shade(color, 38, 274), pen: [metal.edge, 2 * K], effects: { inner: [22 * K, 0.6] } });
}
picture('report_medal_won', 320, 320, () => medal(GOLD, ['#4a3a78', '#6a4fa0', '#8d6cc4']));
picture('report_medal_lost', 320, 320, () => medal(IRON, ['#3b2a30', '#5b3a3c', '#7c4a45']));

picture('report_note', 460, 250, () => {
  draw('note', big(place(box(-208, -104, 208, 104, 6), 230, 126, 0.8)), { fill: shade(['#fff6df', '#f8e6bd', '#e6cd96'], 22, 230), effects: { bevel: [3 * K, 2 * K, 0.5], outer: [8 * K, 0, 0.55] } });
});
