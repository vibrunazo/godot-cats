// template: cat01
// Small things that grow or lie on the ground of a level, shaded like the other props: daisies, clover and pebbles, twice as
// large as in the game, each in the middle of a cell of 64 pixels. tools/ground/build.py scatters them.
canvas(512, 64);
const soft = { bevel: [1.5, 1, 0.5], inner: [1, 0.3], outer: [4, 0, 0.45] };
const cell = (i) => [32 + i * 64, 32];

// Three daisies: one wide open, one smaller and turned, one seen a little from the side.
[[0, 11, 9, 0, 1], [1, 9, 8, 20, 1], [2, 10, 8, 8, 0.72]].forEach(([i, r, petals, turn, flat]) => {
  const [x, y] = cell(i);
  const petal = [];
  for (let k = 0; k < petals; k++) {
    const a = (turn + k * 360 / petals) * Math.PI / 180;
    petal.push(blob(x + Math.cos(a) * r * 0.62, y + Math.sin(a) * r * 0.62 * flat, r * 0.46, r * 0.2, turn + k * 360 / petals));
  }
  draw(`daisy_${i}`, petal.join(' '), { fill: '#eef0e2', effects: soft });
  oval(`daisy_${i}_heart`, x, y, r * 0.27, r * 0.27 * flat, { fill: '#e0ab2c', effects: { bevel: [1.5, 0.5, 0.6], inner: [1, 0.4] } });
});

// Two bunches of clover.
[[3, [[-7, 3, 10], [6, -5, 70], [5, 8, 130]]], [4, [[-5, -4, 40], [7, 4, 100]]]].forEach(([i, leaves]) => {
  const [x, y] = cell(i);
  leaves.forEach(([dx, dy, turn], n) => {
    const leaf = [0, 120, 240].map((t) => { const a = (t + turn) * Math.PI / 180; return blob(x + dx + Math.cos(a) * 3.6, y + dy + Math.sin(a) * 3.6, 3.5, 3.1, t + turn); });
    draw(`clover_${i}_${n}`, leaf.join(' '), { fill: n % 2 ? '#3f8a3a' : '#4b9a42', effects: soft });
  });
});

// Three pebbles.
[[5, 9, 6.5, -15, '#8d8b80'], [6, 6, 5, 30, '#a09a8a'], [7, 11, 7, 10, '#7f8079']].forEach(([i, rx, ry, turn, color]) => {
  const [x, y] = cell(i);
  draw(`pebble_${i}`, blob(x, y, rx, ry, turn), { fill: color, effects: { bevel: [3, 3, 0.6], inner: [3, 0.5], outer: [5, 0, 0.5] } });
});
png('details');
save('ground_details');
