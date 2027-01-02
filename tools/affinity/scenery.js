// Parts shared by the scenery of the levels (scenery_garden.js, scenery_farm.js): things that stand or grow on the ground, seen
// from straight above like the road, lit from the top left like everything else. A script gets them with the lines
// `// uses: panel` and `// uses: scenery`. Each thing has a cell of 256 pixels, two for each of the game, or several cells.
// tools/ground/scenery.py plants the grass around them and makes the tiles.
const SIDE = 256;
const BIG = { bevel: [12, 9, 0.6], inner: [12, 0.5], outer: [18, 0, 0.6] };
const MID = { bevel: [7, 5, 0.6], inner: [7, 0.5], outer: [10, 0, 0.5] };
const SMALL = { bevel: [3.5, 2, 0.6], inner: [3, 0.4], outer: [6, 0, 0.45] };
const TINY = { bevel: [2, 1, 0.55], inner: [1.5, 0.3], outer: [3, 0, 0.4] };
let seed = 5;
const random = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; };
const between = (a, b) => a + (b - a) * random();
const pick = (list) => list[Math.floor(random() * list.length)];
const cellAt = (column, row) => { origin = [column * SIDE, row * SIDE]; };
/** Fill that gets darker from `top` to `bottom`, in pixels of the cell. */
const falling = (colors, top, bottom) => shade(colors, (origin[1] + top) / K, (origin[1] + bottom) / K);
const clear = (hex, alpha) => FillDescriptor.createSolid(rgb(hex, alpha));
const line = (points) => `M${points.map((p) => fixed(p[0], p[1])).join(' L')}`;
const around = (count, turn = 0) => Array.from({ length: count }, (_, i) => turn + i * 360 / count);
const way = (turn, far) => [Math.cos(turn * Math.PI / 180) * far, Math.sin(turn * Math.PI / 180) * far];

/** Path text of a leaf from its foot at x, y. */
const leaf = (x, y, long, wide, turn) => place(`M0 0 C${long * 0.2} ${-wide * 0.62} ${long * 0.6} ${-wide * 0.6} ${long} 0 C${long * 0.6} ${wide * 0.6} ${long * 0.2} ${wide * 0.62} 0 0 Z`, x, y, turn);

/** Path text of an oval with a wavy rim. */
function ruffle(cx, cy, rx, ry, turn, waves, depth, phase = 0) {
  const points = [];
  for (let i = 0; i < 72; i++) {
    const t = i / 72 * Math.PI * 2, r = 1 + depth * Math.sin(waves * t + phase);
    points.push([Math.cos(t) * rx * r, Math.sin(t) * ry * r]);
  }
  return place(`${line(points)} Z`, cx, cy, turn);
}

/** Path text of a worn stone. */
function stone(cx, cy, rx, ry, turn) {
  const a = between(0, 6), b = between(0, 6), points = [];
  for (let i = 0; i < 48; i++) {
    const t = i / 48 * Math.PI * 2, r = 1 + 0.07 * Math.sin(2 * t + a) + 0.05 * Math.sin(3 * t + b);
    points.push([Math.cos(t) * rx * r, Math.sin(t) * ry * r]);
  }
  return place(`${line(points)} Z`, cx, cy, turn);
}

/** Boards, each [x, y, long, wide, turn, color], with their grain. */
function boards(name, list, effects = MID, grain = '#3d2812') {
  for (const [x, y, long, wide, turn, color] of list) {
    draw(`${name}_board`, place(box(-long / 2, -wide / 2, long / 2, wide / 2, Math.min(5, wide / 4)), x, y, turn), { fill: color, effects });
    const lines = [];
    for (let i = 0; i < 2 + wide / 14; i++) {
      const from = between(-0.46, 0.1) * long, to = Math.min(from + between(0.3, 0.7) * long, long * 0.46), side = between(-0.32, 0.32) * wide;
      lines.push(place(line([[from, side], [(from + to) / 2, side + between(-1.5, 1.5)], [to, side + between(-1, 1)]]), x, y, turn));
    }
    draw(`${name}_grain`, lines.join(' '), { pen: [clear(grain, 110), 1.8] });
  }
}

/** Exports everything drawn, in the three layers that tools/ground/scenery.py puts together: what is called `straw...` is a gray
 * shape that it covers with real straw, what is called `top...` lies above that, all else below. */
function exportScenery(name) {
  origin = [0, 0];
  const top = [...doc.currentSpread.children], is = (node, what) => node.userDescription.startsWith(what);
  png(`scenery_${name}`, top.filter((node) => !is(node, 'straw') && !is(node, 'top')));
  if (top.some((node) => is(node, 'straw'))) png(`scenery_${name}_straw`, top.filter((node) => is(node, 'straw')));
  if (top.some((node) => is(node, 'top'))) png(`scenery_${name}_top`, top.filter((node) => is(node, 'top')));
  save(`scenery_${name}`);
}
