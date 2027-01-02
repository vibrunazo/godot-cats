// template: cat01
// uses: panel
// uses: scenery
// What stands on the farm at harvest, level 2. tools/ground/scenery.json says which cells each thing has. The sheaf in the last
// cell and the straw on the bale, the cart and the hat of the scarecrow come from tools/ground/scenery.py.
// Affinity needs about half a minute for each half, and its connection waits a minute: draw them with `--only large` and
// `--only small`, one after the other.
const WOOD = ['#a87844', '#996a39', '#a27040', '#916232', '#8a5c30'];
const STRAW = (top, bottom) => falling(['#dedede', '#b4b4b4', '#808080'], top, bottom);

/** A pumpkin from above: ribs around its stem. */
function pumpkin(name, x, y, r, turn, colors = ['#ee8a2b', '#dd7420', '#c9621a'], deep = '#8a3d10') {
  oval(name, x, y, r * 0.95, r * 0.92, { fill: deep, effects: { outer: [r * 0.3, 0, 0.65] } });
  // Every other rib first, so the ones between lie a little over their neighbors.
  const ribs = around(10, turn), rib = `M${r * 0.05} 0 C${r * 0.3} ${-r * 0.16} ${r * 0.5} ${-r * 0.35} ${r * 0.8} ${-r * 0.29} C${r * 1.05} ${-r * 0.2} ${r * 1.05} ${r * 0.2} ${r * 0.8} ${r * 0.29} C${r * 0.5} ${r * 0.35} ${r * 0.3} ${r * 0.16} ${r * 0.05} 0 Z`;
  for (const a of [...ribs.filter((_, i) => i % 2), ...ribs.filter((_, i) => i % 2 === 0)])
    draw(`${name}_rib`, place(rib, x, y, a), { fill: falling(colors, y - r, y + r), effects: { bevel: [r * 0.17, r * 0.13, 0.6], inner: [r * 0.12, 0.45], outer: [r * 0.06, 0, 0.5] } });
  draw(`${name}_star`, around(5, turn + 20).map((a) => leaf(x, y, r * 0.34, r * 0.16, a)).join(' '), { fill: '#6d7a35', effects: SMALL });
  const [u, v] = way(turn + 10, r * 0.2), [p, q] = way(turn + 50, r * 0.42);
  draw(`${name}_stem`, tube([[x, y], [x + u, y + v], [x + p, y + q]], r * 0.22, r * 0.17), { fill: '#8d9448', effects: SMALL });
}
function vine(points, width = 6) { draw('vine', tube(points, width, width * 0.7), { fill: '#5f8a3a', effects: SMALL }); }
function pumpkinLeaf(x, y, r, turn) {
  draw('pumpkin_leaf', ruffle(x, y, r, r * 0.92, turn, 5, 0.16), { fill: pick(['#5f9440', '#4f8438', '#6fa049']), effects: MID });
  draw('pumpkin_leaf_ribs', around(5, turn + 18).map((a) => { const [u, v] = way(a, r * 0.86); return line([[x, y], [x + u, y + v]]); }).join(' '), { pen: [clear('#b9d68a', 150), 2] });
}
/** A cob of corn from its foot at x, y, half out of its husk. */
function corn(x, y, long, wide, turn) {
  draw('corn_husk', place(`${leaf(0, 0, long * 0.62, wide, 17)} ${leaf(0, 0, long * 0.58, wide, -18)}`, x, y, turn), { fill: '#8fae52', effects: SMALL });
  draw('corn', place(tube([[long * 0.2, 0], [long * 0.55, 0], [long * 0.93, 0]], wide, wide * 0.55), x, y, turn), { fill: '#c98f1c', effects: MID });
  const grains = [];
  for (let i = 0; i < 12; i++) for (const side of [-0.36, -0.12, 0.12, 0.36]) {
    const t = 0.22 + i * 0.061, width = wide * (1 - 0.42 * Math.max(0, t - 0.3) / 0.63);
    grains.push(blob(long * t, side * width, long * 0.029, width * 0.115));
  }
  draw('corn_grains', place(grains.join(' '), x, y, turn), { fill: '#f3cb45', effects: TINY });
  draw('corn_husk_front', place(`${leaf(-2, 0, long * 0.4, wide * 0.62, 21)} ${leaf(-2, 0, long * 0.37, wide * 0.62, -22)}`, x, y, turn), { fill: '#a9c466', effects: SMALL });
}

if (!ONLY.length || ONLY.includes('large')) {
canvas(4 * SIDE, 4 * SIDE);

// A patch of pumpkins on their vines.
cellAt(0, 0);
vine([[70, 190], [120, 150], [200, 168], [262, 130], [330, 160], [420, 120], [470, 150]]);
vine([[200, 168], [226, 210], [286, 222]], 5);
vine([[262, 130], [250, 84], [292, 52]], 5);
for (const [x, y, r, turn] of [[62, 82, 32, 30], [188, 62, 34, 75], [212, 196, 32, 10], [306, 78, 31, 50], [318, 198, 35, 0], [462, 86, 30, 20], [470, 176, 32, 60]]) pumpkinLeaf(x, y, r, turn);
pumpkin('pumpkin', 124, 124, 74, 8);
pumpkin('pumpkin', 394, 136, 62, 25, ['#f0973a', '#e07f28', '#cc6a1e']);
pumpkin('pumpkin', 258, 146, 40, 0, ['#e9a04a', '#d98734', '#c27024']);

// A scarecrow with a crow on its arm. Its face shows, as those of the cats do.
cellAt(2, 0);
boards('pole', [[256, 152, 448, 15, 0, '#8a5c30']]);
for (const side of [-1, 1]) draw('glove', [[0, 0, 24, 19, 0], [20, -10, 15, 6.5, -16], [24, 1, 15, 6.5, 2], [19, 12, 14, 6.5, 20], [2, -20, 7, 12, 14]].map(([u, v, rx, ry, turn]) => blob(256 + side * (176 + u), 152 + v, rx, ry, side * turn)).join(' '), { fill: '#d8b27a', effects: MID });
draw('shirt', 'M200 128 C160 126 130 124 92 124 C86 140 86 164 92 180 C134 180 160 184 184 196 C190 214 196 226 206 232 C240 240 272 240 306 232 C316 226 322 214 328 196 C352 184 378 180 420 180 C426 164 426 140 420 124 C382 124 352 126 312 128 Z', { fill: falling(['#c9503f', '#a93d32', '#7c2724'], 120, 236), effects: BIG });
for (const [color, wide, shift] of [['#5b1b1c', 6, 0], ['#edb36a', 2.5, 11]]) {
  const lines = [];
  for (const u of [104, 134, 164, 334, 364, 394]) lines.push(line([[u + shift, 126], [u + shift, 180]]));
  for (const v of [136, 160]) lines.push(line([[92, v + shift * 0.8], [200, v + shift * 0.8]]), line([[312, v + shift * 0.8], [420, v + shift * 0.8]]));
  draw('shirt_plaid', lines.join(' '), { pen: [clear(color, 130), wide] });
}
draw('straw_hair', `${around(9, 0).map((_, i) => leaf(200, 118, between(34, 50), 9, 78 + i * 11)).join(' ')} ${around(9, 0).map((_, i) => leaf(312, 118, between(34, 50), 9, 14 + i * 11)).join(' ')}`, { fill: '#c0c0c0', effects: SMALL });
draw('face', ruffle(256, 150, 58, 54, 0, 5, 0.012), { fill: falling(['#e6c890', '#d3ae70', '#a98149'], 96, 204), effects: BIG });
for (const x of [233, 279]) {
  oval('eye', x, 148, 9, 9, { fill: '#33261f', effects: SMALL });
  draw('eye_thread', `${line([[x - 4, 144], [x + 4, 152]])} ${line([[x + 4, 144], [x - 4, 152]])}`, { pen: ['#d9c6a0', 1.8] });
}
draw('nose', 'M256 156 C262 156 267 166 264 170 C260 173 252 173 248 170 C245 166 250 156 256 156 Z', { fill: '#dd7626', effects: SMALL });
const smile = Array.from({ length: 9 }, (_, i) => [232 + i * 6, 178 + 8 * Math.sin(i / 8 * Math.PI)]);
draw('smile', [line(smile), ...smile.map(([x, y]) => line([[x, y - 4], [x, y + 4]]))].join(' '), { pen: ['#4a3322', 2.2] });
draw('shade', blob(256, 112, 60, 16), { fill: clear('#3a2410', 90) });
draw('straw_brim', blob(256, 98, 98, 32), { fill: STRAW(66, 130), effects: { bevel: [10, 8, 0.6], inner: [10, 0.5], outer: [14, 0, 0.7] } });
draw('straw_crown', 'M204 92 C204 52 226 26 256 26 C286 26 308 52 308 92 C290 104 222 104 204 92 Z', { fill: STRAW(26, 104), effects: BIG });
draw('top_band', tube([[206, 82], [256, 93], [306, 82]], 14), { fill: '#8c2f2b', effects: SMALL });
draw('top_crow_tail', leaf(394, 116, 44, 22, 24), { fill: '#22232e', effects: SMALL });
draw('top_crow', blob(378, 110, 31, 18, 22), { fill: '#2b2d3b', effects: MID });
draw('top_crow_wings', `${leaf(362, 95, 52, 20, 34)} ${leaf(354, 112, 52, 20, 12)}`, { fill: '#383b4d', effects: SMALL });
draw('top_crow_beak', leaf(342, 95, 21, 11, 204), { fill: '#e09b2d', effects: TINY });
oval('top_crow_head', 350, 98, 14, 13, { fill: '#2b2d3b', effects: SMALL });
oval('top_crow_eye', 346, 93, 2.8, 2.8, { fill: '#f2e6b0' });

// A cart of two by two cells with hay and pumpkins.
cellAt(0, 1);
for (const y of [170, 342]) draw('shaft', tube([[24, y + (y < 256 ? 14 : -14)], [90, y], [180, y]], 15), { fill: '#7c5229', effects: MID });
boards('cross', [[46, 256, 150, 14, 90, '#8a5c30']]);
for (const y of [104, 408]) {
  draw('wheel', box(226, y - 15, 392, y + 15, 12), { fill: '#3f3a38', effects: BIG });
  draw('wheel_wood', box(238, y - 9, 380, y + 9, 7), { fill: '#8a5c30', effects: SMALL });
  oval('wheel_hub', 309, y, 15, 15, { fill: '#6d6862', effects: SMALL });
}
draw('bed', box(128, 124, 486, 388, 10), { fill: '#4b3018', effects: BIG });
boards('bed', Array.from({ length: 6 }, (_, i) => [307, 150 + i * 42.5, 336, 39, 0, WOOD[i % 5]]), SMALL);
boards('side', [[307, 132, 370, 20, 0, '#b3824c'], [307, 380, 370, 20, 0, '#996a39'], [132, 256, 262, 20, 90, '#a97a45'], [482, 256, 262, 20, 90, '#9a6c3b']]);
draw('straw_mound', stone(318, 256, 140, 102, 0), { fill: STRAW(150, 364), effects: { bevel: [34, 26, 0.6], inner: [26, 0.5], outer: [18, 0, 0.65] } });
pumpkin('top_pumpkin', 262, 228, 50, 12);
pumpkin('top_pumpkin', 376, 282, 42, 40, ['#f0973a', '#e07f28', '#cc6a1e']);
pumpkin('top_pumpkin', 366, 196, 31, 5, ['#e9a04a', '#d98734', '#c27024']);

exportScenery('farm_large');
}

if (!ONLY.length || ONLY.includes('small')) {
canvas(4 * SIDE, 4 * SIDE);

// A bale of straw.
cellAt(2, 1);
draw('straw_bale', box(30, 52, 226, 204, 30), { fill: STRAW(52, 204), effects: { bevel: [24, 18, 0.6], inner: [20, 0.5], outer: [18, 0, 0.65] } });
for (const x of [82, 174]) draw('top_twine', tube([[x, 53], [x + 4, 90], [x + 4, 166], [x, 203]], 6), { fill: '#8c5a2b', effects: SMALL });

// One big pumpkin.
cellAt(3, 1);
pumpkinLeaf(60, 176, 30, 20);
pumpkinLeaf(196, 66, 27, 50);
pumpkin('pumpkin', 128, 126, 82, 18);

// Two small ones, one of them pale.
cellAt(2, 2);
pumpkinLeaf(178, 84, 31, 35);
pumpkin('pumpkin', 88, 116, 50, 30, ['#f0973a', '#e07f28', '#cc6a1e']);
pumpkin('pumpkin', 170, 160, 42, 8, ['#e8dcb4', '#d6c590', '#b9a46c'], '#77683c');

// A crate of corn.
cellAt(3, 2);
draw('crate', box(34, 50, 222, 206, 5), { fill: '#3f2913', effects: BIG });
[[58, 82, 8], [200, 108, 176], [56, 134, -5], [202, 158, 184], [60, 178, 3]].forEach(([x, y, turn]) => corn(x, y, 146, 32, turn));
boards('crate', [[128, 52, 200, 20, 0, '#b3824c'], [128, 204, 200, 20, 0, '#996a39'], [38, 128, 146, 20, 90, '#a97a45'], [218, 128, 146, 20, 90, '#9a6c3b']]);
draw('crate_nails', [[38, 52], [218, 52], [38, 204], [218, 204]].map(([x, y]) => blob(x, y, 3.5, 3.5)).join(' '), { fill: '#55504a', effects: TINY });

// Two open sacks of grain.
cellAt(0, 3);
for (const [x, y, r, turn] of [[94, 100, 62, 10], [164, 166, 58, 70]]) {
  draw('sack', ruffle(x, y, r, r * 0.95, turn, 7, 0.035), { fill: falling(['#c29c64', '#a98250', '#7f5d34'], y - r, y + r), effects: BIG });
  draw('sack_rim', ruffle(x, y, r * 0.74, r * 0.7, turn, 9, 0.03), { fill: falling(['#dcbd88', '#c3a06a', '#9f7c49'], y - r, y + r), effects: MID });
  draw('sack_hole', ruffle(x, y, r * 0.57, r * 0.54, turn, 9, 0.02), { fill: '#a5761f', effects: { inner: [12, 0.75] } });
  const grains = Array.from({ length: 46 }, (_, i) => { const [u, v] = way(i * 137.5, r * 0.49 * Math.sqrt((i + 0.5) / 46)); return blob(x + u, y + v * 0.95, 5, 2.9, i * 77); });
  draw('sack_grain', grains.join(' '), { fill: '#e8bb50', effects: TINY });
}

// Sunflowers.
cellAt(1, 3);
for (const [x, y, long, wide, turn] of [[96, 96, 84, 46, 200], [96, 96, 80, 44, 270], [172, 128, 78, 44, -30], [172, 128, 76, 44, 40], [100, 176, 78, 44, 150], [100, 176, 72, 42, 80]]) {
  draw('sun_leaf', leaf(x, y, long, wide, turn), { fill: '#5b8f3b', effects: SMALL });
  const [u, v] = way(turn, long * 0.9);
  draw('sun_leaf_rib', line([[x, y], [x + u, y + v]]), { pen: [clear('#b9d68a', 150), 2] });
}
for (const [x, y, r, turn] of [[92, 92, 52, 0], [176, 128, 46, 9], [100, 184, 42, 4]]) {
  draw('sun_back', around(15, turn + 12).map((a) => { const [u, v] = way(a, r * 0.36); return leaf(x + u, y + v, r * 0.66, r * 0.3, a); }).join(' '), { fill: '#d9961f', effects: SMALL });
  draw('sun_front', around(15, turn).map((a) => { const [u, v] = way(a, r * 0.34); return leaf(x + u, y + v, r * 0.56, r * 0.27, a); }).join(' '), { fill: '#f6c432', effects: SMALL });
  oval('sun_heart', x, y, r * 0.44, r * 0.43, { fill: '#4a2d16', effects: MID });
  draw('sun_seeds', Array.from({ length: 40 }, (_, i) => { const [u, v] = way(i * 137.5, r * 0.4 * Math.sqrt((i + 0.5) / 40)); return blob(x + u, y + v, r * 0.03, r * 0.022, i * 137.5); }).join(' '), { fill: '#9a6a32', effects: TINY });
}

// Corn lying in the field.
cellAt(2, 3);
corn(50, 92, 158, 34, 14);
corn(206, 128, 150, 33, 160);
corn(70, 196, 140, 31, -12);

// The band of the sheaf, and the stalks it holds together.
cellAt(3, 3);
draw('top_sheaf_band', tube([[92, 176], [128, 186], [164, 176]], 15), { fill: '#9c6430', effects: MID });
draw('top_sheaf_knot', `${blob(128, 184, 11, 9)} ${leaf(128, 184, 34, 11, 60)} ${leaf(128, 184, 32, 11, 118)}`, { fill: '#b27a3e', effects: SMALL });
exportScenery('farm_small');
}
