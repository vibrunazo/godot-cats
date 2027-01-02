// template: scratchtower
// uses: panel
// uses: scenery
// What stands on the farm at harvest, level 2. tools/ground/scenery.json says which cells each thing has. The sheaf in the last
// cell and the straw on the bale, the cart and the hat of the scarecrow come from tools/ground/scenery.py.
// Affinity's connection waits a minute, so draw it with `--only large` and `--only small`, one after the other.
const STRAW = (top, bottom) => falling(['#e2e2e2', '#b6b6b6', '#7c7c7c'], top, bottom);
const PALE = ['#f0e6c4', '#d6c590', '#8f814f'], LIGHT = ['#f9b25e', '#e68c34', '#b25c18'];

/** A vine over the ground, through places of the thing. */
function vine(points, width = 7) { draw('vine', tube(points.map(([x, y]) => see(x, y, 3)), width, width * 0.7), { fill: '#5f8a3a', effects: SMALL }); }
function pumpkinLeaf(x, y, r, turn) {
  const [u, v] = see(x, y, 8);
  draw('pumpkin_leaf', ruffle(u, v, r, r * 0.66, 0, 5, 0.15, turn), { fill: falling(pick([['#7fb04f', '#3c6d2c'], ['#6fa046', '#356427'], ['#8aba58', '#467a33']]), v - r * 0.66, v + r * 0.66), effects: MID });
  draw('pumpkin_leaf_ribs', around(5, turn * 20).map((a) => { const [p, q] = way(a, r * 0.8); return line([[u, v], [u + p, v + q * 0.66]]); }).join(' '), { pen: [clear('#c4de9a', 140), 2] });
}
/** A cob of corn from its foot at x, y of the cell, half out of its husk. */
function corn(x, y, long, wide, turn) {
  draw('corn_husk', place(`${leaf(0, 0, long * 0.62, wide, 17)} ${leaf(0, 0, long * 0.58, wide, -18)}`, x, y, turn), { fill: '#86a64a', effects: SMALL });
  draw('corn', place(tube([[long * 0.2, 0], [long * 0.55, 0], [long * 0.93, 0]], wide, wide * 0.55), x, y, turn), { fill: '#c98f1c', effects: MID });
  const grains = [];
  for (let i = 0; i < 12; i++) for (const side of [-0.36, -0.12, 0.12, 0.36]) {
    const t = 0.22 + i * 0.061, width = wide * (1 - 0.42 * Math.max(0, t - 0.3) / 0.63);
    grains.push(blob(long * t, side * width, long * 0.029, width * 0.115));
  }
  draw('corn_grains', place(grains.join(' '), x, y, turn), { fill: '#f3cb45', effects: TINY });
  draw('corn_husk_front', place(`${leaf(-2, 0, long * 0.44, wide * 0.7, 20)} ${leaf(-2, 0, long * 0.4, wide * 0.7, -21)}`, x, y, turn), { fill: '#a9c466', effects: SMALL });
}

if (!ONLY.length || ONLY.includes('large')) {
sheetOf(4 * SIDE, 4 * SIDE);

// A patch of pumpkins on their vines.
stand(0, 0, 256, 178);
vine([[-210, 30], [-130, -50], [-40, 10], [60, -70], [150, -30], [214, -60]]);
vine([[-60, 30], [10, 70], [70, 50]], 6);
for (const [x, y, r, turn] of [[-212, -30, 30, 1], [-58, -92, 32, 2], [58, -100, 30, 3], [214, -46, 29, 4], [-212, 46, 30, 5]]) pumpkinLeaf(x, y, r, turn);
pumpkin('pumpkin', -6, -22, 42, { turn: 4, colors: LIGHT });
pumpkin('pumpkin', -128, 12, 76, { turn: 12 });
pumpkin('pumpkin', 124, 18, 66, { turn: 0 });
for (const [x, y, r, turn] of [[-26, 74, 32, 6], [34, 66, 28, 7], [216, 50, 28, 8]]) pumpkinLeaf(x, y, r, turn);

// A scarecrow of one by two cells, with a crow on its arm.
stand(2, 0, 128, 470);
draw('mound', disc(0, 0, 2, 44, { wave: [5, 0.06, 1] }), { fill: falling(['#6b4930', '#3a2518'], 448, 496, 0.13), effects: MID });
draw('pole', tube([[128, 474], [128, 410], [128, 340]], 18), { fill: blend(['#b98850', '#8a5c30', '#4d3018'], 118, 0, 138, 0, 0.12), effects: MID });
draw('arms', tube([[10, 252], [128, 248], [246, 252]], 13), { fill: falling(['#b98850', '#5d3c1c'], 242, 260, 0.12), effects: MID });
for (const side of [-1, 1]) draw('glove', [[0, 0, 15, 13, 0], [12, -7, 9, 4.6, -18], [14, 1, 9, 4.6, 2], [11, 8, 9, 4.6, 22], [1, -13, 5, 8, 14]].map(([u, v, rx, ry, turn]) => blob(128 + side * (98 + u), 252 + v, rx, ry, side * turn)).join(' '), { fill: falling(['#ecca92', '#b98d56'], 236, 268, 0.08), effects: SMALL });
draw('shirt', 'M84 222 C66 224 50 226 42 228 C35 244 35 264 42 280 C60 279 74 281 84 288 C82 318 78 348 70 376 C88 390 106 380 128 390 C150 380 168 390 186 376 C178 348 174 318 172 288 C182 281 196 279 214 280 C221 264 221 244 214 228 C206 226 190 224 172 222 C150 213 106 213 84 222 Z', { fill: falling(['#d9604c', '#b03f34', '#6d1f1e'], 216, 390, 0.09), effects: BIG });
for (const [color, wide, shift] of [['#5b1b1c', 5, 0], ['#edb36a', 2.2, 8]]) {
  const lines = [];
  for (const u of [52, 70, 186, 204]) lines.push(line([[u + shift / 2, 230], [u + shift / 2, 278]]));
  for (const u of [96, 119, 142]) lines.push(line([[u + shift, 226], [u + shift, 380]]), line([[u + shift - (128 - u) * 0.1, 380], [u + shift, 300]]));
  for (const v of [240, 262]) lines.push(line([[42, v + shift * 0.7], [214, v + shift * 0.7]]));
  for (const v of [290, 314, 358]) lines.push(line([[84, v + shift * 0.7], [172, v + shift * 0.7]]));
  draw('shirt_plaid', lines.join(' '), { pen: [clear(color, 120), wide] });
}
draw('belt', tube([[80, 330], [128, 342], [176, 330]], 10), { fill: '#a9824a', effects: SMALL });
draw('belt_knot', `${blob(128, 341, 8, 7)} ${leaf(128, 342, 30, 8, 62)} ${leaf(128, 342, 27, 8, 112)}`, { fill: '#c39a5c', effects: SMALL });
draw('straw_hem', Array.from({ length: 15 }, (_, i) => leaf(78 + i * 7.2, 374, between(26, 42), 9, 90 + (7 - i) * 3.5 + between(-8, 8))).join(' '), { fill: '#b8b8b8', effects: SMALL });
for (const side of [-1, 1]) draw('straw_cuff', Array.from({ length: 5 }, (_, i) => leaf(128 + side * 82, 240 + i * 6, between(18, 27), 7, (side > 0 ? 0 : 180) + (i - 2) * 11 * side)).join(' '), { fill: '#c4c4c4', effects: SMALL });
draw('straw_hair', [-1, 1].map((side) => Array.from({ length: 8 }, (_, i) => leaf(128 + side * 34, 166, between(28, 46), 8, 90 - side * (i * 9 - 8))).join(' ')).join(' '), { fill: '#c0c0c0', effects: SMALL });
draw('face', ruffle(128, 186, 42, 41, 0, 5, 0.012), { fill: falling(['#f0d6a2', '#d6b274', '#9a7340'], 146, 228, 0.09), effects: BIG });
for (const x of [112, 144]) {
  oval('eye', x, 184, 7, 7.5, { fill: '#33261f', effects: SMALL });
  draw('eye_thread', `${line([[x - 3, 181], [x + 3, 187]])} ${line([[x + 3, 181], [x - 3, 187]])}`, { pen: ['#d9c6a0', 1.6] });
}
draw('nose', 'M128 188 C132 188 136 195 134 198 C131 201 125 201 122 198 C120 195 124 188 128 188 Z', { fill: '#dd7626', effects: SMALL });
const smile = Array.from({ length: 9 }, (_, i) => [110 + i * 4.5, 206 + 7 * Math.sin(i / 8 * Math.PI)]);
draw('smile', [line(smile), ...smile.map(([x, y]) => line([[x, y - 3.4], [x, y + 3.4]]))].join(' '), { pen: ['#4a3322', 2] });
draw('straw_brim', blob(128, 150, 76, 25), { fill: STRAW(124, 176), effects: { bevel: [6, 4, 0.6], inner: [9, 0.5], outer: [13, 0.2, 0.7] } });
draw('straw_crown', 'M88 146 C88 112 104 88 128 88 C152 88 168 112 168 146 C154 157 102 157 88 146 Z', { fill: STRAW(86, 158), effects: BIG });
draw('top_band', tube([[89, 137], [128, 148], [167, 137]], 12), { fill: falling(['#b0403a', '#6a1d1d'], 130, 152), effects: SMALL });
draw('top_crow_legs', line([[203, 232], [202, 247]]) + line([[211, 232], [212, 247]]), { pen: ['#3a3530', 2.6] });
draw('top_crow_tail', leaf(216, 222, 32, 15, 30), { fill: '#1f202a', effects: SMALL });
draw('top_crow', blob(206, 218, 23, 17, 20), { fill: falling(['#4a4d66', '#1b1c27'], 200, 236), effects: MID });
draw('top_crow_wing', leaf(194, 212, 40, 20, 26), { fill: '#3a3d52', effects: SMALL });
oval('top_crow_head', 190, 200, 13, 12, { fill: falling(['#4a4d66', '#22232f'], 188, 212), effects: SMALL });
draw('top_crow_beak', leaf(180, 200, 17, 9, 172), { fill: '#e09b2d', effects: TINY });
oval('top_crow_eye', 187, 197, 2.5, 2.5, { fill: '#f2e6b0' });

// A cart of two by two cells with straw and pumpkins. Its front board and wheel lie over the straw.
stand(0, 1, 286, 372);
const wheel = (name, x, y, r) => {
  const ring = (k) => blob(...see(x, y, r), r * k, r * k * 0.92);
  const [u, v] = see(x, y, r);
  draw(`${name}_spokes`, around(8, 11).map((a) => { const [p, q] = way(a, r * 0.88); return tube([[u, v], [u + p * 0.5, v + q * 0.46], [u + p, v + q * 0.92]], 10, 8); }).join(' '), { fill: falling(['#c3935a', '#7c5229'], v - r, v + r, 0.1), effects: SMALL });
  const rim = Array.from({ length: 49 }, (_, i) => way(i * 7.5, 1));
  draw(`${name}_rim`, `${closed(rim.map(([p, q]) => [u + p * r, v + q * r * 0.92]))} ${closed(rim.map(([p, q]) => [u + p * r * 0.78, v + q * r * 0.72]).reverse())}`, { fill: falling(['#b98850', '#8a5c30', '#553517'], v - r, v + r, 0.1), effects: MID });
  draw(`${name}_iron`, ring(1), { pen: ['#4a4540', 5], effects: TINY });
  oval(`${name}_hub`, u, v, r * 0.23, r * 0.22, { fill: falling(['#a9a299', '#57524b'], v - r * 0.2, v + r * 0.2), effects: MID });
  oval(`${name}_pin`, u, v, r * 0.09, r * 0.085, { fill: '#3d3934', effects: TINY });
};
draw('shaft', tube([see(-130, -52, 74), see(-196, -52, 48), see(-256, -52, 6)], 15), { fill: falling(['#a87844', '#5d3c1c'], 260, 350, 0.1), effects: MID });
beam('back', [-140, 186], [-84, -72], [64, 128], [['#b3824c', '#8f6234'], ['#5c3c1e', '#3a2410']]);
draw('inside', closed([see(-132, -72, 74), see(178, -72, 74), see(178, 72, 74), see(-132, 72, 74)]), { fill: '#2c1b0d', effects: { inner: [16, 0.7] } });
for (const x of [-140, 174]) beam('end', [x, x + 12], [-84, 84], [64, 128], [['#b98850', '#9a6c3b'], ['#8f6234', '#5d3c1c']]);
draw('straw_mound', dome(22, 0, 100, 146, 104, { deep: 0.46, rough: 0.035 }), { fill: STRAW(190, 340), effects: { bevel: [20, 16, 0.6], inner: [26, 0.5], outer: [14, 0.1, 0.6] } });
pumpkin('top_pumpkin', 80, -14, 40, { z: 166, turn: 5, colors: LIGHT });
pumpkin('top_pumpkin', -22, 4, 52, { z: 156, turn: 14 });
pumpkin('top_pumpkin', 116, 36, 31, { z: 124, turn: 20, colors: PALE });
for (const z of [64, 97]) beam('top_side', [-142, 188], [74, 86], [z, z + 30], [['#c3935a', '#a97844'], ['#b3824c', '#7c5229']]);
for (const x of [-142, 16, 172]) beam('top_post', [x, x + 16], [86, 91], [60, 130], [['#cf9f66', '#b98850'], ['#c3935a', '#855a2e']]);
draw('top_shaft', tube([see(-132, 78, 74), see(-192, 74, 48), see(-250, 66, 6)], 17), { fill: falling(['#c3935a', '#6c4620'], 320, 410, 0.1), effects: MID });
wheel('top_wheel', 24, 100, 62);
exportScenery('farm_large');
}

if (!ONLY.length || ONLY.includes('small')) {
sheetOf(4 * SIDE, 4 * SIDE);

// One big pumpkin.
stand(3, 0, 126, 196);
pumpkinLeaf(-78, -44, 32, 1);
pumpkinLeaf(82, -50, 30, 3);
pumpkin('pumpkin', 0, 0, 84, { turn: 10 });
pumpkinLeaf(74, 62, 29, 2);

// A bale of straw.
stand(3, 1, 122, 194);
draw('straw_bale_top', closed([see(-92, -56, 78), see(92, -56, 78), see(95, 50, 78), see(-95, 50, 78)]), { fill: falling(['#dadada', '#f2f2f2'], 96, 154), effects: { bevel: [6, 4, 0.5], inner: [10, 0.35], outer: [12, 0, 0.5] } });
draw('straw_bale_front', closed([see(-95, 50, 78), see(95, 50, 78), see(94, 52, 0), see(-94, 52, 0)]), { fill: falling(['#a8a8a8', '#8a8a8a', '#5c5c5c'], 154, 222), effects: { bevel: [6, 4, 0.5], inner: [14, 0.45], outer: [8, 0, 0.5] } });
for (const x of [-46, 46]) {
  draw('top_twine', tube([see(x * 0.98, -57, 79), see(x, 0, 80), see(x * 1.02, 51, 79)], 6), { fill: '#a06a36', effects: SMALL });
  draw('top_twine', tube([see(x * 1.02, 51, 79), see(x * 1.02, 54, 40), see(x, 52, 1)], 6), { fill: '#7d4f24', effects: SMALL });
}

// Two small pumpkins, one of them pale.
stand(2, 2, 126, 184);
pumpkinLeaf(48, -66, 31, 2);
pumpkin('pumpkin', -44, -12, 54, { turn: 6, colors: LIGHT });
pumpkin('pumpkin', 52, 34, 43, { turn: 16, colors: PALE });
pumpkinLeaf(-34, 72, 27, 4);

// A crate of corn.
stand(3, 2, 122, 200);
beam('crate_back', [-88, 88], [-56, -46], [0, 62], [['#a87844', '#8a5c30'], ['#5c3c1e', '#3a2410']]);
draw('crate_inside', closed([see(-84, -46, 46), see(84, -46, 46), see(84, 50, 46), see(-84, 50, 46)]), { fill: '#24160a', effects: { inner: [14, 0.7] } });
for (const x of [-88, 78]) beam('crate_side', [x, x + 10], [-56, 56], [0, 62], [['#b3824c', '#a27040'], ['#8f6234', '#6c4620']]);
for (const [x, y, long, turn] of [[-52, -24, 102, -102], [0, -28, 112, -88], [50, -24, 100, -76], [-66, 16, 96, -112], [-24, 20, 104, -95], [22, 20, 100, -83], [62, 16, 94, -66]]) { const [u, v] = see(x, y, 26); corn(u, v, long, 31, turn); }
for (const z of [0, 22, 44]) beam('crate_board', [-88, 88], [50, 58], [z, z + 19], [['#b98850', '#a97844'], ['#a87844', '#7c5229']]);
for (const x of [-88, 72]) beam('crate_post', [x, x + 16], [58, 62], [0, 64], [['#c3935a', '#b3824c'], ['#b98850', '#855a2e']]);

// Two open sacks of grain.
stand(0, 3, 124, 196);
for (const [x, y, k] of [[-36, -30, 1.06], [42, 34, 0.94]]) {
  const at = (r, z) => [r * k, z * k];
  const [, v] = see(x, y, 0);
  draw('sack', turned(x, y, [at(48, 0), at(58, 16), at(57, 42), at(42, 78)], [6, 0.02, k * 5]), { fill: rounded(['#dcb982', '#b48c58', '#6a4826'], x, 58 * k, 0.13), effects: BIG });
  draw('sack_folds', [-62, -24, 20, 60].map((a) => { const p = Math.sin(a * Math.PI / 180), q = Math.cos(a * Math.PI / 180); return line([see(x + p * 42 * k, y + q * 42 * k, 74 * k), see(x + p * 50 * k, y + q * 50 * k, 56 * k), see(x + p * 53 * k, y + q * 53 * k, 34 * k)]); }).join(' '), { pen: [clear('#5b3c1c', 110), 2.4] });
  draw('sack_rim', turned(x, y, [at(44, 72), at(50, 82), at(47, 92)], [9, 0.03, k * 3]), { fill: rounded(['#ecd09e', '#c9a468', '#8a6534'], x, 50 * k, 0.11), effects: MID });
  draw('sack_hole', disc(x, y, 92 * k, 38 * k, { wave: [9, 0.02, 0] }), { fill: '#8a5f18', effects: { inner: [10, 0.75] } });
  const grains = Array.from({ length: 46 }, (_, i) => { const [p, q] = way(i * 137.5, 33 * k * Math.sqrt((i + 0.5) / 46)); const [m, n] = see(x + p, y + q, 92 * k + 9 * (1 - (i + 0.5) / 46)); return [n, blob(m, n, 4.6, 3, i * 77)]; }).sort((a, b) => a[0] - b[0]).map((g) => g[1]);
  draw('sack_grain', grains.join(' '), { fill: falling(['#f6d070', '#d39f34'], v - 100 * k, v - 56 * k), effects: TINY });
}

// Sunflowers.
stand(1, 3, 128, 226);
const suns = [[14, -158, 46, 0], [-58, -104, 42, 9], [64, -82, 40, 4]];
for (const [x, y] of suns) draw('sun_stem', tube([[128 + x * 0.25, 226], [128 + x * 0.85, 226 + y * 0.45], [128 + x, 226 + y]], 10, 7), { fill: blend(['#86b558', '#3f7434'], 128 + x - 8, 0, 128 + x + 8, 0), effects: SMALL });
leaves([[122, 196, 58, 36, -158], [134, 192, 56, 36, -24], [126, 210, 54, 32, 168], [130, 210, 56, 32, 12], [138, 138, 44, 28, -8]], ['#7cb04c', '#36692c'], '#c4de9a');
for (const [x, y, r, turn] of suns) {
  const u = 128 + x, v = 226 + y, petals = (shift, far, long, wide) => around(15, turn + shift).map((a) => { const [p, q] = way(a, r * far), flat = Math.hypot(Math.cos(a * Math.PI / 180), 0.84 * Math.sin(a * Math.PI / 180)); return leaf(u + p, v + q * 0.84, r * long * flat, r * wide, Math.atan2(q * 0.84, p) * 180 / Math.PI); }).join(' ');
  draw('sun_back', petals(12, 0.36, 0.66, 0.3), { fill: falling(['#e9a82b', '#a8660f'], v - r, v + r), effects: SMALL });
  draw('sun_front', petals(0, 0.34, 0.56, 0.27), { fill: falling(['#ffd84a', '#dd9a1c'], v - r, v + r), effects: SMALL });
  oval('sun_heart', u, v, r * 0.45, r * 0.39, { fill: falling(['#6b4522', '#2e1a0b'], v - r * 0.4, v + r * 0.4, 0.12), effects: MID });
  draw('sun_seeds', Array.from({ length: 40 }, (_, i) => { const [p, q] = way(i * 137.5, r * 0.4 * Math.sqrt((i + 0.5) / 40)); return blob(u + p, v + q * 0.84, r * 0.03, r * 0.022, i * 137.5); }).join(' '), { fill: '#a8763a', effects: TINY });
}

// Corn in a little heap.
stand(2, 3, 128, 140);
corn(36, 112, 158, 34, 9);
corn(222, 142, 156, 33, 171);
corn(44, 180, 146, 32, -6);

// The band of the sheaf, and the stalks it holds together.
stand(3, 3, 128, 200);
draw('top_sheaf_band', tube([[92, 176], [128, 186], [164, 176]], 15), { fill: '#9c6430', effects: MID });
draw('top_sheaf_knot', `${blob(128, 184, 11, 9)} ${leaf(128, 184, 34, 11, 60)} ${leaf(128, 184, 32, 11, 118)}`, { fill: '#b27a3e', effects: SMALL });
exportScenery('farm_small');
}
