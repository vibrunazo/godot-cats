// template: scratchtower
// uses: panel
// uses: scenery
// What stands in the back garden of the cheese shop, level 1. tools/ground/scenery.json says which cells each thing has. The tall
// grass comes from tools/ground/scenery.py.
// Affinity's connection waits a minute, so draw it with `--only large` and `--only small`, one after the other.
const LEAF = ['#63ab55', '#2f6a35'];

/** A ball of `count` small blossoms in two colors. */
function ball(name, x, y, r, count, shadow, low, high) {
  oval(name, x, y, r * 0.94, r * 0.9, { fill: falling(shadow, y - r, y + r), effects: MID });
  const size = r * 0.65 / Math.sqrt(count);
  const blossom = (i) => {
    const a = i * 137.5, [u, v] = way(a, r * 0.9 * Math.sqrt((i + 0.5) / count));
    return around(4, a).map((b) => { const [p, q] = way(b, size * 0.92); return blob(x + u + p, y + v * 0.95 + q * 0.85, size, size * 0.75, b); }).join(' ');
  };
  for (const [odd, color] of [[1, low], [0, high]]) draw(`${name}_blossoms`, Array.from({ length: count }, (_, i) => i).filter((i) => i % 2 === odd).map(blossom).join(' '), { fill: falling(color, y - r, y + r, 0.04), effects: TINY });
}

function cabbage(x, y, z, r, turn) {
  [[8, 0.64, 0.46, 0.04, ['#4c8f4a', '#22522a'], '#9cc98a'], [7, 0.44, 0.38, 0.2, ['#72b35f', '#3f7f3f'], '#bfe0a6'], [5, 0.26, 0.33, 0.36, ['#9fd07a', '#63a050'], '#dcefbd']].forEach(([count, far, size, lift, color, rib], ring) => {
    for (const a of around(count, turn + ring * 25).sort((p, q) => Math.sin(p * Math.PI / 180) - Math.sin(q * Math.PI / 180))) {
      const [p, q] = way(a, far * r), [u, v] = see(x + p, y + q, z + lift * r), [m, n] = see(x + p * 0.3, y + q * 0.3, z + (lift + 0.1) * r), [e, f] = see(x + p * 1.6, y + q * 1.6, z + lift * r);
      draw('cabbage_leaf', ruffle(u, v, r * size, r * size * 0.82, a * 0.4, 9, 0.05, a), { fill: falling(color, v - r * size, v + r * size), effects: ring ? SMALL : MID });
      draw('cabbage_rib', line([[m, n], [e, f]]), { pen: [clear(rib, 120), 2] });
    }
  });
  const [u, v] = see(x, y, z + r * 0.56);
  draw('cabbage_heart', ruffle(u, v, r * 0.34, r * 0.28, turn, 3, 0.05), { fill: falling(['#d3ecab', '#8fc26c'], v - r * 0.28, v + r * 0.28), effects: MID });
  draw('cabbage_folds', [-0.5, 0.1, 0.6].map((t) => line([[u + t * r * 0.1, v - r * 0.2], [u + t * r * 0.34, v], [u + t * r * 0.2, v + r * 0.2]])).join(' '), { pen: [clear('#6d9a50', 130), 1.8] });
}

if (!ONLY.length || ONLY.includes('large')) {
sheetOf(4 * SIDE, 4 * SIDE);

// A raised bed with three cabbages.
stand(0, 0, 256, 156);
beam('bed_back', [-216, 216], [-104, -90], [0, 38], [['#b3824c', '#9a6c3b'], ['#5c3c1e', '#3d2712']]);
for (const x of [-216, 202]) beam('bed_side', [x, x + 14], [-104, 100], [0, 38], [['#a97a45', '#8f6234'], ['#8f6234', '#5d3c1c']]);
draw('bed_earth', closed([see(-202, -90, 24), see(202, -90, 24), see(202, 92, 24), see(-202, 92, 24)]), { fill: falling(['#3a2518', '#5b3d28'], 90, 180, 0.12), effects: { inner: [18, 0.7] } });
draw('bed_clods', Array.from({ length: 60 }, () => { const [u, v] = see(between(-192, 192), between(-78, 84), 26); return blob(u, v, between(3, 6.5), between(2, 4), between(-20, 20)); }).join(' '), { fill: '#6b4930', effects: TINY });
for (const [x, turn] of [[-134, 10], [0, 35], [134, 64]]) cabbage(x, 4, 22, 64, turn);
beam('bed_front', [-218, 218], [92, 106], [0, 38], [['#c3935a', '#a97a45'], ['#a87844', '#6c4620']]);

// A pond of two cells with reeds, lilies and two goldfish.
stand(2, 0, 256, 136);
const pool = { deep: 0.86, wave: [3, 0.03, 1] };
draw('pond_earth', disc(0, 0, 0, 204, pool), { fill: falling(['#5d4a34', '#3a2c1d'], 46, 226, 0.1), effects: { outer: [12, 0.2, 0.5] } });
draw('pond_water', disc(0, 4, -4, 190, pool), { fill: falling(['#1d5674', '#2f7f9c', '#56acbd'], 52, 222, 0.03), effects: { inner: [30, 0.75] } });
draw('pond_ripples', [[-96, 50, 30], [70, 72, 36], [10, -70, 26]].map(([x, y, r]) => disc(x, y, -4, r)).join(' '), { pen: [clear('#d5f1f4', 80), 2.2] });
for (const [x, y, long, color, turn] of [[28, 26, 30, ['#f7a04e', '#d9601f'], 6], [-26, 82, 22, ['#fbe6cf', '#e8914e'], -8]]) {
  const [u, v] = see(x, y, -6);
  draw('fish_tail', `${leaf(u - long * 0.8, v, long * 0.8, long * 0.5, 160 + turn)} ${leaf(u - long * 0.8, v, long * 0.8, long * 0.5, 205 + turn)}`, { fill: color[1] });
  draw('fish', blob(u, v, long, long * 0.34, turn), { fill: falling(color, v - 9, v + 9, 0.02), effects: { bevel: [3, 2, 0.5], inner: [5, 0.4] } });
}
const rocks = Array.from({ length: 26 }, (_, i) => i * 360 / 26 + between(-2, 2)).map((a) => { const t = a * Math.PI / 180, r = 203 * (1 + 0.03 * Math.sin(3 * t + 1)); return [Math.cos(t) * r, Math.sin(t) * r * 0.86]; }).sort((a, b) => a[1] - b[1]);
const shore = (list) => { for (const [x, y] of list) rock('pond_stone', x, y, between(25, 31), between(22, 27), between(13, 20), pick([['#c0baa9', '#6f6a5d'], ['#aaa79d', '#5f5d57'], ['#cbbfa6', '#786e5a'], ['#b0a794', '#655f52']])); };
shore(rocks.filter(([, y]) => y < 20));
for (const [x, y, high, lean, head] of [[-150, -66, 92, -10, 1], [-132, -58, 112, 5, 1], [-112, -66, 84, 12, 1], [-160, -44, 66, -18, 0], [-120, -44, 62, 20, 0], [-142, -40, 74, 0, 0]]) {
  const a = see(x, y, -6), b = see(x + lean * 0.4, y, high * 0.6), c = see(x + lean, y, high);
  if (head) {
    draw('reed', tube([a, b, c], 4, 3), { fill: '#5f8a3a', effects: TINY });
    const d = see(x + lean * 0.75, y, high * 0.78);
    draw('reed_head', tube([d, [(c[0] + d[0]) / 2, (c[1] + d[1]) / 2], c], 11, 9), { fill: blend(['#8a5a30', '#4d2e15'], d[0] - 6, 0, d[0] + 8, 0, 0.1), effects: SMALL });
  } else draw('reed_leaf', leaf(a[0], a[1], high, 11, -90 + lean), { fill: blend(['#3f7434', '#86b558'], a[0], a[1], a[0], a[1] - high), effects: SMALL });
}
for (const [x, y, r, turn] of [[-108, 14, 40, 20], [-52, 48, 32, 200], [108, -22, 38, 290], [66, 92, 27, 70], [-64, -58, 26, 120]]) {
  draw('lily_pad', closed([see(x, y, -3), ...circle(x, y, -3, r, { from: turn + 18, to: turn + 342, count: 36 })]), { fill: falling(['#6fb55b', '#35773a'], see(0, y - r, 0)[1], see(0, y + r, 0)[1]), effects: { bevel: [2.5, 1, 0.5], inner: [6, 0.4], outer: [7, 0.2, 0.55] } });
  draw('lily_ribs', around(7, turn + 40).map((a) => { const [p, q] = way(a * 0.86 + turn * 0.14 + 20, r * 0.8); return line([see(x, y, -3), see(x + p, y + q, -3)]); }).join(' '), { pen: [clear('#b7dd97', 110), 1.5] });
}
{
  const [u, v] = see(106, -22, 2);
  draw('lotus_back', [-150, -122, -90, -58, -30].map((a) => leaf(u, v, 33, 17, a)).join(' '), { fill: falling(['#f6c6d8', '#d184a4'], v - 32, v + 4), effects: SMALL });
  draw('lotus_heart', blob(u, v - 7, 8, 6), { fill: '#eec044', effects: TINY });
  draw('lotus_front', [-168, -132, -100, -74, -46, -12].map((a) => leaf(u, v + 3, a < -140 || a > -40 ? 29 : 20, 15, a)).join(' '), { fill: falling(['#fdeaf1', '#eeb0c6'], v - 22, v + 6), effects: SMALL });
}
shore(rocks.filter(([, y]) => y >= 20));
exportScenery('garden_large');
}

if (!ONLY.length || ONLY.includes('small')) {
sheetOf(4 * SIDE, 4 * SIDE);

// Geraniums in a clay pot.
stand(0, 1, 128, 212);
draw('pot', turned(0, 0, [[38, 0], [52, 60]]), { fill: rounded(['#e08a55', '#bd6137', '#7c3518'], 0, 52, 0.08), effects: BIG });
draw('pot_rim', turned(0, 0, [[58, 56], [60, 76]]), { fill: rounded(['#ea9a66', '#c96c40', '#8a3f1f'], 0, 60, 0.08), effects: MID });
draw('pot_earth', disc(0, 0, 76, 51), { fill: '#2c1b12', effects: { inner: [12, 0.8] } });
for (const [x, y, r] of [[-26, -42, 25], [26, -46, 25], [-50, -18, 24], [50, -20, 24], [0, -26, 26], [-34, 2, 23], [34, 2, 23], [0, 10, 24]]) { const [u, v] = see(0, 0, 78); draw('pot_leaf', ruffle(u + x, v + y, r, r * 0.78, x, 7, 0.07), { fill: falling(LEAF, v + y - r, v + y + r), effects: SMALL }); }
for (const [x, y, r] of [[-30, -58, 24], [26, -66, 25], [-4, -36, 25], [44, -32, 22], [-46, -24, 21]]) { const [u, v] = see(0, 0, 78); ball('geranium', u + x, v + y, r, 15, ['#a3202a', '#5c0e16'], ['#dd4038', '#a81f26'], ['#f5705c', '#cf3434']); }

// A watering can.
stand(1, 1, 112, 210);
draw('can_handle', tube([see(-42, 0, 64), see(-84, 0, 62), see(-90, 0, 34), see(-46, 0, 14)], 12), { fill: blend(['#5fb0a5', '#2c6d69'], 20, 0, 70, 0), effects: MID });
draw('can_spout', tube([see(36, 6, 16), see(72, 4, 48), see(100, 0, 92)], 25, 14), { fill: falling(['#74c1b6', '#2f7671'], 120, 210), effects: MID });
draw('can', turned(0, 0, [[49, 0], [50, 8], [47, 68]]), { fill: rounded(['#8ed4c9', '#4fa59b', '#1f5755'], 0, 50, 0.05), effects: BIG });
draw('can_bands', [10, 60].map((z) => line(circle(0, 0, z, z < 20 ? 50 : 47.5, { from: 0, to: 180 }))).join(' '), { pen: [clear('#1b4c4b', 130), 3] });
draw('can_rim', disc(0, 0, 68, 48), { fill: '#7cc9be', effects: SMALL });
draw('can_hole', disc(0, 0, 68, 42), { fill: '#123838', effects: { inner: [10, 0.8] } });
draw('can_water', disc(4, 6, 58, 32), { fill: falling(['#2f7c98', '#7cc0cf'], 138, 176, 0.02) });
draw('can_lid', closed([...circle(0, 0, 69, 47, { from: 80, to: 280 }), see(-4, -20, 69), see(-8, 10, 69)]), { fill: blend(['#8ed4c9', '#4fa59b'], 66, 0, 116, 0, 0.05), effects: SMALL });
draw('can_arch', tube([see(-40, 0, 66), see(-28, 0, 102), see(4, 0, 112), see(32, 0, 100), see(42, 0, 66)], 10), { fill: falling(['#8ed4c9', '#3f8d86'], 110, 156), effects: MID });
{ const [u, v] = see(104, 0, 97); draw('can_rose', blob(u, v, 11, 22, 62), { fill: blend(['#a5e0d6', '#4fa59b'], u - 12, v - 14, u + 14, v + 10), effects: MID }); draw('can_holes', [[-9, -4], [0, -6], [9, -2], [-4, 2], [5, 4]].map(([p, q]) => blob(u + p, v + q, 2, 1.5)).join(' '), { fill: '#1d4c4c' }); }

// Toadstools.
stand(2, 1, 124, 196);
for (const [x, y, r, high] of [[38, -40, 33, 46], [-34, -14, 47, 60], [44, 30, 36, 36], [-28, 52, 21, 20]]) {
  draw('toadstool_stem', turned(x, y, [[r * 0.34, 0], [r * 0.24, high * 0.5], [r * 0.26, high]]), { fill: rounded(['#fbf4e4', '#e2d5ba', '#a08f70'], x, r * 0.3), effects: MID });
  const [, v] = see(x, y, high);
  draw('toadstool', dome(x, y, high, r, r * 0.82), { fill: falling(['#ef5a46', '#cb2c2a', '#7c1218'], v - r * 0.75, v + r * 0.5, 0.05), effects: { bevel: [r * 0.1 + 1, 2, 0.6], inner: [r * 0.5, 0.5], outer: [8, 0.2, 0.55] } });
  const dots = [[0, 74, 0.17]];
  for (const lon of [-62, -22, 20, 60]) dots.push([lon, 42, 0.13]);
  for (const lon of [-74, -44, -10, 30, 66]) dots.push([lon, 10, 0.1]);
  draw('toadstool_dots', dots.map(([lon, lat, size]) => { const [a, b] = [lon * Math.PI / 180, lat * Math.PI / 180], [u, w] = see(x + r * Math.cos(b) * Math.sin(a), y + r * Math.cos(b) * Math.cos(a), high + r * 0.82 * Math.sin(b)); return blob(u, w, size * r * (0.45 + 0.55 * Math.cos(a)), size * r * 0.8); }).join(' '), { fill: '#fbf3e6', effects: TINY });
}

// The stump of an old tree.
stand(3, 1, 128, 204);
for (const points of [[[-36, 0, 22], [-66, 8, 8], [-92, 18, 0]], [[38, 4, 22], [66, 16, 8], [88, 30, 0]], [[-20, 36, 20], [-34, 66, 6], [-52, 92, 0]], [[20, 40, 18], [30, 68, 6], [40, 90, 0]]]) draw('stump_root', tube(points.map((p) => see(...p)), 34, 8), { fill: falling(['#84603c', '#3f2814'], 170, 250, 0.12), effects: MID });
draw('stump', turned(0, 0, [[62, 0], [55, 14], [52, 36], [54, 64]], [11, 0.03, 0]), { fill: rounded(['#a47a50', '#6e4a2b', '#352010'], 0, 62, 0.12), effects: BIG });
draw('stump_bark', Array.from({ length: 15 }, (_, i) => { const a = (12 + i * 11.2) * Math.PI / 180, c = Math.cos(a), s = Math.sin(a), w = between(-3, 3); return line([see(c * 53, s * 53, 58), see(c * 51 + w, s * 51, 36), see(c * 57, s * 57, 8)]); }).join(' '), { pen: [clear('#24150a', 130), 2.6] });
draw('stump_cut', disc(0, 0, 64, 54, { wave: [11, 0.025, 0] }), { fill: worn(['#b98b4f', '#dcb176', '#e6c189'], ...see(0, 0, 64), 54, 28, 0.08), effects: { bevel: [4, 1, 0.5], inner: [16, 0.45], outer: [4, 0, 0.4] } });
draw('stump_rings', [45, 36, 27, 18, 9].map((r, i) => disc(-1 - i * 0.6, -1, 64, r, { wave: [5, 0.03, i] })).join(' '), { pen: [clear('#7d5426', 150), 2] });
draw('stump_cracks', [[20, 46], [150, 40], [265, 34]].map(([a, far]) => { const [p, q] = way(a, far); return line([see(0, 0, 64), see(p * 0.5 + 2, q * 0.5, 64), see(p, q, 64)]); }).join(' '), { pen: [clear('#5f3c19', 190), 2.6] });
for (const [x, y, z, rx, ry] of [[-46, 24, 52, 17, 11], [-52, 14, 36, 11, 12], [-34, 40, 44, 11, 10], [-72, 14, 10, 15, 8], [40, 38, 12, 15, 9]]) { const [u, v] = see(x, y, z); draw('stump_moss', ruffle(u, v, rx, ry, 0, 7, 0.1, x), { fill: falling(['#86b34e', '#4b7429'], v - ry, v + ry, 0.13), effects: SMALL }); }

// Stepping stones.
stand(0, 2, 128, 132);
for (const [x, y, rx, ry, color] of [[-54, -96, 46, 42, ['#b9b3a3', '#76715f']], [52, -66, 43, 40, ['#a8a599', '#66645a']], [-46, 62, 48, 44, ['#b3ab98', '#706955']], [58, 92, 44, 40, ['#c1b9a6', '#7b7462']]]) rock('step', x, y, rx, ry, 10, color);

// Pansies.
stand(1, 2, 128, 204);
leaves([[-8, -34, 62, 30, -168], [-6, -44, 60, 30, -136], [0, -46, 62, 30, -92], [8, -44, 60, 30, -46], [10, -34, 62, 30, -12], [-14, -18, 60, 28, 166], [12, -18, 62, 28, 14], [-14, -10, 50, 28, 140], [14, -8, 50, 28, 42], [0, -8, 42, 28, 92]].map(([x, y, ...rest]) => [128 + x, 204 + y, ...rest]), LEAF, '#bfe0a6');
for (const [x, y, turn, back, front] of [[-10, -104, 4, ['#f2bf3a', '#b27a12'], ['#fbdd68', '#e0a928']], [-58, -82, -10, ['#7a55c4', '#3b2277'], ['#a27fe0', '#6a46b4']], [42, -86, 12, ['#7a55c4', '#3b2277'], ['#a27fe0', '#6a46b4']], [-12, -58, -4, ['#f4f1fa', '#a9a0c4'], ['#ffffff', '#d5cee6']], [66, -46, 14, ['#b8345c', '#641530'], ['#dd6488', '#a62e55']], [-62, -36, -14, ['#f2bf3a', '#b27a12'], ['#fbdd68', '#e0a928']], [24, -24, 6, ['#7a55c4', '#3b2277'], ['#a27fe0', '#6a46b4']], [-24, -8, -6, ['#b8345c', '#641530'], ['#dd6488', '#a62e55']]].sort((a, b) => a[1] - b[1])) {
  const u = 128 + x, v = 204 + y, p = (list) => list.map(([a, far, rx, ry]) => { const [m, n] = way(a + turn, far); return blob(u + m, v + n * 0.86, rx, ry, a + turn + 90); }).join(' ');
  draw('pansy_back', p([[-125, 15, 15, 12], [-55, 15, 15, 12]]), { fill: falling(back, v - 26, v), effects: SMALL });
  draw('pansy_front', p([[175, 13, 13, 12], [5, 13, 13, 12], [90, 12, 17, 11]]), { fill: falling(front, v - 12, v + 20, 0.04), effects: SMALL });
  draw('pansy_face', p([[168, 7, 3.6, 7], [12, 7, 3.6, 7], [90, 8, 7, 6]]), { fill: '#2b1638' });
  draw('pansy_heart', blob(u, v, 4, 3.2), { fill: '#f5cf45', effects: TINY });
}

// A hydrangea.
stand(2, 2, 128, 218);
leaves([[-150, 70], [-118, 62], [-90, 60], [-62, 62], [-30, 70], [-178, 74], [-2, 74], [160, 72], [22, 72], [134, 62], [48, 62], [108, 50], [74, 50]].map(([a, long]) => { const [p, q] = way(a, 30); return [128 + p, 142 + q * 0.8, long, 42, a]; }), ['#559c55', '#245a32'], '#a9d79a');
for (const [x, y, r, low, high] of [[-36, -112, 38, ['#6d8ade', '#3a53a0'], ['#a8c4f7', '#6685d4']], [34, -118, 36, ['#8b78d6', '#4c3c94'], ['#c3b3f2', '#8570cf']], [-54, -58, 34, ['#8b78d6', '#4c3c94'], ['#c3b3f2', '#8570cf']], [52, -62, 36, ['#6d8ade', '#3a53a0'], ['#a8c4f7', '#6685d4']], [0, -70, 42, ['#7299e2', '#3f62ac'], ['#b6d5fb', '#739bde']]]) ball('hydrangea', 128 + x, 218 + y, r, 32, ['#46589c', '#1f2a5c'], low, high);

// Daisies.
stand(3, 2, 128, 230);
const daisies = [[-2, -136, 27, 4], [-54, -108, 28, 0], [52, -112, 27, 12], [-14, -82, 30, 8], [66, -62, 26, 2], [-70, -54, 25, 14], [30, -44, 28, 6]];
draw('daisy_stems', daisies.map(([x, y]) => tube([[128 + x * 0.16, 228], [128 + x * 0.6, 228 + y * 0.5], [128 + x, 230 + y]], 5, 4)).join(' '), { fill: falling(['#6ea64f', '#35692c'], 110, 230), effects: TINY });
leaves([[-26, 50, 20, -150], [26, 50, 20, -30], [-14, 56, 20, -122], [14, 56, 20, -58], [-18, 46, 20, 176], [18, 46, 20, 6]].map(([x, long, wide, turn]) => [128 + x * 0.4, 222, long, wide, turn]), LEAF, '#bfe0a6');
for (const [x, y, r, turn] of daisies) {
  const u = 128 + x, v = 230 + y;
  draw('daisy', around(12, turn).map((a) => { const [p, q] = way(a, r * 0.62); return blob(u + p, v + q * 0.78, r * 0.4 * Math.hypot(Math.cos(a * Math.PI / 180), 0.8 * Math.sin(a * Math.PI / 180)), r * 0.155, Math.atan2(q * 0.78, p) * 180 / Math.PI); }).join(' '), { fill: falling(['#ffffff', '#cfd2c4'], v - r, v + r, 0.03), effects: SMALL });
  oval('daisy_heart', u, v - 2, r * 0.3, r * 0.25, { fill: falling(['#f9cf52', '#bd7f16'], v - r * 0.3, v + r * 0.3, 0.1), effects: TINY });
}

// A bird bath, with a robin on its rim.
stand(0, 3, 120, 214);
const GRANITE = ['#d3cdbd', '#a29c8e', '#58544a'];
draw('bath_foot', turned(0, 0, [[46, 0], [44, 8], [30, 14]]), { fill: rounded(GRANITE, 0, 46, 0.12), effects: BIG });
draw('bath_column', turned(0, 0, [[23, 12], [14, 34], [15, 62], [22, 76]]), { fill: rounded(GRANITE, 0, 20, 0.12), effects: BIG });
draw('bath_bowl', turned(0, 0, [[22, 72], [54, 86], [72, 104], [74, 112]]), { fill: rounded(GRANITE, 0, 74, 0.12), effects: BIG });
draw('bath_rim', disc(0, 0, 112, 74), { fill: falling(['#b7b1a1', '#dcd6c7'], 76, 158, 0.12), effects: MID });
draw('bath_hole', disc(0, 0, 112, 62), { fill: falling(['#5f5b50', '#a8a292'], 84, 152, 0.1), effects: { inner: [10, 0.6] } });
draw('bath_water', disc(0, 2, 107, 57), { fill: falling(['#2f7f9c', '#86c9d6'], 94, 152, 0.03), effects: { inner: [10, 0.55] } });
draw('bath_ripples', [[-12, 4, 26], [-12, 4, 13]].map(([x, y, r]) => disc(x, y, 107, r)).join(' '), { pen: [clear('#e4f8fb', 120), 2] });
{
  const [u, v] = see(56, 6, 116);
  draw('robin_legs', line([[u - 2, v + 2], [u - 3, v + 12]]) + line([[u + 5, v + 2], [u + 5, v + 12]]), { pen: ['#4a3322', 2.2] });
  draw('robin_tail', leaf(u + 14, v - 10, 32, 13, 18), { fill: '#5c4632', effects: SMALL });
  draw('robin', blob(u, v - 13, 21, 16, 16), { fill: falling(['#8d6f50', '#5a432e'], v - 30, v + 2), effects: MID });
  draw('robin_breast', blob(u - 9, v - 10, 12, 13, 10), { fill: falling(['#ef7a3c', '#b8451c'], v - 24, v + 4), effects: SMALL });
  oval('robin_head', u - 13, v - 30, 13, 12, { fill: falling(['#96785a', '#654d36'], v - 42, v - 18), effects: MID });
  draw('robin_face', blob(u - 18, v - 26, 8, 8), { fill: '#e06c33' });
  draw('robin_beak', leaf(u - 23, v - 30, 11, 7, 176), { fill: '#3d3128', effects: TINY });
  oval('robin_eye', u - 15, v - 33, 2.6, 2.6, { fill: '#17120f' });
  draw('robin_wing', leaf(u - 8, v - 18, 34, 17, 24), { fill: '#6b543d', effects: SMALL });
}

// A garden gnome.
stand(2, 3, 124, 220);
for (const x of [-18, 18]) { const [u, v] = see(x, 18, 4); draw('gnome_boot', blob(u, v, 19, 12), { fill: falling(['#6a4a30', '#33200f'], v - 12, v + 12), effects: MID }); }
draw('gnome_coat', turned(0, 0, [[38, 8], [44, 24], [38, 56], [22, 78]]), { fill: rounded(['#6f9ad8', '#3c66ac', '#1b3367'], 0, 44, 0.09), effects: BIG });
for (const side of [-1, 1]) {
  draw('gnome_arm', tube([see(side * 28, 6, 70), see(side * 50, 14, 50), see(side * 32, 30, 36)], 22, 19), { fill: falling(['#6f9ad8', '#2b4f8f'], 154, 202, 0.09), effects: MID });
  const [u, v] = see(side * 27, 34, 35); draw('gnome_hand', blob(u, v, 10, 9), { fill: '#eab48c', effects: SMALL });
}
{
  const [u, v] = see(0, 10, 92);
  for (const x of [-33, 33]) draw('gnome_ear', blob(u + x, v - 2, 8, 10), { fill: '#dd9f78', effects: SMALL });
  oval('gnome_face', u, v, 33, 29, { fill: falling(['#f6caa4', '#d8966c'], v - 29, v + 29, 0.04), effects: MID });
  draw('gnome_beard', `M${fixed(u - 32, v + 2)} C${fixed(u - 40, v + 34)} ${fixed(u - 18, v + 62)} ${fixed(u, v + 70)} C${fixed(u + 18, v + 62)} ${fixed(u + 40, v + 34)} ${fixed(u + 32, v + 2)} C${fixed(u + 20, v + 12)} ${fixed(u - 20, v + 12)} ${fixed(u - 32, v + 2)} Z`, { fill: falling(['#ffffff', '#c3c2bb'], v, v + 70, 0.07), effects: MID });
  draw('gnome_beard_hair', [-20, -10, 0, 10, 20].map((x) => line([[u + x, v + 16], [u + x * 0.8, v + 36], [u + x * 0.45, v + 58 - Math.abs(x) * 0.4]])).join(' '), { pen: [clear('#8f8d85', 120), 1.8] });
  for (const x of [-12, 12]) { oval('gnome_eye', u + x, v - 7, 3.6, 4.4, { fill: '#1f1712' }); }
  draw('gnome_mustache', `${leaf(u, v + 9, 28, 14, 164)} ${leaf(u, v + 9, 28, 14, 16)}`, { fill: '#f4f3ee', effects: SMALL });
  oval('gnome_nose', u, v + 2, 9, 8, { fill: falling(['#f2b08a', '#cf7f58'], v - 6, v + 10), effects: SMALL });
  draw('gnome_hat', `M${fixed(u - 40, v - 12)} C${fixed(u - 34, v - 40)} ${fixed(u - 14, v - 84)} ${fixed(u + 12, v - 106)} C${fixed(u + 20, v - 80)} ${fixed(u + 34, v - 40)} ${fixed(u + 40, v - 12)} C${fixed(u + 22, v - 1)} ${fixed(u - 22, v - 1)} ${fixed(u - 40, v - 12)} Z`, { fill: blend(['#ee5a48', '#c52f2c', '#75141a'], u - 36, 0, u + 38, 0, 0.09), effects: BIG });
}
exportScenery('garden_small');
}
