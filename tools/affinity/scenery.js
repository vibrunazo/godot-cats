// Parts shared by the scenery of the levels (scenery_garden.js, scenery_farm.js). Everything is seen the way the user drew the
// scratching posts (scratchtower, scratchhouse): from in front and above, so a round top is about half as high as wide, things
// get a little narrower toward the back, and their front shows. The effects come from there too: noise in the colors, a narrow
// bevel lit from the top left and a wide inner shadow. tools/ground/scenery.py adds the long shadow behind them to the right.
// A script gets this with the lines `// uses: panel` and `// uses: scenery`. Each thing has a cell of 256 pixels, two for each
// of the game, or several cells. Places within a thing are x to the right, y toward the viewer and z up, from its foot.
const SIDE = 256;
const TILT = 0.52, RISE = 0.85, NEARER = 0.0006;
const BIG = { bevel: [5, 1, 0.55], inner: [26, 0.5], outer: [14, 0.2, 0.5] };
const MID = { bevel: [4, 1, 0.55], inner: [14, 0.5], outer: [9, 0.1, 0.5] };
const SMALL = { bevel: [3, 1, 0.55], inner: [7, 0.45], outer: [6, 0, 0.45] };
const TINY = { bevel: [1.6, 0.8, 0.55], inner: [2, 0.35], outer: [3, 0, 0.4] };
let seed = 5, foot = [128, 190];
const random = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; };
const between = (a, b) => a + (b - a) * random();
const pick = (list) => list[Math.floor(random() * list.length)];
const clear = (hex, alpha) => FillDescriptor.createSolid(rgb(hex, alpha));
const line = (points) => `M${points.map((p) => fixed(p[0], p[1])).join(' L')}`;
const closed = (points) => `${line(points)} Z`;
const around = (count, turn = 0) => Array.from({ length: count }, (_, i) => turn + i * 360 / count);
const way = (turn, far) => [Math.cos(turn * Math.PI / 180) * far, Math.sin(turn * Math.PI / 180) * far];
const sheetOf = (width, height) => canvas(width, height, 'scratchtower', 'Ellipse');

/** Starts a thing in the cell at `column`, `row`, standing at `x`, `y` of it. */
function stand(column, row, x, y) { origin = [column * SIDE, row * SIDE]; foot = [x, y]; }
/** Where a place shows in the cell. */
const see = (x, y, z = 0) => { const k = 1 + y * NEARER; return [foot[0] + x * k, foot[1] + (y * TILT - z * RISE) * k]; };
/** Runs `paint` with its foot moved to another place of the same thing. */
function aside(x, y, z, paint) { const before = foot; foot = see(x, y, z); paint(); foot = before; }

/** Fill that changes along a line, with the noise that the user gives to cloth and wood. */
function blend(colors, x0, y0, x1, y1, noise = 0.07) {
  const gradient = Gradient.create(colors.map((color, i) => ({ colour: rgb(color), position: i / (colors.length - 1), midpoint: 0.5 })));
  gradient.noise = noise;
  const long = Math.hypot(x1 - x0, y1 - y0);
  const matrix = new TransformBuilder().scaleXY(long, long).rotate(Math.atan2(y1 - y0, x1 - x0)).translateXY(origin[0] + x0, origin[1] + y0).transform;
  return FillDescriptor.create(GradientFill.create(gradient, GradientFillType.Linear), true, matrix, BlendMode.Normal, false);
}
/** Lighter above, darker below, over the height of a shape. */
const falling = (colors, top, bottom, noise) => blend(colors, 0, top, 0, bottom, noise);
/** The fill of something round that stands: light a little left of its middle and darker to the right. */
const rounded = (colors, x, r, noise) => blend([colors[1], colors[0], colors[1], colors[2]], foot[0] + x - r, 0, foot[0] + x + r, 0, noise);
/** From the middle outward, like the worn tops of the scratching posts. */
function worn(colors, cx, cy, rx, ry, noise = 0.07) {
  const gradient = Gradient.create(colors.map((color, i) => ({ colour: rgb(color), position: i / (colors.length - 1), midpoint: 0.5 })));
  gradient.noise = noise;
  const matrix = new TransformBuilder().scaleXY(rx, ry).translateXY(origin[0] + cx, origin[1] + cy).transform;
  return FillDescriptor.create(GradientFill.create(gradient, GradientFillType.Elliptical), true, matrix, BlendMode.Normal, false);
}

/** The points of a level circle. `wave` is [waves, depth, phase] for an uneven one, `from` and `to` in degrees give a part of it:
 * 0 is right, 90 in front and 180 left. `deep` is how deep it is for its width. */
function circle(x, y, z, r, { wave = [0, 0, 0], from = 0, to = 360, count = 48, deep = 1 } = {}) {
  return Array.from({ length: count + 1 }, (_, i) => {
    const a = (from + (to - from) * i / count) * Math.PI / 180, far = r * (1 + wave[1] * Math.sin(wave[0] * a + (wave[2] || 0)));
    return see(x + Math.cos(a) * far, y + Math.sin(a) * far * deep, z);
  });
}
const disc = (x, y, z, r, options) => closed(circle(x, y, z, r, options));
/** Something round that stands, from its `profile`: [radius, height] from the foot up. */
function turned(x, y, profile, wave) {
  const [low] = profile, high = profile[profile.length - 1];
  const left = profile.map(([r, z]) => see(x - r, y, z)), right = profile.map(([r, z]) => see(x + r, y, z));
  return closed([...circle(x, y, low[1], low[0], { from: 0, to: 180, wave }), ...left, ...circle(x, y, high[1], high[0], { from: 180, to: 360, wave }), ...right.reverse()]);
}

/** The upper half of something round, such as the cap of a toadstool, `high` above its rim at `z`. */
function dome(x, y, z, r, high, options = {}) {
  const top = Array.from({ length: 25 }, (_, i) => { const a = Math.PI * (1 + i / 24); return see(x + Math.cos(a) * r, y, z - Math.sin(a) * high * (1 + (options.rough || 0) * Math.sin(i * 1.7))); });
  return closed([...circle(x, y, z, r, { ...options, from: 0, to: 180 }), ...top]);
}

/** Path text of a leaf from its foot at x, y of the cell. */
const leaf = (x, y, long, wide, turn) => place(`M0 0 C${long * 0.2} ${-wide * 0.62} ${long * 0.6} ${-wide * 0.6} ${long} 0 C${long * 0.6} ${wide * 0.6} ${long * 0.2} ${wide * 0.62} 0 0 Z`, x, y, turn);
/** Leaves, each [x, y, long, wide, turn], with a rib. */
function leaves(list, colors, rib, effects = SMALL) {
  for (const [x, y, long, wide, turn] of list) {
    const [u, v] = way(turn, long);
    draw('leaf', leaf(x, y, long, wide, turn), { fill: blend([colors[1], colors[0]], x, y, x + u, y + v), effects });
    draw('leaf_rib', line([[x, y], [x + u * 0.86, y + v * 0.86]]), { pen: [clear(rib, 130), 1.7] });
  }
}
/** Path text of an oval with a wavy rim. */
function ruffle(cx, cy, rx, ry, turn, waves, depth, phase = 0) {
  return place(closed(Array.from({ length: 60 }, (_, i) => { const t = i / 60 * Math.PI * 2, r = 1 + depth * Math.sin(waves * t + phase); return [Math.cos(t) * rx * r, Math.sin(t) * ry * r]; })), cx, cy, turn);
}
/** A worn stone that lies on the ground, as high as `high`. */
function rock(name, x, y, rx, ry, high, color, effects = MID) {
  const a = between(0, 6), b = between(0, 6);
  const rim = (z, grow, from, to) => Array.from({ length: 37 }, (_, i) => { const t = (from + (to - from) * i / 36) * Math.PI / 180, r = grow * (1 + 0.06 * Math.sin(2 * t + a) + 0.04 * Math.sin(3 * t + b)); return see(x + Math.cos(t) * rx * r, y + Math.sin(t) * ry * r, z); });
  const [, v] = see(x, y, high);
  draw(name, closed([...rim(0, 1, 0, 180), ...rim(high, 0.93, 180, 360)]), { fill: falling([color[0], color[1]], v - ry * TILT, v + ry * TILT + high, 0.1), effects });
}

/** A piece of wood with straight edges: its top and its front, with their grain. Colors are [top, front]. */
function beam(name, [x0, x1], [y0, y1], [z0, z1], [top, front], effects = MID) {
  const faces = [
    ['top', [see(x0, y0, z1), see(x1, y0, z1), see(x1, y1, z1), see(x0, y1, z1)], top, (s, t) => see(x0 + (x1 - x0) * s, y0 + (y1 - y0) * t, z1), x1 - x0 > y1 - y0],
    ['front', [see(x0, y1, z1), see(x1, y1, z1), see(x1, y1, z0), see(x0, y1, z0)], front, (s, t) => see(x0 + (x1 - x0) * s, y1, z1 + (z0 - z1) * t), x1 - x0 > z1 - z0],
  ];
  for (const [face, corners, color, on, along] of faces) {
    const [a, , , d] = corners;
    draw(`${name}_${face}`, closed(corners), { fill: falling(color, a[1], d[1], 0.09), effects });
    const across = along ? Math.abs(d[1] - a[1]) : Math.abs(corners[1][0] - a[0]), lines = [];
    for (let i = 0; i < across / 7; i++) {
      const from = between(0.02, 0.5), to = Math.min(0.98, from + between(0.3, 0.6)), side = between(0.12, 0.88), bend = between(-0.05, 0.05);
      lines.push(line([[from, side], [(from + to) / 2, side + bend], [to, side + bend / 2]].map(([s, t]) => (along ? on(s, t) : on(t, s)))));
    }
    if (lines.length) draw(`${name}_grain`, lines.join(' '), { pen: [clear('#2e1c0c', 100), 1.6] });
  }
}

/** A pumpkin that stands at x, y of the thing. Each rib reaches from the stem down to the ground. */
function pumpkin(name, x, y, r, { z = 0, turn = 0, colors = ['#f6a04a', '#e07a26', '#a84c14'] } = {}) {
  const high = r * 0.76;
  const skin = (lon, lat, grow = 1) => {
    const far = r * Math.pow(Math.cos(lat), 0.8) * grow, dip = Math.max(0, 1 - far / (r * 0.5));
    return see(x + far * Math.sin(lon), y + far * Math.cos(lon), z + high * 0.92 + high * Math.sin(lat) * (lat < 0 ? 0.92 : 1) - r * 0.2 * dip * dip * (lat > 0 ? 1 : 0));
  };
  const half = Math.PI / 10, [cx, cy] = see(x, y, z + high);
  const lons = around(10, turn).map((a) => ((a + 180) % 360 - 180) * Math.PI / 180).sort((a, b) => Math.cos(a) - Math.cos(b));
  for (const lon of lons) {
    const lats = Array.from({ length: 19 }, (_, i) => Math.PI / 2 * (1 - i / 18 * 1.66));
    const points = [...lats.map((lat) => skin(lon - half, lat)), ...lats.reverse().map((lat) => skin(lon + half, lat))];
    const middle = skin(lon, 0.2);
    // The ribs on the right lie in the shade.
    const shaded = Math.sin(lon) > 0.55 ? [colors[1], colors[2]] : Math.sin(lon) > 0 ? [colors[0], colors[1], colors[2]] : [colors[0], colors[0], colors[1], colors[2]];
    draw(`${name}_rib`, closed(points), { fill: falling(shaded, cy - r * 0.75, cy + r * 0.95, 0.05), effects: { bevel: [Math.max(2.5, r * 0.09), r * 0.04, 0.55], inner: [r * 0.2, 0.5], outer: [r * 0.05 + 1, 0, 0.5] } });
  }
  const [u, v] = see(x, y, z + high * 1.72);
  draw(`${name}_star`, around(5, 20).map((a) => { const [p, q] = way(a, 1); return leaf(u, v, r * 0.3 * Math.hypot(p, q * 0.6), r * 0.15, Math.atan2(q * 0.55, p) * 180 / Math.PI); }).join(' '), { fill: '#5f6e2e', effects: SMALL });
  draw(`${name}_stem`, tube([[u, v + r * 0.03], [u + r * 0.03, v - r * 0.2], [u - r * 0.14, v - r * 0.38]], r * 0.24, r * 0.16), { fill: blend(['#aab05a', '#6d7a35'], u - r * 0.15, 0, u + r * 0.15, 0), effects: SMALL });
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
