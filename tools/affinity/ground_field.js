// template: cat01
// What a field of ripe wheat has besides the blades of the meadow. `ears` are 32 ears of wheat on their stalks, as large as the
// blades in tools/ground/parts/blades.png: one per cell of 320 pixels, each pointing 11.25 degrees further than the one before,
// so the light still comes from the top left on all of them. The middle of its way from root to tip lies in the middle of the
// cell, and that way is 230 long; tools/ground/parts/ears.json says the same for tools/ground/build.py.
// Affinity needs nearly a minute for the ears, which is as long as its connection waits, so `--only ears` and `--only details`
// draw the two one after the other.
// `details_field` are poppies, cornflowers, a fallen ear and pebbles, like the daisies and clover of ground_details.js.
const LONG = 230, CELL = 320;
let seed = 41;
const random = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; };
const between = (a, b) => a + (b - a) * random();
const GRAINS = ['#e9bd52', '#f0ca66', '#dfae44', '#f3d37c'];

/** An ear on its stalk from its root at 0, 0 along x, turned by `turn` and moved to x, y. `k` is its size. */
function ear(name, x, y, turn, k, effects) {
  const bend = between(-16, 16), a = (t) => [t * LONG, Math.sin(t * Math.PI) * bend];
  const at = (text) => place(text, x, y, turn, k);
  draw(`${name}_stalk`, at(tube([a(0), a(0.25), a(0.5)], 9, 7)), { fill: '#c79b3d', effects });
  const rows = 7;
  for (let i = 0; i < rows; i++) {
    const t = 0.46 + i * 0.072, [px, py] = a(t), lean = Math.atan2(a(t + 0.01)[1] - py, 0.01 * LONG) * 180 / Math.PI;
    const wide = [13, 16, 17, 17, 16, 14, 11][i];
    for (const side of [-1, 1]) {
      const grain = blob(px, py + side * wide * 0.72, 17, 9.5, lean + side * 24);
      draw(`${name}_grain`, at(grain), { fill: GRAINS[Math.floor(random() * 4)], effects });
    }
  }
  draw(`${name}_tip`, at(blob(LONG - 14, a(0.94)[1], 15, 8, 0)), { fill: GRAINS[1], effects });
}

if (!ONLY.length || ONLY.includes('ears')) {
  canvas(8 * CELL, 4 * CELL);
  for (let i = 0; i < 32; i++) {
    const turn = i * 11.25, a = turn * Math.PI / 180;
    const x = (i % 8 + 0.5) * CELL - Math.cos(a) * LONG / 2, y = (Math.floor(i / 8) + 0.5) * CELL - Math.sin(a) * LONG / 2;
    ear(`ear_${i}`, x, y, turn, 1, { bevel: [6, 3, 0.6], inner: [6, 0.45], outer: [10, 0, 0.45] });
  }
  png('ears');
  save('ground_ears');
}

if (!ONLY.length || ONLY.includes('details')) {
  canvas(512, 64);
  const soft = { bevel: [1.5, 1, 0.5], inner: [1, 0.3], outer: [4, 0, 0.45] };
  const cell = (i) => [32 + i * 64, 32];
  // Two poppies, one wide open and one smaller: four broad petals, the front ones over the others.
  [[0, 13, 15, '#d23a22', '#e04a2c'], [2, 10, 60, '#c8331f', '#d8452a']].forEach(([i, r, turn, back, front]) => {
    const [x, y] = cell(i);
    for (let k = 0; k < 4; k++) {
      const b = (turn + [0, 180, 90, 270][k]) * Math.PI / 180;
      draw(`poppy_${i}_${k}`, blob(x + Math.cos(b) * r * 0.45, y + Math.sin(b) * r * 0.45, r * 0.58, r * 0.72, turn + [0, 180, 90, 270][k]), { fill: k < 2 ? back : front, effects: soft });
    }
    oval(`poppy_${i}_heart`, x, y, r * 0.24, r * 0.24, { fill: '#2b2320', effects: { bevel: [1.5, 0.5, 0.6], inner: [1, 0.4] } });
  });
  // Two cornflowers: an outer ring of ragged petals and a darker middle.
  [[1, 11, 8], [3, 8.5, 7]].forEach(([i, r, petals]) => {
    const [x, y] = cell(i), ring = [], inside = [];
    for (let k = 0; k < petals; k++) {
      const turn = 12 + k * 360 / petals, b = turn * Math.PI / 180;
      for (const side of [-20, 0, 20]) ring.push(blob(x + Math.cos(b + side * 0.012) * r * 0.66, y + Math.sin(b + side * 0.012) * r * 0.66, r * 0.36, r * 0.11, turn + side));
      inside.push(blob(x + Math.cos(b + 0.4) * r * 0.24, y + Math.sin(b + 0.4) * r * 0.24, r * 0.24, r * 0.1, turn + 23));
    }
    draw(`cornflower_${i}`, ring.join(' '), { fill: '#4a6fd8', effects: soft });
    draw(`cornflower_${i}_heart`, inside.join(' '), { fill: '#6a3f9c', effects: soft });
  });
  const [x, y] = cell(4);
  ear('fallen', x - 22, y + 9, -22, 0.21, soft);
  [[5, 9, 6.5, -15, '#9a8c76'], [6, 6, 5, 30, '#a89b84'], [7, 11, 7, 10, '#8b7f6d']].forEach(([i, rx, ry, turn, color]) => {
    const [px, py] = cell(i);
    draw(`pebble_${i}`, blob(px, py, rx, ry, turn), { fill: color, effects: { bevel: [3, 3, 0.6], inner: [3, 0.5], outer: [5, 0, 0.5] } });
  });
  png('details_field');
  save('ground_field');
}
