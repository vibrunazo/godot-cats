// template: cat01
// uses: panel
// uses: scenery
// What stands in the back garden of the cheese shop, level 1. tools/ground/scenery.json says which cells each thing has.
canvas(4 * SIDE, 4 * SIDE);

function daisy(x, y, r, turn) {
  draw('daisy', around(11, turn).map((a) => { const [u, v] = way(a, r * 0.62); return blob(x + u, y + v, r * 0.42, r * 0.17, a); }).join(' '), { fill: '#f0f1e6', effects: SMALL });
  oval('daisy_heart', x, y, r * 0.28, r * 0.28, { fill: '#e3ad2c', effects: TINY });
}
function leaves(list, color, rib) {
  for (const [x, y, long, wide, turn] of list) {
    draw('leaf', leaf(x, y, long, wide, turn), { fill: color, effects: SMALL });
    const [u, v] = way(turn, long * 0.86);
    draw('leaf_rib', line([[x, y], [x + u, y + v]]), { pen: [clear(rib, 150), 1.8] });
  }
}

/** A ball of `count` small blossoms in two colors. */
function ball(name, x, y, r, count, shadow, low, high) {
  oval(name, x, y, r * 0.92, r * 0.9, { fill: shadow, effects: MID });
  const size = r * 0.65 / Math.sqrt(count);
  const blossom = (i) => {
    const a = i * 137.5, [u, v] = way(a, r * 0.93 * Math.sqrt((i + 0.5) / count));
    return around(4, a).map((b) => { const [p, q] = way(b, size * 0.92); return blob(x + u + p, y + v + q, size, size * 0.83, b); }).join(' ');
  };
  for (const [odd, color] of [[1, low], [0, high]]) draw(`${name}_blossoms`, Array.from({ length: count }, (_, i) => i).filter((i) => i % 2 === odd).map(blossom).join(' '), { fill: color, effects: TINY });
}

// A raised bed with three cabbages.
cellAt(0, 0);
draw('bed_earth', box(40, 46, 472, 210, 6), { fill: '#4a3020', effects: { inner: [22, 0.75] } });
draw('bed_clods', Array.from({ length: 70 }, () => blob(between(56, 456), between(62, 196), between(3, 7), between(2.5, 5), between(0, 180))).join(' '), { fill: '#5d3f2a', effects: TINY });
boards('bed', [[256, 40, 456, 24, 0, '#a87844'], [256, 216, 456, 24, 0, '#996a39'], [40, 128, 190, 24, 90, '#a27040'], [472, 128, 190, 24, 90, '#916232']]);
for (const [x, y, r, turn] of [[120, 130, 64, 10], [256, 126, 68, 40], [392, 131, 62, 75]]) {
  [[6, 0.52, 0.5, '#3c7a3e', '#8fbf7c'], [5, 0.33, 0.43, '#5d9f4f', '#b4d99a'], [4, 0.17, 0.32, '#86bd62', '#d2e9b0']].forEach(([count, far, size, color, rib], ring) => {
    const turns = around(count, turn + ring * 31);
    for (const a of turns) {
      const [u, v] = way(a, r * far);
      draw('cabbage_leaf', ruffle(x + u, y + v, r * size, r * size * 1.08, a, 9, 0.05, a), { fill: color, effects: ring ? SMALL : MID });
      const [p, q] = way(a, r * (far + size * 0.8)), [s, t] = way(a + 17, r * (far + size * 0.55)), [m, n] = way(a - 17, r * (far + size * 0.55)), [b, c] = way(a, r * far * 0.8);
      draw('cabbage_rib', `${line([[x, y], [x + p, y + q]])} ${line([[x + b, y + c], [x + s, y + t]])} ${line([[x + b, y + c], [x + m, y + n]])}`, { pen: [clear(rib, 170), 2] });
    }
  });
  draw('cabbage_heart', ruffle(x, y, r * 0.24, r * 0.22, turn, 3, 0.08), { fill: '#b9db8f', effects: SMALL });
}

// A pond of two by two cells with lilies and a goldfish.
cellAt(2, 0);
draw('pond_earth', ruffle(256, 256, 214, 196, 0, 3, 0.035, 1), { fill: '#54493a', effects: { outer: [16, 0, 0.6] } });
draw('pond_water', ruffle(256, 256, 190, 172, 0, 3, 0.035, 1), { fill: falling(['#4b9fb0', '#2f7c98', '#1d5674'], 84, 430), effects: { inner: [34, 0.7] } });
draw('pond_ripples', [[190, 210, 52, 14], [318, 330, 60, 16], [300, 170, 40, 10], [180, 352, 34, 9]].map(([x, y, rx, ry]) => blob(x, y, rx, ry, -4)).join(' '), { pen: [clear('#bfe6ec', 70), 2.5] });
draw('fish_tail', `${leaf(286, 282, 30, 22, 158)} ${leaf(286, 282, 30, 22, 196)}`, { fill: '#d96b2a' });
draw('fish', blob(310, 284, 32, 13, 6), { fill: '#ef8434', effects: { bevel: [5, 4, 0.6], inner: [4, 0.4], outer: [14, 0, 0.35] } });
for (let i = 0; i < 24; i++) {
  const a = i * 15 + between(-2, 2), wave = 1 + 0.035 * Math.sin(3 * a * Math.PI / 180 + 1), u = Math.cos(a * Math.PI / 180) * 203 * wave, v = Math.sin(a * Math.PI / 180) * 185 * wave;
  draw('pond_stone', stone(256 + u, 256 + v, between(24, 31), between(18, 23), a + 90), { fill: pick(['#a19d90', '#8f8d84', '#b0a896', '#98907f']), effects: MID });
}
for (const [x, y, r, turn] of [[168, 262, 42, 30], [226, 318, 34, 200], [196, 186, 28, 110], [356, 214, 38, 300], [330, 372, 26, 60]]) {
  const rim = Array.from({ length: 40 }, (_, i) => way(turn + 16 + i * 328 / 39, r));
  draw('lily_pad', `${line([[x, y], ...rim.map(([u, v]) => [x + u, y + v])])} Z`, { fill: '#4f9a4c', effects: { bevel: [5, 4, 0.55], inner: [4, 0.45], outer: [9, 0, 0.55] } });
  draw('lily_ribs', around(7, turn + 40).map((a) => { const [u, v] = way(a * 0.86 + turn * 0.14 + 20, r * 0.82); return line([[x, y], [x + u, y + v]]); }).join(' '), { pen: [clear('#a4d488', 120), 1.6] });
}
draw('lily_back', around(8, 10).map((a) => leaf(352, 212, 32, 17, a)).join(' '), { fill: '#eab7cb', effects: SMALL });
draw('lily_front', around(6, 30).map((a) => leaf(352, 212, 22, 14, a)).join(' '), { fill: '#f8e1ea', effects: SMALL });
oval('lily_heart', 352, 212, 6, 6, { fill: '#edbf3a', effects: TINY });

// Geraniums in a clay pot.
cellAt(0, 1);
oval('pot', 128, 128, 68, 68, { fill: falling(['#d9804c', '#bf6236', '#94421f'], 60, 196), effects: BIG });
oval('pot_earth', 128, 128, 54, 54, { fill: '#38251a', effects: { inner: [14, 0.8] } });
for (const [i, a] of around(9, 12).entries()) { const [u, v] = way(a, i % 3 ? 42 : 30); draw('pot_leaf', ruffle(128 + u, 128 + v, 25, 23, a, 7, 0.07), { fill: pick(['#4c9145', '#3f8040', '#5ba04c']), effects: SMALL }); }
for (const [x, y, r] of [[102, 100, 25], [152, 98, 22], [164, 146, 24], [116, 156, 24]]) ball('geranium', x, y, r, 15, '#8c1a20', '#cf3434', '#ee5a4e');

// A watering can.
cellAt(1, 1);
draw('can_handle', tube([[86, 104], [46, 98], [30, 132], [46, 168], [88, 164]], 13), { fill: '#3f8d86', effects: MID });
draw('can_spout', tube([[146, 130], [184, 118], [214, 98]], 24, 15), { fill: '#4a9a92', effects: MID });
draw('can_rose', blob(221, 92, 12, 21, -34), { fill: '#68b5ac', effects: MID });
oval('can', 112, 134, 54, 54, { fill: falling(['#74c1b6', '#4b9d94', '#2c6d69'], 80, 190), effects: BIG });
oval('can_hole', 112, 134, 41, 41, { fill: '#1d4c4c', effects: { inner: [12, 0.8] } });
oval('can_water', 114, 137, 33, 33, { fill: '#4f9fb8', effects: { inner: [8, 0.5] } });
draw('can_glint', `${line([[98, 124], [108, 118], [120, 117]])} ${line([[116, 150], [126, 148]])}`, { pen: [clear('#e6fbff', 150), 3] });
draw('can_lid', 'M58 134 C58 104 82 80 112 80 C118 80 124 81 130 83 C112 98 104 140 128 186 C86 196 58 168 58 134 Z', { fill: falling(['#7cc9be', '#56a89e', '#347a75'], 80, 190), effects: MID });

// Toadstools.
cellAt(0, 2);
for (const [x, y, r] of [[152, 98, 27], [96, 118, 40], [150, 160, 33], [92, 176, 18]]) {
  oval('toadstool', x, y, r, r * 0.95, { fill: falling(['#e0483a', '#c42e28', '#8f1b1d'], y - r, y + r), effects: { bevel: [r * 0.3, r * 0.25, 0.6], inner: [r * 0.3, 0.5], outer: [13, 0, 0.6] } });
  const dots = [[0, -0.08, 0.17]];
  for (const a of around(5, x)) dots.push([...way(a, 0.55), between(0.1, 0.16)]);
  for (const a of around(7, y)) dots.push([...way(a + 9, 0.84), 0.07]);
  draw('toadstool_dots', dots.map(([u, v, s]) => blob(x + u * r, y + v * r * 0.95, s * r, s * r * 0.9)).join(' '), { fill: '#f6efe2', effects: TINY });
}

// The stump of an old tree.
cellAt(1, 2);
draw('stump_roots', around(6, 14).map((a) => { const [u, v] = way(a, 56); return blob(128 + u, 128 + v, 30, 17, a); }).join(' '), { fill: '#5f4128', effects: MID });
draw('stump_bark', ruffle(128, 128, 68, 64, 8, 11, 0.03), { fill: falling(['#87603a', '#6b4828', '#472d17'], 62, 192), effects: BIG });
draw('stump_cut', ruffle(127, 126, 54, 50, 8, 5, 0.03), { fill: falling(['#e2bb7e', '#cfa263', '#b08247'], 76, 178), effects: { bevel: [3, 2, 0.5], inner: [7, 0.45] } });
draw('stump_rings', [45, 36, 27.5, 19, 11, 5].map((r, i) => ruffle(125 - i * 0.8, 124 - i * 0.6, r, r * 0.93, 8 + i * 20, 5, 0.03)).join(' '), { pen: [clear('#8d602c', 170), 2.2] });
draw('stump_cracks', `${leaf(122, 122, 50, 5, 24)} ${leaf(122, 122, 42, 4, 148)} ${leaf(122, 122, 36, 4, 262)}`, { fill: clear('#5f3c19', 200) });
draw('stump_moss', [[74, 92, 15], [66, 112, 12], [88, 76, 11], [78, 104, 9], [172, 176, 13], [186, 162, 9]].map(([x, y, r]) => ruffle(x, y, r, r * 0.85, x, 6, 0.1)).join(' '), { fill: '#6b9a3e', effects: SMALL });

// Stepping stones.
cellAt(2, 2);
for (const [x, y, rx, ry, turn, color] of [[76, 78, 46, 34, -12, '#a39d8d'], [176, 98, 42, 33, 20, '#918d82'], [92, 176, 47, 35, 8, '#99927f'], [190, 188, 38, 30, -25, '#aaa392']])
  draw('step', stone(x, y, rx, ry, turn), { fill: color, effects: { bevel: [6, 4, 0.6], inner: [7, 0.5], outer: [10, 0, 0.55] } });

// Pansies.
cellAt(3, 2);
leaves(Array.from({ length: 12 }, (_, i) => { const a = i * 30 + between(-8, 8), [u, v] = way(a, 30); return [128 + u, 128 + v, between(50, 66), 30, a]; }), '#4a8f42', '#a9d48c');
for (const [x, y, turn, back, front] of [[84, 88, -10, '#5b3a9e', '#8257c4'], [140, 74, 8, '#d9a021', '#f2c83c'], [186, 112, 20, '#5b3a9e', '#7d52c0'], [172, 170, -5, '#8c2347', '#c03f68'], [112, 182, 12, '#5b3a9e', '#8a60cb'], [68, 146, -20, '#d9a021', '#f0c33a'], [126, 126, 5, '#e6e2f2', '#f7f4fb']]) {
  const p = (list) => list.map(([a, far, rx, ry]) => { const [u, v] = way(a + turn, far); return blob(x + u, y + v, rx, ry, a + turn + 90); }).join(' ');
  draw('pansy_back', p([[-125, 15, 15, 13], [-55, 15, 15, 13]]), { fill: back, effects: SMALL });
  draw('pansy_front', p([[175, 13, 14, 12], [5, 13, 14, 12], [90, 13, 17, 13]]), { fill: front, effects: SMALL });
  draw('pansy_face', p([[168, 7, 4, 7], [12, 7, 4, 7], [90, 8, 7, 7]]), { fill: '#2b1638' });
  draw('pansy_heart', blob(x, y, 4, 3.4), { fill: '#f5cf45', effects: TINY });
}

// A hydrangea.
cellAt(0, 3);
leaves(Array.from({ length: 13 }, (_, i) => { const a = i * 27.7, [u, v] = way(a, 34); return [128 + u, 128 + v, between(56, 68), 42, a]; }), '#3f7f45', '#9ccb8e');
for (const [x, y, r, low, high] of [[96, 98, 41, '#5b78c9', '#8fb0ee'], [164, 104, 38, '#7764c2', '#b3a0ea'], [126, 164, 43, '#5f86d2', '#9cc2f4']]) ball('hydrangea', x, y, r, 34, '#3c4f93', low, high);

// Daisies.
cellAt(2, 3);
leaves(Array.from({ length: 9 }, (_, i) => { const a = i * 40 + 12, [u, v] = way(a, 24); return [128 + u, 128 + v, between(48, 62), 22, a]; }), '#4f9544', '#acd78e');
for (const [x, y, r, turn] of [[90, 86, 30, 0], [162, 82, 25, 14], [184, 144, 29, 6], [126, 136, 32, 20], [74, 158, 24, 9], [138, 196, 26, 3]]) daisy(x, y, r, turn);

// A bird bath.
cellAt(3, 3);
oval('bath', 128, 128, 76, 74, { fill: falling(['#c5bfb0', '#a29c8e', '#767166'], 54, 202), effects: BIG });
oval('bath_step', 128, 128, 60, 58, { fill: falling(['#87826f', '#a49e8f', '#bdb7a8'], 70, 186), effects: { inner: [10, 0.65] } });
oval('bath_water', 128, 130, 51, 49, { fill: falling(['#7cc0cf', '#4d9db6', '#357d9c'], 80, 180), effects: { inner: [12, 0.6] } });
draw('bath_ripples', [[118, 122, 24, 20], [118, 122, 13, 10.5]].map(([x, y, rx, ry]) => blob(x, y, rx, ry)).join(' '), { pen: [clear('#e4f8fb', 110), 2.4] });
draw('bath_leaf', leaf(138, 146, 26, 14, 20), { fill: '#d9a53a', effects: SMALL });
draw('bath_feather', leaf(150, 108, 24, 9, -50), { fill: '#eef0f2', effects: SMALL });
exportScenery('garden');
