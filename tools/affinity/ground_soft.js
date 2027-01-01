// template: cat01
// uses: panel
// The ground of a level in the look of the cats and mice: few, round, smooth shapes with a wide bevel, a fill that darkens
// downwards and a soft shadow, and no fine texture. Everything is drawn twice as large as in the game.
//   tufts    eight bunches of fat blades in cells of 80 pixels, the last three with only two or three blades
//   bits     daisies, buttercups, clover and pebbles in cells of 48
// tools/ground/build.py lays them out.
let seed = 11;
const random = (from = 0, to = 1) => { seed = (seed * 16807) % 2147483647; return from + (to - from) * seed / 2147483647; };

/** Path text of a blade from its foot at x, y: fat, round at the tip and bent sideways by `bend`. */
function leaf(x, y, long, wide, turn, bend) {
  const w = wide / 2;
  const text = `M${-w * 0.45} 2 C${-w * 1.15} ${-long * 0.3} ${-w * 1.05 + bend * 0.5} ${-long * 0.72} ${-w * 0.3 + bend} ${-long * 0.97} `
    + `C${-w * 0.1 + bend} ${-long * 1.03} ${w * 0.2 + bend} ${-long * 1.03} ${w * 0.36 + bend} ${-long * 0.95} `
    + `C${w * 1.15 + bend * 0.5} ${-long * 0.68} ${w * 1.2} ${-long * 0.3} ${w * 0.45} 2 C${w * 0.2} 5 ${-w * 0.2} 5 ${-w * 0.45} 2 Z`;
  return place(text, x, y, turn);
}
const extent = (text) => { const ys = (text.match(/-?[\d.]+/g) || []).map(Number).filter((_, i) => i % 2); return [Math.min(...ys), Math.max(...ys)]; };

// The longer blades lie behind, pointing away and to the sides, the short ones in front, as the cats show their back and face.
picture('tufts', 640, 80, () => {
  const kinds = [[8, 28, 8.5], [7, 31, 9], [9, 26, 8], [8, 24, 8.5], [6, 28, 9], [3, 18, 7], [2, 16, 7], [4, 16, 6.5]];
  kinds.forEach(([count, long, wide], n) => {
    const x = 40 + n * 80, y = 44;
    const ways = Array.from({ length: count }, (_, i) => (count < 2 ? 0 : -1 + 2 * i / (count - 1)) * (count > 3 ? 112 : 48) + random(-9, 9));
    ways.sort((a, b) => Math.abs(a) < Math.abs(b) ? -1 : 1);
    ways.forEach((way, i) => {
      const size = long * (1 - 0.3 * Math.abs(way) / 112) * random(0.9, 1.1);
      const text = leaf(x + way / 112 * 5, y + Math.abs(way) / 112 * 3, size, wide * random(0.9, 1.1), way, random(-3, 3));
      const [top, foot] = extent(text);
      draw(`blade_${n}`, big(text), { fill: shade(i % 2 ? ['#6cc03a', '#3b962e', '#1f6f26'] : ['#84d042', '#48a632', '#257a28'], top, foot),
        effects: { bevel: [wide / 6 * K, wide / 7 * K, 0.5], inner: [wide / 5 * K, 0.4], outer: [4 * K, 0, 0.42] } });
    });
  });
});

picture('bits', 480, 48, () => {
  const at = (i) => [24 + i * 48, 24];
  const flower = (i, r, petals, turn, color, heart) => {
    const [x, y] = at(i);
    for (let k = 0; k < petals; k++) {
      const a = (turn + k * 360 / petals) * Math.PI / 180, text = blob(x + Math.cos(a) * r * 0.6, y + Math.sin(a) * r * 0.6, r * 0.46, r * 0.33, turn + k * 360 / petals);
      draw('petal', big(text), { fill: shade(color, y - r, y + r), effects: { bevel: [1.8 * K, 1.4 * K, 0.5], inner: [1.5 * K, 0.35], outer: [3 * K, 0, 0.4] } });
    }
    draw('heart', big(blob(x, y, r * 0.34, r * 0.34)), { fill: shade(heart, y - r * 0.34, y + r * 0.34), effects: { bevel: [1.6 * K, K, 0.6], inner: [1.2 * K, 0.5], outer: [1.5 * K, 0, 0.4] } });
  };
  const white = ['#ffffff', '#dfe3ea'], gold = ['#ffd65a', '#d9921f'];
  flower(0, 10, 7, 0, white, gold);
  flower(1, 8.5, 6, 20, white, gold);
  flower(2, 7.5, 5, 10, ['#ffe26a', '#eeb42c'], ['#e8932a', '#b9661a']);
  [[3, [[-7, 3, 10], [6, -5, 70], [5, 9, 130]]], [4, [[-5, -3, 40], [7, 5, 100]]]].forEach(([i, leaves]) => {
    const [x, y] = at(i);
    for (const [dx, dy, turn] of leaves) for (const t of [0, 120, 240]) {
      const a = (t + turn) * Math.PI / 180, text = blob(x + dx + Math.cos(a) * 4, y + dy + Math.sin(a) * 4, 4.1, 3.6, t + turn);
      draw('clover', big(text), { fill: shade(['#74bd49', '#3c8c35'], y + dy - 8, y + dy + 8), effects: { bevel: [2 * K, 1.5 * K, 0.5], inner: [1.5 * K, 0.35], outer: [2.5 * K, 0, 0.4] } });
    }
  });
  [[5, 12, 9, -15], [6, 8, 6.5, 30], [7, 15, 10.5, 10], [8, 5.5, 4.5, 0], [9, 10, 8, 60]].forEach(([i, rx, ry, turn], n) => {
    const [x, y] = at(i);
    draw('pebble', big(blob(x, y, rx, ry, turn)), { fill: shade(n % 2 ? ['#b9b2a4', '#8b8478', '#635d55'] : ['#aeb0b2', '#82858a', '#5b5e66'], y - ry, y + ry),
      effects: { bevel: [ry * 0.55 * K, ry * 0.5 * K, 0.55], inner: [ry * 0.5 * K, 0.5], outer: [4 * K, 0, 0.5] } });
  });
});
