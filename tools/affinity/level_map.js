// template: cat01
// The level map: a region with the ten jobs of the agency, seen from above. The ground is one picture and every place
// one of its own, so the game can move or dim them. All drawing here is in units of the game's 1664x768 screen and is
// enlarged by K for tablets. The ground is larger than the screen: a phone shows its middle, a tablet all of it.
const K = 1.5, WIDTH = 1820, HEIGHT = 1260;
const DARK = '#241a14';

// Where 0, 0 of the current drawing lies, and its size.
let spot = { x: 0, y: 0, s: 1 };
const scaled = (fx, k) => fx && {
  bevel: fx.bevel && [fx.bevel[0] * k, (fx.bevel[1] ?? fx.bevel[0]) * k, fx.bevel[2]],
  inner: fx.inner && [fx.inner[0] * k, fx.inner[1]],
  outer: fx.outer && [fx.outer[0] * k, fx.outer[1], fx.outer[2]],
};
// Each swatch is a clipped curve with an embedded bitmap fill. A layer's opacity controls
// the relief independently of the colour and FX on its parent. Angles follow the grain.
const { Bitmap, RasterExtendType, RasterResamplerType } = require('/rasterobject.js');
const { BitmapFill, GradientFill, GradientFillType } = require('/fills.js');
const { Gradient } = require('/colours.js');
const { TransformBuilder } = require('/geometry.js');
const { BlendMode } = require('affinity:common');
const bitmaps = new Map();
const surfaces = [];
// Finish constructing the heavy compound paths before attaching the embedded fills.
// Place the finish behind any trim, windows or other children added in the meantime.
function applyTextures() {
  for (const [parent, material] of surfaces) toBack(texture(parent, material), parent);
  surfaces.length = 0;
  bitmaps.clear();
}

const materials = {};
function swatch(names, tile, strength, angle = 0, mode = BlendMode.Overlay, scale = 1) {
  for (const name of names.split(' ')) materials[name] = { tile, strength, angle, mode, scale };
}
const hard = BlendMode.HardLight;
swatch('hill', 'turf', .26);
swatch('dusk_hill', 'turf', .26, 14);
swatch('dune', 'dunes', .255);
swatch('drift', 'powder', .081, 0, hard);
swatch('manor_lawn', 'turf', .095, -18, hard, .86);
swatch('meadow moss', 'moss', .21);
swatch('temple_sand_rim', 'moss', .28);
swatch('road', 'track', .32, -4);
swatch('earth', 'loam', .34);
swatch('field hay bale', 'straw', .32);
swatch('plowed', 'loam', .36);
swatch('desert', 'dunes', .255);
swatch('desert_rim bank beach heap temple_sand', 'sand', .145, 0, hard);
swatch('sea river mouth surf', 'water', .305);
swatch('snow snow_roof cap ridge_snow snowball snow_ears', 'powder', .081, 0, hard);
swatch('concrete pillars floors back_wall weight', 'aggregate', .195);
swatch('stones rock steps steps_2 stairs doorstep lantern_top', 'granite', .205);
swatch('mountain', 'granite', .11);
swatch('cobbles', 'aggregate', .18);
swatch('plaza house attic pediment columns', 'marble', .21);
swatch('crown crown_top', 'foliage', .32);
swatch('needles cactus', 'foliage', .225);
swatch('bare_tree trunk mast barrel', 'timber', .32, 90);
swatch('hut neighbor wall hall tower lighthouse cabin', 'plaster', .11, 0, hard);
swatch('wing middle left_tower right_tower', 'aggregate', .14);
swatch('agency bricks_left bricks_up chimney bands', 'clay', .295);
swatch('cheese_roof cheeses hole', 'cheese', .22, 0, hard);
swatch('pie', 'crumb', .35);
swatch('boards rails front load balcony balcony_rail crate fence_rail hull', 'timber', .345);
swatch('barn barn_door gate hall_door door hut_door fence gate_posts', 'timber', .385, 90);
swatch('eaves hall_roof gable gate_beam gate_top', 'timber', .24);
swatch('bridge', 'timber', .32, 74);
swatch('agency_roof wing_roof spire neighbor_roof hut_roof', 'shingles', .405);
swatch('temple_roof ear', 'clay', .235);
swatch('awning stripes curtain valance carpet flag screens', 'linen', .18, 0, hard);
swatch('body silo sign_pole bin pie_tin rim hub sign_coin ridge', 'brushed', .155, 0, hard);
swatch('van van_tail van_ears van_band roof marquee sign mixer crane_cab lattice skis silo_top', 'enamel', .21);
swatch('face tire', 'enamel', .185);
swatch('window lit_window big_window round_window door_glass van_window crane_window', 'enamel', .085, -35, hard);
swatch('quay', 'timber', .325, 90);
swatch('shed', 'timber', .36);
swatch('paint', 'enamel', .195);

function texture(parent, { tile, strength, angle, mode, scale }, rim = null) {
  if (!bitmaps.has(tile)) bitmaps.set(tile, Bitmap.loadFromFile(`${WORK}/map_tiles/${tile}.png`));
  const image = bitmaps.get(tile);
  const fill = BitmapFill.create(image, RasterExtendType.Wrap, RasterResamplerType.BilinearMipmap, false);
  // The fill's unit square extends from -1 to 1. One texel per export pixel by default.
  const matrix = new TransformBuilder().scaleXY(image.width * scale / 2, image.height * scale / 2)
    .rotate(angle * Math.PI / 180).transform;
  const desc = FillDescriptor.create(fill, true, matrix, BlendMode.Normal, false);
  let def;
  if (rim) {
    // A clipped child stops at the fill boundary. The narrow beaches and banks are
    // entirely stroke, so trace them with a slightly inset pen below the water.
    def = PolyCurveNodeDefinition.create(path(rim.outline), brush(null), desc, LineStyleDescriptor.createDefault(rim.width - 1));
  } else {
    const b = parent.baseBox;
    const box = path(rect(b.x - 3, b.y - 3, b.width + 6, b.height + 6));
    def = PolyCurveNodeDefinition.create(box, desc, brush(null), LineStyleDescriptor.createDefault(0));
  }
  const child = add(def, 'texture_' + tile, parent);
  run(DocumentCommand.createSetBlendMode(only(child), mode));
  run(DocumentCommand.createSetOpacity(only(child), strength));
  return child;
}

// Volume. The sprites look round because their bevel is a sixth as wide as the shape (Cat01: 8 on a body of 48) and
// because they darken from top to bottom. put() gives every solid shape with effects both of these.
const FLAT = new Set('window lit_window big_window round_window door_glass van_window crane_window cabin_window light lantern_light hole screens road'.split(' '));
const WIDE = new Set('hill dusk_hill dune drift desert snow cobbles plaza manor_lawn temple_sand sea earth field concrete'.split(' '));

const brightness = (hex) => [0.3, 0.59, 0.11].reduce((sum, part, i) => sum + part * parseInt(hex.slice(1 + i * 2, 3 + i * 2), 16) / 255, 0);
/** A color as it looks in the light at the top of a shape, on its middle, and in the shade at its foot. */
function shades(hex, depth = 1) {
  const c = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));
  const light = brightness(hex);
  // The shade is deeper in color, not only darker: yellow turns to amber and snow to blue. Plain darkening made
  // cheese olive and cream gray. Pale things darken less than the others, or they would look dirty.
  const low = 1 - (0.4 - 0.3 * light) * depth, rich = 1 + 0.6 * depth;
  const to = (list) => '#' + list.map((v) => Math.round(Math.max(0, Math.min(255, v))).toString(16).padStart(2, '0')).join('');
  const peak = Math.max(...c);
  return [to(c.map((v) => v * (1 + 0.16 * depth) + 12 * depth)), hex, to(c.map((v) => peak * (v / peak) ** rich * low))];
}
/** A fill that runs through `colors` from y = `top` down to y = `foot`, both in pixels of the document. */
function downward(colors, top, foot, noise = 0) {
  const gradient = Gradient.create(colors.map((color, i) => ({ colour: typeof color === 'string' ? rgb(color) : color, position: [0, 0.42, 1][i], midpoint: 0.5 })));
  gradient.noise = noise;
  const matrix = new TransformBuilder().scaleXY(foot - top, foot - top).rotate(Math.PI / 2).translateXY(0, top).transform;
  return FillDescriptor.create(GradientFill.create(gradient, GradientFillType.Linear), true, matrix, BlendMode.Normal, false);
}
function bounds(outline) {
  const n = outline.match(/-?[\d.]+/g).map(Number), xs = n.filter((_, i) => i % 2 === 0), ys = n.filter((_, i) => i % 2);
  return { top: Math.min(...ys), foot: Math.max(...ys), size: Math.min(Math.max(...xs) - Math.min(...xs), Math.max(...ys) - Math.min(...ys)) };
}
/** Effects as large as the shape asks for, in pixels of the document. */
function swell(effects, size, most) {
  const r = Math.min(size / 6, most * K);
  return {
    bevel: effects.bevel && (r > effects.bevel[0] ? [r, r * 0.9, effects.bevel[2]] : effects.bevel),
    inner: effects.inner && [Math.max(effects.inner[0], r), effects.inner[1]],
    outer: effects.outer && [Math.max(effects.outer[0], Math.min(r, 12 * K)), effects.outer[1], effects.outer[2]],
  };
}

/** draw() in screen units at the current spot. `span` sets where the shading starts and ends, instead of the shape's own top and foot. */
function put(name, text, { fill, pen, parent, effects, material = name, span, depth = 1 } = {}) {
  parent = parent || region;
  const k = K * spot.s;
  const surface = fill && materials[material];
  const outline = place(Array.isArray(text) ? text.join(' ') : text, spot.x * K, spot.y * K, 0, k);
  let look = scaled(effects, k);
  if (typeof fill === 'string' && (span || effects && !FLAT.has(name) && !name.startsWith('texture_'))) {
    const box = bounds(outline);
    if ((outline.match(/M/g) || []).length === 1) look = swell(look, box.size, WIDE.has(name) ? 34 : 16);
    // The white highlight of a wide bevel would lie on dark land like fog.
    if (look && look.bevel && WIDE.has(name)) look.bevel[2] *= Math.min(1, 0.35 + 1.6 * brightness(fill));
    const [top, foot] = span ? span.map((y) => (spot.y + y * spot.s) * K) : [box.top, box.foot];
    fill = downward(shades(fill, depth), top, foot, surface ? .023 : .013);
  } else if (typeof fill === 'string' && !name.startsWith('texture_')) {
    fill = rgb(fill);
    fill.noise = name === 'road' ? .033 : surface ? .023 : .013;
  }
  if (pen && pen[1] >= 8 && typeof pen[0] === 'string') {
    const edge = rgb(pen[0]);
    edge.noise = .034;
    pen = [edge, pen[1]];
  }
  const node = draw(name, outline, { fill, pen: pen && [pen[0], pen[1] * k], parent, effects: look });
  if (surface) {
    if (['bank', 'beach', 'surf', 'temple_sand_rim', 'desert_rim'].includes(name)) {
      texture(parent, surface, { outline, width: pen[1] * k });
    } else surfaces.push([node, surface]);
  }
  return node;
}
/** Runs `paint` with 0, 0 moved to x, y and everything `s` times as large. */
function on(x, y, s, paint) {
  const before = spot;
  spot = { x: before.x + x * before.s, y: before.y + y * before.s, s: before.s * s };
  paint();
  spot = before;
}

// Inner shadows are 0.5 strong, as on the cats, on everything that stands on the ground. Hills and other land keep less:
// only their bright crest shows, and a strong shadow would dull it.
const WALL = { bevel: [5, 3, 0.55], inner: [6, 0.5], outer: [7, 0, 0.5] };
const ROOF = { bevel: [6, 4, 0.65], inner: [6, 0.5], outer: [6, 0, 0.55] };
const SMALL = { bevel: [2, 1.2, 0.65], inner: [2, 0.5], outer: [3, 0, 0.5] };
const PLANT = { bevel: [8, 7, 0.55], inner: [9, 0.5], outer: [7, 0, 0.5] };

const poly = (points) => `M${points.map((p) => p.join(' ')).join(' L')} Z`;
const line = (points) => `M${points.map((p) => p.join(' ')).join(' L')}`;
function rect(x, y, w, h, r = 0) {
  if (!r) return poly([[x, y], [x + w, y], [x + w, y + h], [x, y + h]]);
  const c = r * 0.45;
  return `M${x + r} ${y} L${x + w - r} ${y} C${x + w - c} ${y} ${x + w} ${y + c} ${x + w} ${y + r} L${x + w} ${y + h - r} C${x + w} ${y + h - c} ${x + w - c} ${y + h} ${x + w - r} ${y + h} L${x + r} ${y + h} C${x + c} ${y + h} ${x} ${y + h - c} ${x} ${y + h - r} L${x} ${y + r} C${x} ${y + c} ${x + c} ${y} ${x + r} ${y} Z`;
}
/** A closed smooth outline through points. */
function smooth(points) {
  const n = points.length, at = (i) => points[(i + n) % n];
  let text = `M${fixed(...points[0])} `;
  for (let i = 0; i < n; i++) {
    const [a, b, c, d] = [at(i - 1), at(i), at(i + 1), at(i + 2)];
    text += `C${fixed(b[0] + (c[0] - a[0]) / 6, b[1] + (c[1] - a[1]) / 6)} ${fixed(c[0] - (d[0] - b[0]) / 6, c[1] - (d[1] - b[1]) / 6)} ${fixed(...c)} `;
  }
  return text + 'Z';
}
/** The same picture every time: numbers from 0 to 1 that only look random. */
function dice(seed) {
  return () => { seed = (seed + 0x6D2B79F5) | 0; let t = Math.imul(seed ^ (seed >>> 15), 1 | seed); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
}

// --- plants, rocks and other things that stand around ---
function tree(x, y, s, fill = '#2f8a2f') {
  on(x, y, s, () => {
    put('trunk', rect(-4, -14, 8, 16, 2), { fill: '#6b4a2b', effects: SMALL });
    put('crown', smooth([[-22, -18], [-26, -34], [-15, -48], [0, -54], [16, -48], [26, -34], [21, -18], [8, -12], [-9, -12]]), { fill, effects: PLANT });
    put('crown_top', smooth([[-13, -36], [-10, -48], [3, -51], [13, -43], [10, -34], [-2, -30]]), { fill, effects: { bevel: [6, 5, 0.5], inner: [4, 0.5], outer: [3, 0, 0.3] } });
  });
}
function pine(x, y, s, fill = '#1f5f3c', snow = false) {
  on(x, y, s, () => {
    put('trunk', rect(-3.5, -10, 7, 12, 2), { fill: '#5a3f28', effects: SMALL });
    for (const [w, low, top] of [[21, -8, -38], [17, -24, -52], [12, -40, -66]]) {
      put('needles', `M0 ${top} C${w * 0.35} ${low - 12} ${w * 0.7} ${low - 5} ${w} ${low} C${w * 0.5} ${low + 5} ${-w * 0.5} ${low + 5} ${-w} ${low} C${-w * 0.7} ${low - 5} ${-w * 0.35} ${low - 12} 0 ${top} Z`, { fill, effects: { bevel: [5, 4, 0.55], inner: [5, 0.5], outer: [4, 0, 0.5] } });
      if (snow) put('snow', `M0 ${top - 1} C${w * 0.3} ${low - 15} ${w * 0.5} ${low - 10} ${w * 0.72} ${low - 6} C${w * 0.4} ${low - 9} ${w * 0.2} ${low - 4} 0 ${low - 10} C${-w * 0.2} ${low - 4} ${-w * 0.4} ${low - 9} ${-w * 0.72} ${low - 6} C${-w * 0.5} ${low - 10} ${-w * 0.3} ${low - 15} 0 ${top - 1} Z`, { fill: '#f2f8ff', effects: { bevel: [2, 2, 0.5] } });
    }
  });
}
function cactus(x, y, s) {
  on(x, y, s, () => put('cactus', [tube([[0, 2], [0, -44]], 13, 11), tube([[0, -14], [-15, -16], [-16, -31]], 8, 7), tube([[0, -20], [14, -21], [16, -37]], 8, 7)], { fill: '#4c9a45', effects: { bevel: [5, 4, 0.6], inner: [4, 0.5], outer: [5, 0, 0.55] } }));
}
function rock(x, y, s, fill = '#8b8f98') {
  on(x, y, s, () => put('rock', smooth([[-20, 0], [-18, -13], [-6, -21], [9, -18], [20, -7], [17, 2], [0, 5]]), { fill, effects: { bevel: [6, 3, 0.7], inner: [6, 0.5], outer: [5, 0, 0.5] } }));
}
function mountain(x, y, w, h, fill = '#7d8798') {
  on(x, y, 1, () => {
    const face = put('mountain', smooth([[-w, 4], [-w * 0.62, -h * 0.42], [-w * 0.3, -h * 0.74], [0, -h], [w * 0.26, -h * 0.7], [w * 0.6, -h * 0.4], [w, 4], [0, 12]]), { fill, effects: { bevel: [14, 8, 0.65], inner: [14, 0.5], outer: [9, 0, 0.5] } });
    put('shade', poly([[0, -h - 6], [w * 0.1, -h * 0.55], [-w * 0.04, -h * 0.3], [w * 0.16, 20], [w * 1.1, 20], [w * 0.5, -h * 0.6]]), { fill: rgb('#1d2540', 80), parent: face });
    put('cap', poly([[-w * 0.6, -h * 0.5], [-w * 0.3, -h * 0.44], [-w * 0.18, -h * 0.58], [-w * 0.02, -h * 0.4], [w * 0.13, -h * 0.56], [w * 0.3, -h * 0.46], [w * 0.6, -h * 0.52], [w * 0.3, -h * 1.3], [-w * 0.3, -h * 1.3]]), { fill: '#f1f7ff', parent: face, effects: { bevel: [4, 3, 0.5], outer: [3, 0, 0.35] } });
  });
}
function bare_tree(x, y, s) {
  on(x, y, s, () => put('bare_tree', [tube([[0, 3], [1, -20], [-3, -40]], 8, 3), tube([[0, -18], [-12, -28], [-17, -42]], 4.5, 2), tube([[0, -24], [12, -32], [15, -48]], 4.5, 2), tube([[-9, -26], [-20, -29], [-26, -36]], 3, 1.6), tube([[9, -30], [20, -33], [26, -41]], 3, 1.6)], { fill: '#4b4250', effects: SMALL }));
}
function lamp(x, y, s) {
  on(x, y, s, () => {
    for (const [r, a] of [[34, 26], [22, 40], [12, 70]]) put('glow', blob(0, -50, r, r), { fill: rgb('#ffd978', a) });
    put('post', [rect(-2, -44, 4, 46, 1.5), rect(-6, -2, 12, 5, 2)], { fill: '#2e3040', effects: SMALL });
    put('light', rect(-5, -57, 10, 13, 4), { fill: '#ffe9a0', pen: ['#2e3040', 1.4], effects: { bevel: [2, 1, 0.5] } });
  });
}

// --- the ground ---
// The road visits the stops in the order of the levels: along the bottom by day and back along the top by night.
const STOPS = [[236, 880], [552, 926], [872, 866], [1196, 926], [1520, 872], [1560, 556], [1222, 516], [884, 566], [560, 522], [250, 566]];
const ROAD = [[236, 880], [310, 862], [390, 884], [468, 922], [552, 926], [640, 900], [716, 862], [796, 850], [872, 866], [952, 900], [1034, 938], [1118, 944], [1196, 926], [1276, 890], [1352, 858], [1436, 856], [1520, 872], [1606, 878], [1676, 846], [1712, 776], [1700, 694], [1664, 620], [1622, 574], [1560, 556], [1482, 566], [1400, 580], [1310, 556], [1222, 516], [1138, 508], [1054, 540], [970, 574], [884, 566], [806, 534], [724, 500], [640, 502], [560, 522], [480, 556], [400, 590], [322, 590], [250, 566]];

// Offset both effects toward the bottom right. The dark inner shadow falls into
// the cut and the bright outer shadow catches the ground on the far side.
function sinkRoad(road) {
  const shade = style.inner.clone(), lip = style.outer.clone();
  shade.enabled = true;
  shade.angle = lip.angle = Math.PI / 4;
  shade.offset = 5 * K;
  shade.radius = 8 * K;
  shade.intensity = 0;
  shade.opacity = .62;
  lip.enabled = true;
  lip.offset = 1.65 * K;
  lip.radius = 1.8 * K;
  lip.intensity = 0;
  lip.opacity = .45;
  lip.colour = rgb('#fff7dc');
  lip.blendMode = BlendMode.Screen;
  run(DocumentCommand.createSetInnerShadowLayerEffect(only(road), shade, 0));
  run(DocumentCommand.createSetOuterShadowLayerEffect(only(road), lip, 0));
}

/** Follow the same Catmull-Rom spine as tube(). Positive offset is to the right of travel. */
function wearRoad(road) {
  const roll = dice(938);
  const at = (i) => ROAD[Math.max(0, Math.min(ROAD.length - 1, i))];
  function sample(u, offset) {
    const i = Math.floor(u), t = u - i;
    const [a, b, c, d] = [at(i - 1), at(i), at(i + 1), at(i + 2)];
    const point = [], tangent = [];
    for (const axis of [0, 1]) {
      const v = (c[axis] - a[axis]) / 2;
      const w = a[axis] - 2.5*b[axis] + 2*c[axis] - d[axis]/2;
      const z = (d[axis] - a[axis] + 3*(b[axis] - c[axis])) / 2;
      point.push(b[axis] + t*(v + t*(w + t*z)));
      tangent.push(v + t*(2*w + t*3*z));
    }
    const k = offset / Math.hypot(...tangent);
    return [point[0] - tangent[1]*k, point[1] + tangent[0]*k];
  }
  const grit = [], stones = [], flints = [];
  for (const side of [-1, 1]) {
    // Sparse chips, with a little more gravel near the shoulders.
    for (let j = 0; j < 215; j++) {
      const t = roll()*(ROAD.length - 1), edge = roll() < .58;
      const [x, y] = sample(t, side*(edge ? 13 + roll()*9 : roll()*13));
      const r = .78 + roll()*(edge ? 1.64 : .86);
      const item = blob(x, y, r, .63*r, roll()*160);
      if (r < 1.5) grit.push(item);
      else (roll() < .56 ? stones : flints).push(item);
    }
  }
  put('texture_gravel', grit, { fill: rgb('#e1cb8f', 54), parent: road });
  for (const [marks, color] of [[stones, '#89785a'], [flints, '#594935']]) {
    put('texture_pebbles', marks, { fill: color, parent: road,
      effects: { bevel: [1.25, .85, .48], outer: [1.55, 0, .39] } });
  }
}

/** Small fans of bent grass with the same top-left light as the battle terrain. */
function tufts(parent, box, seed, color, span) {
  sow('texture_tufts', parent, box, 56, seed, (x, y, roll) => {
    const angle = roll()*360;
    return [-1, 0, 1].map((side) => place(
      'M0 0 C-3 -4 -2 -9 3 -13 C0 -8 1 -5 0 0 Z',
      x + side*1.6, y, angle + side*(36 + roll()*20), .52 + roll()*.53)).join(' ');
  }, { fill: color, span, effects: { bevel: [1.2, 1, .34], outer: [2.7, 0, .35] } });
}

/** An uneven patch of land around cx, cy. */
function patch(cx, cy, rx, ry, seed, rough = 0.12, n = 14) {
  const roll = dice(seed);
  return smooth(Array.from({ length: n }, (_, i) => { const a = i / n * Math.PI * 2, r = 1 + (roll() - 0.5) * 2 * rough; return [cx + Math.cos(a) * rx * r, cy + Math.sin(a) * ry * r]; }));
}
/** Lots of short marks in one layer, kept inside `parent`. `mark` gets x, y and the dice. */
function sow(name, parent, [x, y, w, h], step, seed, mark, look) {
  const roll = dice(seed), marks = [];
  for (let gy = y; gy < y + h; gy += step) for (let gx = x; gx < x + w; gx += step) marks.push(mark(gx + roll() * step, gy + roll() * step, roll));
  put(name, marks, { ...look, parent });
}
const wave = (x, y, r) => { const w = 7 + r() * 8; return `M${x} ${y} C${x + w * 0.3} ${y - 5} ${x + w * 0.7} ${y - 5} ${x + w} ${y} C${x + w * 1.3} ${y - 5} ${x + w * 1.7} ${y - 5} ${x + w * 2} ${y}`; };
const stone = (x, y, r) => patch(x, y, 9 + r() * 3, 6 + r() * 2, Math.floor(r() * 9999), 0.12, 7);
const SOFT = { bevel: [6, 6, 0.4], inner: [9, 0.3], outer: [5, 0, 0.3] };

/** Land with a rim that leads over from the meadow around it. */
function land(name, outline, rim, fill, effects = SOFT) {
  put(`${name}_rim`, outline, { fill: rim, pen: [rim, 22], effects: { bevel: [5, 5, 0.35], outer: [4, 0, 0.3] } });
  return put(name, outline, { fill, effects });
}

// Build in a few collapsed layers. This also keeps Affinity's Layers panel from
// refreshing hundreds of top-level thumbnails while the script is running.
let region = null;
function ground() {
  canvas(WIDTH * K, HEIGHT * K);
  const map = layer('map');
  show(map, false);
  region = layer('landscape', map);
  drawGround(map);
  region = null;
  applyTextures();
  show(map);
  png('map_ground');
  save('map_ground');
}

function drawGround(map) {
  // The land lies in long hills, one in front of the other from north to south. Each has a bright crest and grows dark
  // toward its foot, where the next crest stands out against it. The crests run beside the road, not across it.
  const hill = (name, crest, foot, color, seed, grass) => {
    const top = Math.min(...crest.map((p) => p[1])), span = [top, foot];
    const node = put(name, smooth([...crest, [2000, crest[crest.length - 1][1]], [2000, 1500], [-180, 1500], [-180, crest[0][1]]]), { fill: color, span, effects: { bevel: [9, 9, 0.65], inner: [12, 0.3], outer: [12, 0, 0.55] } });
    tufts(node, [-20, top + 10, 1860, foot - top + 60], seed, grass, span);
    return node;
  };
  // Evening in the north.
  hill('dusk_hill', [[-80, -160], [900, -160], [1900, -160]], 170, '#1a5a45', 48, '#23674f');
  hill('dusk_hill', [[-80, 60], [200, 84], [420, 60], [900, 90], [1130, 70], [1290, 112], [1460, 84], [1640, 40], [1900, 70]], 350, '#1a5a45', 38, '#23674f');
  hill('dusk_hill', [[-80, 300], [160, 270], [420, 330], [700, 300], [960, 330], [1120, 262], [1260, 300], [1400, 250], [1600, 200], [1900, 240]], 600, '#1a5a45', 58, '#23674f');
  hill('dusk_hill', [[-80, 650], [120, 662], [300, 640], [440, 616], [580, 572], [724, 552], [884, 618], [1000, 622], [1150, 560], [1260, 590], [1400, 632], [1560, 612], [1700, 640], [1900, 600]], 700, '#1a5a45', 68, '#23674f');
  // Day in the south.
  hill('hill', [[-80, 672], [70, 690], [210, 664], [360, 690], [500, 676], [650, 644], [790, 676], [930, 654], [1060, 670], [1210, 652], [1360, 690], [1500, 668], [1900, 690]], 985, '#1f7a2a', 47, '#2a8a30');
  hill('hill', [[-80, 912], [90, 922], [236, 948], [390, 980], [552, 996], [716, 958], [872, 938], [1034, 1006], [1196, 1010], [1360, 960], [1900, 960]], 1170, '#1f7a2a', 57, '#2a8a30');
  hill('hill', [[-80, 1130], [120, 1092], [330, 1132], [560, 1104], [760, 1134], [940, 1098], [1120, 1138], [1300, 1112], [1900, 1140]], 1330, '#1f7a2a', 67, '#2a8a30');

  // Coast in the northwest, with a beach.
  const coast = [[262, -90], [560, -110], [800, -90], [776, 40], [742, 140], [748, 240], [716, 330], [640, 372], [560, 366], [470, 392], [398, 372], [352, 300], [366, 190], [318, 90]];
  put('beach', smooth(coast), { fill: '#cdb985', pen: ['#cdb985', 34], effects: { bevel: [5, 5, 0.4], outer: [5, 0, 0.35] } });
  put('surf', smooth(coast), { fill: '#7fc3d8', pen: ['#7fc3d8', 12] });
  const sea = put('sea', smooth(coast), { fill: '#1c638c', effects: { inner: [20, 0.5] } });
  sow('waves', sea, [250, -40, 600, 440], 34, 3, wave, { pen: [rgb('#b5e3f4', 130), 1.6] });

  // Snow on the mountains in the middle of the north, with foothills.
  const snow = land('snow', smooth([[830, -80], [960, -100], [1080, -80], [1096, 60], [1062, 170], [1090, 280], [1052, 390], [1064, 480], [1010, 560], [930, 632], [850, 628], [780, 590], [740, 500], [768, 410], [790, 320], [800, 210], [840, 90]]), '#8fb0b4', '#d6e5f4');
  const folds = (name, parent, color, crests) => crests.forEach(([foot, ...crest]) => put(name, smooth([...crest, [2000, crest[crest.length - 1][1]], [2000, 1500], [-180, 1500], [-180, crest[0][1]]]), { fill: color, parent, span: [Math.min(...crest.map((p) => p[1])), foot], effects: { bevel: [9, 9, 0.5], inner: [10, 0.2], outer: [10, 0, 0.35] } }));
  folds('drift', snow, '#d6e5f4', [[420, [700, 250], [820, 268], [930, 236], [1040, 262], [1140, 240]], [660, [700, 470], [800, 440], [930, 452], [1040, 420], [1140, 440]]]);
  sow('texture_ice', snow, [720, 0, 400, 640], 35, 22, (x, y, r) => {
    const size = .6 + r()*.66;
    return place('M0 -3 L.85 -.8 L3 0 L.85 .8 L0 3 L-.85 .8 L-3 0 L-.85 -.8 Z', x, y, 0, size);
  }, { fill: rgb('#ffffff', 187) });
  sow('drifts', snow, [720, -40, 400, 690], 40, 6, (x, y, r) => { const w = 16 + r() * 16; return `M${x} ${y} C${x + w * 0.4} ${y - 6} ${x + w * 0.9} ${y - 5} ${x + w * 1.3} ${y + 1}`; }, { pen: [rgb('#93aece', 150), 2.2] });

  // The old town, where the agency is.
  const street = land('cobbles', smooth([[-80, 150], [60, 130], [180, 160], [290, 190], [330, 290], [352, 390], [412, 470], [418, 560], [370, 632], [260, 640], [130, 652], [20, 630], [-80, 640]]), '#2f4a4c', '#363f61');
  sow('stones', street, [-60, 120, 500, 540], 21, 8, stone, { fill: '#46517a', effects: { bevel: [2, 1.5, 0.5] } });

  // The square in front of the theater: rings of tiles.
  const plaza = land('plaza', patch(1216, 470, 158, 112, 12, 0.03, 18), '#3d4a63', '#5b4a7c');
  const rings = [];
  for (let i = 1; i < 6; i++) rings.push(blob(1216, 470, i * 29, i * 20.5));
  for (let i = 0; i < 24; i++) { const a = i / 24 * Math.PI * 2; rings.push(line([[1216 + Math.cos(a) * 29, 470 + Math.sin(a) * 20.5], [1216 + Math.cos(a) * 175, 470 + Math.sin(a) * 124]])); }
  put('tiles', rings, { pen: [rgb('#33274d', 150), 1.8], parent: plaza });

  // The manor's park, darker than the meadows.
  const manor = land('manor_lawn', patch(1590, 440, 210, 176, 21, 0.1, 16), '#184a42', '#123b3f');

  tufts(manor, [1360, 240, 480, 420], 49, '#1d4f50', [264, 616]);

  // The quay: planks along the shore and a pier into the sea.
  const boards = (x, y, w, h, across) => {
    const wood = put('boards', rect(x, y, w, h, 5), { fill: '#8b6b4b', material: across ? 'quay' : 'boards', effects: { bevel: [3, 2, 0.55], inner: [4, 0.5], outer: [8, 0, 0.5] } });
    const gaps = [];
    if (across) for (let gx = x + 13; gx < x + w; gx += 13) gaps.push(line([[gx, y - 4], [gx, y + h + 4]])); else for (let gy = y + 13; gy < y + h; gy += 13) gaps.push(line([[x - 4, gy], [x + w + 4, gy]]));
    const pegs = [];
    for (let d = 6.5; d < (across ? w : h); d += 13) {
      for (const inset of [5, (across ? h : w) - 5]) {
        pegs.push(blob(x + (across ? d : inset), y + (across ? inset : d), 1.35, 1.35));
      }
    }
    put('texture_pegs', pegs, { fill: '#634933', parent: wood, effects: { bevel: [1, .8, .4] } });
    put('gaps', gaps, { pen: [rgb('#4a3420', 190), 1.8], parent: wood });
  };
  boards(612, 208, 38, 200, false);
  boards(560, 246, 60, 30, false);
  boards(424, 372, 286, 112, true);
  for (const [x, y] of [[614, 210], [648, 210], [614, 262], [648, 262], [614, 314], [648, 314], [562, 248], [562, 274], [428, 376], [500, 374], [572, 374], [706, 376]]) put('post', rect(x - 4, y - 9, 8, 14, 3), { fill: '#5f4630', effects: SMALL });

  // Fields around the farm, each worked in its own direction.
  const field = (points, fill, turn, gap, pen, seeds) => {
    const f = put('field', poly(points), { fill, material: seeds[2] ? 'plowed' : 'field', pen: [fill, 9], effects: SOFT });
    const xs = points.map((p) => p[0]), ys = points.map((p) => p[1]), [cx, cy] = [(Math.min(...xs) + Math.max(...xs)) / 2, (Math.min(...ys) + Math.max(...ys)) / 2];
    const rows = [], crop = [];
    for (let i = -14; i <= 14; i++) {
      const [nx, ny] = [cx - Math.sin(turn) * i * gap, cy + Math.cos(turn) * i * gap];
      rows.push(line([[nx - Math.cos(turn) * 260, ny - Math.sin(turn) * 260], [nx + Math.cos(turn) * 260, ny + Math.sin(turn) * 260]]));
      if (seeds) for (let d = -230; d < 230; d += seeds[1]) { const [x, y] = [nx + Math.cos(turn) * d - Math.sin(turn) * gap / 2, ny + Math.sin(turn) * d + Math.cos(turn) * gap / 2]; crop.push(seeds[2] ? blob(x, y, seeds[2], seeds[2] * 0.85) : `M${x} ${y + 4} L${x} ${y - 6} M${x - 3.4} ${y - 1} L${x} ${y - 4} M${x + 3.4} ${y - 1} L${x} ${y - 4}`); }
    }
    put('furrows', rows, { pen, parent: f });
    if (seeds) put('crop', crop, seeds[2] ? { fill: seeds[0], parent: f, effects: { bevel: [2.5, 2, 0.6], outer: [2, 0, 0.45] } } : { pen: [seeds[0], 1.8], parent: f });
  };
  field([[428, 742], [672, 716], [690, 846], [610, 880], [470, 876], [420, 846]], '#dba531', 0.06, 17, [rgb('#8a5a14', 130), 4], [rgb('#ffeb9a', 210), 12]);
  field([[388, 976], [520, 978], [540, 1098], [404, 1118]], '#7a5433', 1.45, 20, [rgb('#472c17', 150), 5], ['#79b84a', 21, 6]);
  field([[556, 984], [668, 966], [690, 1070], [576, 1094]], '#e2b440', 0.5, 17, [rgb('#8a5a14', 130), 4], [rgb('#fff0a8', 210), 12]);
  field([[412, 1142], [660, 1112], [640, 1330], [420, 1330]], '#b9c24a', -0.12, 18, [rgb('#6c7a1e', 130), 4], [rgb('#eef5a0', 190), 13]);

  // The temple's garden of raked sand, with moss around the stones.
  const sand = land('temple_sand', patch(890, 800, 150, 122, 31, 0.07, 16), '#7f9a48', '#ddd1a8');
  const rake = [];
  for (const [cx, cy, n] of [[778, 806, 5], [1000, 800, 5], [830, 900, 3], [968, 706, 3]]) for (let i = 1; i <= n; i++) rake.push(blob(cx, cy, 10 + i * 10, 7 + i * 7.5));
  put('texture_rake_ridges', place(rake.join(' '), 1.3, 1.6), { pen: [rgb('#fff8da', 145), 1.9], parent: sand });
  put('raked', rake, { pen: [rgb('#a3946a', 180), 2.2], parent: sand });
  for (const [i, [x, y, rx, ry]] of [[778, 806, 15, 10], [1000, 800, 16, 11], [830, 900, 14, 9], [968, 706, 13, 8]].entries()) put('moss', patch(x, y, rx, ry, 60 + i, 0.12, 9), { fill: '#6f9040', parent: sand, effects: { bevel: [4, 4, 0.5], inner: [4, 0.35], outer: [3, 0, 0.35] } });

  // The building site: a poured slab with earth pushed aside.
  put('earth', patch(1206, 870, 176, 138, 35, 0.1, 15), { fill: '#7d5d3e', effects: SOFT });
  const slab = put('concrete', poly([[1070, 768], [1330, 752], [1348, 960], [1238, 990], [1090, 984]]), { fill: '#989ca2', pen: ['#989ca2', 10], effects: { bevel: [4, 3, 0.55], inner: [8, 0.35], outer: [6, 0, 0.45] } });
  const joints = [];
  for (let x = 1064; x < 1360; x += 52) joints.push(line([[x, 740], [x + 4, 1000]]));
  for (let y = 768; y < 1000; y += 52) joints.push(line([[1050, y], [1360, y - 6]]));
  put('texture_joint_edges', place(joints.join(' '), 1.5, 1.5), { pen: [rgb('#ede9de', 82), 1.8], parent: slab });
  put('joints', joints, { pen: [rgb('#5d6168', 140), 2], parent: slab });

  // The desert fills the southeast.
  const desert = land('desert', smooth([[1420, 700], [1500, 676], [1600, 716], [1720, 690], [1900, 716], [1900, 1340], [1290, 1340], [1330, 1230], [1420, 1150], [1396, 1050], [1420, 960], [1386, 870], [1404, 780]]), '#d9a566', '#cb6431');
  folds('dune', desert, '#cb6431', [[1120, [1300, 960], [1430, 925], [1560, 945], [1700, 915], [1900, 950]], [1330, [1200, 1130], [1400, 1105], [1560, 1140], [1720, 1100], [1900, 1130]]]);
  const dunes = [];
  for (let i = 0; i < 26; i++) { const x = 1380 + (i * 97) % 440, y = 700 + i * 25; dunes.push(`M${x} ${y} C${x + 22} ${y - 9} ${x + 50} ${y - 9} ${x + 76} ${y} C${x + 92} ${y + 5} ${x + 106} ${y + 4} ${x + 118} ${y - 1}`); }
  put('texture_dune_crests', place(dunes.join(' '), 0, -2.8), { pen: [rgb('#ffbc66', 81), 3.4], parent: desert });
  put('dunes', dunes, { pen: [rgb('#8c3a17', 125), 2.6], parent: desert });

  // The river comes down from the snow, passes between the farm and the temple and ends in a lake.
  const water = [tube([[792, 596], [748, 640], [728, 700], [742, 770], [716, 850], [722, 930], [760, 1000], [752, 1080], [790, 1150], [850, 1220]], 22, 44), patch(930, 1240, 190, 66, 51, 0.08, 14)];
  for (const part of water) put('bank', part, { fill: '#b9ab78', pen: ['#b9ab78', 15], effects: { bevel: [4, 4, 0.4], outer: [4, 0, 0.3] } });
  for (const part of water) put('river', part, { fill: '#2b87b5', effects: { inner: [8, 0.45] } });
  // Hides the shores where the river runs into the lake.
  put('mouth', tube([[800, 1163], [850, 1220], [900, 1240]], 30, 40), { fill: '#2b87b5' });
  for (const [i, part] of water.entries()) sow('ripples', put('surface', part, { fill: rgb('#2b87b5', 1) }), [690, 620, 440, 680], 28, 7 + i, wave, { pen: [rgb('#d3f0fa', 170), 1.5] });

  region = layer('route', map);
  const road = put('road', tube(ROAD, 44), { fill: '#5d5644' });
  sinkRoad(road);
  wearRoad(road);
  const prints = [];
  for (let i = 0; i < ROAD.length - 1; i++) {
    const [a, b] = [ROAD[i], ROAD[i + 1]], far = Math.hypot(b[0] - a[0], b[1] - a[1]), turn = Math.atan2(b[1] - a[1], b[0] - a[0]);
    for (let d = 14, side = 1; d < far; d += 26, side = -side) {
      const [x, y] = [a[0] + (b[0] - a[0]) * d / far - Math.sin(turn) * 7 * side, a[1] + (b[1] - a[1]) * d / far + Math.cos(turn) * 7 * side];
      if (STOPS.some((s) => Math.hypot(s[0] - x, s[1] - y) < 44) || Math.abs(x - 718) < 38 && y > 800) continue;
      const toe = (f, l, r) => blob(x + Math.cos(turn) * f - Math.sin(turn) * l, y + Math.sin(turn) * f + Math.cos(turn) * l, r, r);
      prints.push(toe(0, 0, 3.4), toe(5.4, -4, 1.6), toe(6.8, 0, 1.6), toe(5.4, 4, 1.6));
    }
  }
  put('paw_prints', prints, { fill: rgb('#cdbf97', 200) });
  // Planks where the road crosses the river.
  const planks = put('bridge', poly([[686, 850], [748, 828], [762, 878], [700, 902]]), { fill: '#9a6a3a', effects: { bevel: [3, 2, 0.6], inner: [3, 0.5], outer: [6, 0, 0.55] } });
  put('bridge_gaps', [0, 1, 2, 3, 4].map((i) => line([[696 + i * 11, 836 - i * 3.6], [716 + i * 11, 906 - i * 3.6]])), { pen: [rgb('#4e3015', 200), 1.8], parent: planks });
  put('rails', [tube([[683, 850], [751, 827]], 7), tube([[697, 904], [765, 881]], 7)], { fill: '#7d5329', effects: SMALL });

  region = layer('scenery', map);
  scenery();
}

/** A small house of the old town, with one lit window. */
function hut(x, y, s, wall, roof) {
  on(x, y, s, () => {
    put('hut', rect(-24, -34, 48, 36, 2), { fill: wall, effects: { bevel: [3, 2, 0.5], inner: [4, 0.5], outer: [6, 0, 0.5] } });
    put('hut_roof', poly([[-30, -32], [30, -32], [20, -58], [-20, -58]]), { fill: roof, pen: [roof, 3], effects: { bevel: [5, 3, 0.6], inner: [4, 0.5], outer: [4, 0, 0.5] } });
    put('hut_door', rect(-15, -20, 11, 21, 2), { fill: '#3a2a26' });
    put('hut_window', rect(3, -23, 13, 13, 2), { fill: '#ffd86b', pen: ['#3a2a26', 1.8] });
  });
}
function boat(x, y, s, hull, cabin) {
  on(x, y, s, () => {
    put('hull', 'M-44 -12 L46 -14 C40 4 30 12 18 12 L-22 12 C-34 10 -42 0 -44 -12 Z', { fill: hull, pen: [DARK, 0.8], effects: { bevel: [5, 3, 0.6], inner: [5, 0.5], outer: [6, 0, 0.5] } });
    put('stripe', 'M-42.5 -7 L43 -9 L41.6 -4 L-40.8 -2 Z', { fill: '#f3ead6' });
    put('cabin', rect(-24, -34, 28, 22, 3), { fill: cabin, effects: WALL });
    put('cabin_window', rect(-18, -29, 15, 9, 2), { fill: '#ffe08a', pen: ['#5b4a3a', 1.2] });
    put('mast', rect(14, -58, 3.5, 46, 1.5), { fill: '#7a5a38', effects: SMALL });
    put('flag', 'M17 -57 L37 -50 L17 -43 Z', { fill: '#f2b938', effects: SMALL });
  });
}

/** Everything that stands on the ground away from the ten places, from the back to the front. */
function scenery() {
  const things = [];
  // Nothing may stand on the road, whether with its foot or with its top.
  const clear = (x, y, far) => ROAD.every((a, i) => { const b = ROAD[i + 1] || a, l = (b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2 || 1, t = Math.max(0, Math.min(1, ((x - a[0]) * (b[0] - a[0]) + (y - a[1]) * (b[1] - a[1])) / l)); return Math.hypot(a[0] + (b[0] - a[0]) * t - x, a[1] + (b[1] - a[1]) * t - y) > far; });
  const many = (paint, list) => list.forEach(([x, y, s, ...more]) => { if (clear(x, y - 6, 30) && clear(x, y - 34 * s, 22 + 14 * s)) things.push([y, () => paint(x, y, s, ...more)]); });
  const [G, L] = ['#2f8a2f', '#45a03a'];
  many(mountain, [[850, 110, 86, 124, '#8893a6'], [1052, 96, 88, 120, '#8893a6'], [950, 180, 118, 176, '#7f8a9e'], [838, 226, 72, 96, '#8c97aa'], [1064, 222, 74, 104, '#8c97aa'], [806, 346, 46, 70, '#93a0b4'], [1000, 338, 58, 80, '#93a0b4'], [742, 620, 46, 50, '#7d8a86'], [1048, 640, 50, 58, '#7d8a86']]);
  many((x, y, s) => pine(x, y, s, '#2a6a54', true), [[782, 372, 0.8], [1062, 384, 0.85], [766, 452, 0.8], [1050, 470, 0.8], [762, 560, 0.75], [1018, 590, 0.85], [806, 626, 0.8], [962, 640, 0.75], [900, 236, 0.7], [1044, 330, 0.75]]);
  many((x, y, s) => pine(x, y, s, '#1f5a48'), [[708, 420, 0.8], [724, 470, 0.7], [1090, 600, 0.95], [1120, 640, 0.85], [1140, 330, 0.95], [1110, 200, 1.05], [1180, 160, 1.1], [1270, 200, 1], [1320, 140, 1.15], [1230, 90, 1.1], [1370, 250, 1.05], [1390, 340, 1], [1150, 60, 1.05], [1400, 60, 1.15], [420, 650, 0.9], [470, 680, 0.8], [600, 640, 0.9], [650, 600, 0.75], [1300, 660, 0.9], [1350, 640, 0.8], [1240, 640, 0.75], [200, 110, 1], [100, 90, 1.05], [30, 100, 1.1], [150, 40, 1.1], [270, 130, 0.95], [60, 20, 1.1]]);
  many((x, y, s) => pine(x, y, s, '#153c40'), [[1400, 470, 0.95], [1420, 390, 1], [1440, 300, 1.05], [1510, 250, 1.1], [1600, 230, 1.1], [1700, 250, 1.1], [1770, 300, 1.15], [1800, 400, 1.1], [1790, 500, 1], [1772, 600, 1.05], [1500, 160, 1.15], [1580, 120, 1.2], [1680, 150, 1.2], [1780, 190, 1.2], [1480, 50, 1.2], [1620, 30, 1.2], [1740, 60, 1.25], [1810, 660, 1]]);
  many(bare_tree, [[1470, 400, 1], [1718, 400, 1.1], [1730, 520, 0.95], [1450, 520, 0.9], [1660, 640, 0.95]]);
  many(tree, [[40, 720, 1, G], [96, 742, 0.95, L], [352, 730, 0.95, G], [392, 706, 0.85, L], [36, 850, 1.05, L], [46, 960, 1.1, G], [116, 1000, 1, L], [340, 960, 0.95, G], [356, 1050, 1.05, L], [60, 1090, 1.15, L], [190, 1070, 1.1, G], [280, 1110, 1.1, L], [120, 1180, 1.2, G], [240, 1210, 1.2, L], [350, 1190, 1.1, G], [30, 1230, 1.2, G], [340, 1270, 1.2, L], [696, 700, 0.8, G], [698, 1010, 0.85, L], [700, 1130, 1, G], [710, 1230, 1.1, L], [1040, 700, 0.85, L], [1068, 740, 0.8, G], [1052, 1010, 0.95, L], [1010, 1050, 1, G], [1120, 1070, 1.05, G], [1190, 1110, 1.1, L], [1280, 1070, 1, G], [1330, 1130, 1.05, L], [1240, 1190, 1.15, G], [1160, 1220, 1.15, L], [1360, 780, 0.8, G], [1372, 960, 0.85, L]]);
  many((x, y, s) => pine(x, y, s, '#2f7a45'), [[762, 742, 0.75], [1030, 850, 0.8], [800, 960, 0.85], [880, 1000, 0.95], [940, 1040, 1], [830, 1060, 0.95], [980, 960, 0.8], [880, 1120, 1], [1000, 1140, 1.05]]);
  many(cactus, [[1444, 800, 0.8], [1640, 790, 0.85], [1780, 780, 1], [1770, 930, 1.05], [1450, 980, 1], [1600, 1000, 1.05], [1710, 1060, 1.15], [1500, 1110, 1.1], [1620, 1180, 1.15], [1470, 1240, 1.1], [1760, 1230, 1.2]]);
  many((x, y, s) => rock(x, y, s, '#a8492a'), [[1760, 850, 1.3], [1420, 910, 0.7], [1510, 1000, 1.1], [1690, 970, 1.4], [1560, 1080, 1.5], [1790, 1140, 1.9], [1400, 1200, 1.3]]);
  many(rock, [[1330, 1010, 0.9, '#a9adb3'], [1080, 1010, 0.8, '#a9adb3'], [820, 1200, 0.9], [1090, 1220, 1], [380, 420, 0.9, '#8d8f86'], [736, 350, 0.9, '#8d8f86']]);
  many(hut, [[40, 236, 0.95, '#5d5878', '#7b3b3f'], [120, 226, 0.95, '#66607e', '#3f4a77'], [204, 244, 0.95, '#5d5878', '#5a3f66'], [282, 272, 0.95, '#66607e', '#7b3b3f'], [50, 330, 1, '#66607e', '#3f4a77'], [34, 430, 1, '#5d5878', '#5a3f66'], [36, 610, 1, '#66607e', '#7b3b3f'], [1100, 430, 0.85, '#665d82', '#3f4a77'], [1334, 424, 0.85, '#665d82', '#7b3b3f']]);
  many(lamp, [[1108, 500, 0.8], [1326, 494, 0.8], [96, 520, 0.9], [386, 520, 0.9], [130, 330, 0.9], [330, 350, 0.9], [440, 440, 0.8], [700, 440, 0.8]]);
  many(boat, [[470, 210, 1.05, '#b23a35', '#e8d9b5'], [700, 170, 0.9, '#2f6f63', '#e8d9b5'], [560, 90, 1.1, '#d08a2c', '#e8d9b5'], [420, 60, 0.85, '#4b4a86', '#e8d9b5']]);
  things.sort((a, b) => a[0] - b[0]).forEach(([, paint]) => paint());
}

// --- the ten places ---
// Each one is drawn around the middle of its front edge, on a canvas of its own.
const PLACE_W = 340, PLACE_H = 300, PLACE_X = 170, PLACE_Y = 236;
const GOLD = '#f2b938', GOLD_EDGE = '#6e4c12', CREAM = '#f3e6c8', NIGHT_WINDOW = '#ffd86b';

function pane(x, y, w, h, frame = '#5b4030', glass = '#bfe3f2') {
  put('window', rect(x, y, w, h, 2), { fill: glass, pen: [frame, 2.4], effects: { inner: [3, 0.5] } });
  put('bars', [line([[x + w / 2, y], [x + w / 2, y + h]]), line([[x, y + h / 2], [x + w, y + h / 2]])], { pen: [frame, 1.6] });
}
function door(x, y, w, h, fill = '#8a5530') {
  put('door', `M${x} ${y} L${x} ${y - h + 6} C${x} ${y - h - 2} ${x + w} ${y - h - 2} ${x + w} ${y - h + 6} L${x + w} ${y} Z`, { fill, pen: [DARK, 1], effects: SMALL });
  put('knob', blob(x + w - 5, y - h * 0.42, 1.6, 1.6), { fill: GOLD });
}
const clipped = (name, parent, texts, look) => put(name, texts, { ...look, parent });
function pumpkin(x, y, s) {
  on(x, y, s, () => {
    for (const [dx, r] of [[-7, 8], [7, 8], [0, 9]]) put('pumpkin', blob(dx, -8, r, 9), { fill: '#ec7f22', effects: { bevel: [4, 3, 0.6], inner: [4, 0.5], outer: [3, 0, 0.5] } });
    put('stalk', rect(-1.8, -21, 4, 7, 1.5), { fill: '#5d7a2e', effects: SMALL });
  });
}
function flower(x, y, fill) {
  put('flower', [0, 1, 2, 3, 4].map((i) => blob(x + Math.cos(i * 1.257) * 3.4, y + Math.sin(i * 1.257) * 3.4, 2.6, 2.6)), { fill, effects: { bevel: [1.4, 1, 0.5], outer: [2, 0, 0.45] } });
  put('flower_heart', blob(x, y, 2, 2), { fill: '#ffe27a' });
}

/** Light that fades out: many thin layers, each a little longer or wider than the one before. */
function beam(x, y, toX, toY, wide, alpha = 14) {
  const far = Math.hypot(toX - x, toY - y), [nx, ny] = [-(toY - y) / far, (toX - x) / far];
  for (let i = 1; i <= 9; i++) {
    const t = i / 9, w = 3 + (wide - 3) * t, [ex, ey] = [x + (toX - x) * t, y + (toY - y) * t];
    put('beam', poly([[x + nx * 3, y + ny * 3], [x - nx * 3, y - ny * 3], [ex - nx * w, ey - ny * w], [ex + nx * w, ey + ny * w]]), { fill: rgb('#fff0b0', alpha) });
  }
}
function glow(x, y, rx, ry, alpha = 7) {
  for (let i = 1; i <= 9; i++) put('glow', blob(x, y, rx * i / 9, ry * i / 9), { fill: rgb('#ffd86b', alpha) });
}

function garden() {
  // The old lady's cheese shop: its roof is a slab of cheese.
  put('fence', [...Array.from({ length: 21 }, (_, i) => `M${-134 + i * 13.4 - 3.6} -8 L${-134 + i * 13.4 - 3.6} -30 L${-134 + i * 13.4} -36 L${-134 + i * 13.4 + 3.6} -30 L${-134 + i * 13.4 + 3.6} -8 Z`)], { fill: '#f7f1e4', effects: SMALL });
  put('fence_rail', [rect(-138, -26, 276, 4), rect(-138, -15, 276, 4)], { fill: '#e6dcc8', effects: SMALL });
  put('wall', rect(-72, -76, 144, 78, 5), { fill: CREAM, pen: [DARK, 0.8], effects: WALL });
  const roof = put('cheese_roof', 'M-88 -72 L88 -72 C94 -72 95 -78 92 -82 L66 -136 C64 -140 61 -142 56 -142 L-50 -142 C-55 -142 -58 -140 -60 -136 L-92 -82 C-95 -78 -94 -72 -88 -72 Z', { fill: '#f9d62e', pen: ['#8a6a10', 1], effects: { bevel: [8, 5, 0.65], inner: [8, 0.5], outer: [7, 0, 0.55] } });
  for (const [x, y, r] of [[-52, -98, 10], [-14, -122, 8], [22, -96, 12], [58, -118, 7], [-26, -84, 5], [66, -86, 6], [40, -132, 5], [-48, -128, 5]]) put('hole', blob(x, y, r, r * 0.85), { fill: '#d2a414', parent: roof, effects: { inner: [5, 0.7], bevel: [1.5, 1, 0.4] } });
  put('chimney', rect(34, -166, 18, 32, 2), { fill: '#b9583f', effects: WALL });
  put('chimney_top', rect(31, -170, 24, 7, 2), { fill: '#8f4030', effects: SMALL });
  pane(-60, -44, 58, 30, '#7a4a2c', '#ffeeb0');
  put('cheeses', [blob(-46, -20, 8, 5), blob(-28, -20, 8, 5), blob(-13, -21, 7, 6)], { fill: '#f2b62a', effects: SMALL });
  door(22, 1, 30, 48, '#3f8f86');
  const awning = put('awning', 'M-70 -70 L64 -70 L72 -52 C68 -45 58 -45 54 -51 C50 -45 38 -45 34 -51 C30 -45 18 -45 14 -51 C10 -45 -2 -45 -6 -51 C-10 -45 -22 -45 -26 -51 C-30 -45 -42 -45 -46 -51 C-50 -45 -62 -45 -66 -51 C-70 -46 -76 -47 -78 -52 Z', { fill: '#fbf6ea', pen: [DARK, 0.7], effects: { bevel: [4, 3, 0.5], outer: [6, 0, 0.55] } });
  clipped('stripes', awning, [-68, -28, 12, 52].map((x) => poly([[x, -72], [x + 19, -72], [x + 21, -44], [x - 1, -44]])), { fill: '#d8393a' });
  for (const [x, y, c] of [[-108, 4, '#e8508a'], [-94, 10, '#f4f0ff'], [-120, 14, '#8f6be0'], [-84, 0, '#f4f0ff'], [88, 6, '#e8508a'], [104, 0, '#8f6be0'], [116, 11, '#f4f0ff'], [98, 14, '#ffb03a'], [-104, 20, '#ffb03a']]) flower(x, y, c);
}

function farm() {
  const silo = put('silo', rect(66, -124, 42, 126, 6), { fill: '#c5cad3', pen: [DARK, 0.8], effects: WALL });
  clipped('texture_satin', silo, [rect(73, -125, 4, 130), rect(79, -125, 9, 130)], { fill: rgb('#ffffff', 82) });
  clipped('texture_steel', silo, rect(97, -125, 6, 130), { fill: rgb('#445070', 39) });
  put('silo_bands', [-98, -72, -46, -20].map((y) => line([[67, y], [107, y]])), { pen: [rgb('#6d7482', 180), 2] });
  put('silo_top', 'M62 -120 C62 -152 112 -152 112 -120 Z', { fill: '#a83a32', effects: ROOF });
  const barn = put('barn', poly([[-74, 2], [-74, -62], [-56, -100], [-8, -128], [40, -100], [58, -62], [58, 2]]), { fill: '#bf342c', pen: [DARK, 0.8], effects: WALL });
  clipped('texture_weathering', barn, [-55, -22, 0, 33].map((x) => rect(x, -138, 11, 144)), { fill: rgb('#ffb35a', 32) });
  clipped('texture_plank_lips', barn, Array.from({ length: 12 }, (_, i) => rect(-65 + i*11, -138, 1.6, 144)), { fill: rgb('#ffdc9d', 39) });
  clipped('planks', barn, Array.from({ length: 12 }, (_, i) => line([[-66 + i * 11, -140], [-66 + i * 11, 6]])), { pen: [rgb('#6f1712', 130), 1.4] });
  put('eaves', tube([[-84, -54], [-62, -103], [-8, -135], [46, -103], [68, -54]].flatMap((p, i, l) => i ? [[(p[0] * 2 + l[i - 1][0]) / 3, (p[1] * 2 + l[i - 1][1]) / 3], p] : [p]), 13), { fill: '#5e3a34', effects: ROOF });
  put('loft', rect(-23, -98, 30, 24, 3), { fill: '#3d211b', pen: [CREAM, 3.2] });
  put('hay', smooth([[-20, -76], [-16, -86], [-6, -89], [4, -85], [6, -76]]), { fill: '#eec04a', effects: SMALL });
  put('barn_door', rect(-38, -56, 60, 58, 2), { fill: '#9c251f', pen: [CREAM, 3.4], effects: { inner: [3, 0.5] } });
  put('cross', [line([[-8, -56], [-8, 2]]), line([[-38, -56], [-8, 2]]), line([[-8, -56], [-38, 2]]), line([[-8, -56], [22, 2]]), line([[22, -56], [-8, 2]])], { pen: [CREAM, 2.6] });
  for (const [x, y] of [[-112, 0], [-96, 6]]) { put('bale', rect(x - 18, y - 20, 36, 21, 5), { fill: '#e5b23c', effects: { bevel: [4, 3, 0.6], inner: [4, 0.5], outer: [4, 0, 0.5] } }); put('twine', [line([[x - 7, y - 20], [x - 7, y + 1]]), line([[x + 7, y - 20], [x + 7, y + 1]])], { pen: ['#8a5f1c', 1.5] }); }
  for (const [x, y, s] of [[46, 8, 1], [72, 14, 1.25], [98, 7, 0.95], [-56, 14, 1.05], [-132, 14, 0.9]]) pumpkin(x, y, s);
}

function temple() {
  put('steps', [rect(-92, -12, 184, 16, 3)], { fill: '#a9a79c', pen: [DARK, 0.6], effects: WALL });
  put('steps_2', rect(-84, -22, 168, 13, 3), { fill: '#bcbab0', effects: SMALL });
  put('hall', rect(-66, -66, 132, 46, 2), { fill: '#efe4cb', effects: WALL });
  put('screens', [-60, 38].map((x) => rect(x, -58, 22, 34)), { fill: '#fff7dc', pen: ['#6b3b22', 1.8] });
  put('hall_door', rect(-22, -60, 44, 40, 1), { fill: '#4a2519', pen: ['#8a2f22', 2.4] });
  put('columns', [-68, -31, 25, 62].map((x) => rect(x, -68, 7, 48, 2)), { fill: '#c23a2c', effects: SMALL });
  const roof = (y, w, h, top) => {
    const r = put('temple_roof', `M${-w} ${y - 4} C${-w * 0.78} ${y - 6} ${-top * 1.25} ${y - h * 0.6} ${-top} ${y - h} L${top} ${y - h} C${top * 1.25} ${y - h * 0.6} ${w * 0.78} ${y - 6} ${w} ${y - 4} C${w * 1.03} ${y - 2} ${w} ${y + 5} ${w * 0.95} ${y + 4} C${w * 0.6} ${y + 1} ${-w * 0.6} ${y + 1} ${-w * 0.95} ${y + 4} C${-w} ${y + 5} ${-w * 1.03} ${y - 2} ${-w} ${y - 4} Z`, { fill: '#2f6f78', pen: [DARK, 0.8], effects: ROOF });
    const courses = [9, 19, 28].map((d) => `M${-w} ${y-d-6} C${-w*.65} ${y-d+3} ${w*.65} ${y-d+3} ${w} ${y-d-6}`);
    clipped('texture_tile_lips', r, courses, { pen: [rgb('#092435', 110), 1.5] });
    clipped('texture_glaze', r, place(courses.join(' '), 0, -1.6), { pen: [rgb('#81e1de', 97), 1.6] });
    clipped('tiles', r, Array.from({ length: 19 }, (_, i) => { const u = (i - 9) / 9; return `M${u * top} ${y - h} C${u * top * 1.3} ${y - h * 0.5} ${u * w * 0.8} ${y - 4} ${u * w} ${y + 6}`; }), { pen: [rgb('#143c44', 150), 1.8] });
    put('ridge', rect(-top - 5, y - h - 5, top * 2 + 10, 7, 3), { fill: GOLD, pen: [GOLD_EDGE, 0.8], effects: SMALL });
  };
  roof(-62, 104, 36, 56);
  put('tower', rect(-38, -128, 76, 30, 2), { fill: '#efe4cb', effects: WALL });
  put('tower_columns', [-40, -13, 7, 34].map((x) => rect(x, -128, 6, 30, 2)), { fill: '#c23a2c', effects: SMALL });
  roof(-124, 74, 34, 26);
  put('finial', [rect(-2.5, -178, 5, 18, 2), blob(0, -180, 5.5, 5.5)], { fill: GOLD, pen: [GOLD_EDGE, 0.8], effects: SMALL });
  // Gate and stone lantern
  on(120, 10, 0.95, () => {
    put('gate_posts', [rect(-20, -56, 7, 58, 2), rect(13, -56, 7, 58, 2)], { fill: '#d2402e', effects: SMALL });
    put('gate_beam', rect(-24, -46, 48, 6, 2), { fill: '#d2402e', effects: SMALL });
    put('gate_top', 'M-34 -66 C-18 -60 18 -60 34 -66 L32 -56 C18 -52 -18 -52 -32 -56 Z', { fill: '#a92c20', pen: [DARK, 0.7], effects: SMALL });
  });
  on(-106, 6, 1, () => {
    put('lantern', [rect(-10, -5, 20, 6, 2), rect(-4, -20, 8, 17, 2), rect(-9, -34, 18, 14, 3)], { fill: '#a3a59c', effects: SMALL });
    put('lantern_light', rect(-4, -31, 8, 8, 1), { fill: '#ffd86b' });
    put('lantern_top', 'M-16 -33 C-8 -36 -4 -41 0 -46 C4 -41 8 -36 16 -33 Z', { fill: '#8a8c84', effects: SMALL });
  });
}

function site() {
  // Crane behind the house
  const lattice = (x, y, w, h, n, flat) => {
    put('lattice', [rect(x, y, flat ? w : 4, flat ? 4 : h, 1), rect(flat ? x : x + w - 4, flat ? y + h - 4 : y, flat ? w : 4, flat ? 4 : h, 1)], { fill: '#f0b323', pen: [DARK, 0.6], effects: SMALL });
    put('braces', Array.from({ length: n }, (_, i) => flat ? line([[x + w * i / n, y + (i % 2 ? h - 2 : 2)], [x + w * (i + 1) / n, y + (i % 2 ? 2 : h - 2)]]) : line([[x + (i % 2 ? w - 2 : 2), y + h * i / n], [x + (i % 2 ? 2 : w - 2), y + h * (i + 1) / n]])), { pen: ['#d6951a', 2.4] });
  };
  lattice(84, -176, 20, 178, 10, false);
  lattice(-74, -190, 196, 14, 14, true);
  put('crane_cab', rect(80, -178, 28, 26, 4), { fill: '#f0b323', pen: [DARK, 0.8], effects: WALL });
  put('crane_window', rect(85, -173, 14, 12, 2), { fill: '#bfe3f2', pen: ['#5b4030', 1.2] });
  put('weight', rect(108, -192, 26, 28, 3), { fill: '#7d8288', effects: WALL });
  put('cable', line([[-46, -178], [-46, -140]]), { pen: ['#2c2c30', 1.8] });
  put('load', [rect(-62, -140, 32, 7, 1), rect(-60, -132, 28, 7, 1), rect(-62, -124, 32, 7, 1)], { fill: '#b5743c', effects: SMALL });
  // The house: slabs, pillars and the first walls
  put('back_wall', rect(-66, -100, 128, 100, 1), { fill: '#565b63', effects: { inner: [10, 0.5] } });
  put('bricks_left', rect(-66, -46, 48, 46, 1), { fill: '#b9623e', effects: { bevel: [3, 2, 0.4] } });
  const brick = [];
  for (let j = 0; j < 6; j++) { brick.push(line([[-66, -46 + j * 7.7], [-18, -46 + j * 7.7]])); for (let i = 0; i < 4; i++) brick.push(line([[-62 + i * 13 + (j % 2) * 6, -46 + j * 7.7], [-62 + i * 13 + (j % 2) * 6, -38.3 + j * 7.7]])); }
  put('mortar', brick, { pen: [rgb('#f0d5b8', 170), 1.2] });
  put('bricks_up', poly([[14, -96], [14, -74], [30, -74], [30, -66], [46, -66], [46, -58], [62, -58], [62, -52], [0, -52], [0, -96]]), { fill: '#b9623e', effects: { bevel: [3, 2, 0.4] } });
  put('pillars', [-70, -18, 4, 58].flatMap((x) => [rect(x, -46, 9, 48), rect(x, -98, 9, 46)]), { fill: '#c4c7cb', effects: SMALL });
  put('floors', [rect(-78, -54, 152, 10, 1), rect(-78, -106, 152, 10, 1), rect(-78, -3, 152, 8, 1)], { fill: '#d3d6da', pen: [DARK, 0.7], effects: WALL });
  put('rods', [-62, -44, -26, 10, 28, 48].map((x) => line([[x, -106], [x, -122]])), { pen: ['#8a4a2c', 2.2] });
  put('ladder', [line([[24, 4], [34, -52]]), line([[36, 4], [46, -52]]), ...[0, 1, 2, 3, 4, 5].map((i) => line([[25.5 + i * 1.6, -5 - i * 8.6], [37.5 + i * 1.6, -5 - i * 8.6]]))], { pen: ['#e0a94e', 2.6], effects: { outer: [3, 0, 0.5] } });
  // Mixer, cones and a heap of sand
  put('heap', smooth([[-164, -10], [-150, -30], [-132, -39], [-114, -28], [-96, -10], [-130, -5]]), { fill: '#d8bd7e', effects: { bevel: [7, 5, 0.5], inner: [7, 0.5], outer: [5, 0, 0.45] } });
  on(-108, 2, 1, () => {
    put('mixer_legs', [line([[-14, 0], [-4, -20]]), line([[14, 0], [4, -20]])], { pen: ['#3c3f46', 4] });
    put('wheel', blob(-13, 0, 6, 6), { fill: '#2c2e34', effects: SMALL });
    put('mixer', 'M-20 -20 L-10 -44 L12 -50 L22 -34 L16 -14 L-6 -8 Z', { fill: '#e8772a', pen: [DARK, 0.8], effects: WALL });
    put('mixer_mouth', blob(3, -46, 12, 5, -15), { fill: '#3a2a22', pen: ['#b5521a', 2] });
  });
  for (const [x, y] of [[-78, 10], [112, -6]]) { put('cone', `M${x - 9} ${y} L${x - 2} ${y - 20} L${x + 2} ${y - 20} L${x + 9} ${y} Z`, { fill: '#f2682a', effects: SMALL }); put('cone_band', poly([[x - 6.2, y - 8], [x - 4.4, y - 13], [x + 4.4, y - 13], [x + 6.2, y - 8]]), { fill: '#fff6ea' }); put('cone_foot', rect(x - 12, y - 2, 24, 5, 2), { fill: '#d4531a', effects: SMALL }); }
}

function diner() {
  put('sign_pole', rect(98, -120, 7, 122, 2), { fill: '#7d8794', effects: SMALL });
  put('sign', 'M66 -166 L128 -166 C136 -166 138 -160 138 -154 L138 -132 C138 -124 134 -120 128 -120 L66 -120 L44 -143 Z', { fill: '#e23f4a', pen: ['#ffe9a0', 3], effects: { bevel: [5, 4, 0.6], outer: [7, 0, 0.5] } });
  put('bulbs', [[60, -143], [70, -158], [84, -158], [98, -158], [112, -158], [126, -158], [70, -128], [84, -128], [98, -128], [112, -128], [126, -128]].map(([x, y]) => blob(x, y, 2.4, 2.4)), { fill: '#fff3b8' });
  put('sign_cup', ['M84 -151 L108 -151 L105 -136 C104 -133 88 -133 87 -136 Z', tube([[107, -148], [115, -147], [113, -139], [106, -139]], 3)], { fill: '#fff8ea' });
  // The pie on the roof
  put('pie_tin', 'M-64 -92 L36 -92 L26 -72 L-54 -72 Z', { fill: '#b9c1cb', pen: [DARK, 0.7], effects: WALL });
  const pie = put('pie', smooth([[-68, -92], [-58, -106], [-36, -116], [-14, -119], [8, -116], [30, -106], [40, -92], [-14, -87]]), { fill: '#dc9a45', pen: ['#7a4a17', 0.9], effects: { bevel: [9, 7, 0.6], inner: [8, 0.5], outer: [6, 0, 0.5] } });
  clipped('texture_crimp', pie, Array.from({ length: 16 }, (_, i) => blob(-66 + i*7, -93, 3.9, 2.6, -18)),
    { fill: '#df9740', effects: { bevel: [1.75, 1, .55], outer: [1.5, 0, .39] } });
  put('cuts', [[-34, -104, 18], [-14, -106, 0], [6, -104, -18]].map(([x, y, a]) => blob(x, y, 2.6, 7, a)), { fill: '#a01f3a', effects: { inner: [2, 0.5] } });
  put('steam', [-34, -14, 6].map((x) => `M${x} -126 C${x - 8} -134 ${x + 8} -140 ${x} -150`), { pen: [rgb('#ffffff', 150), 3.2] });
  put('roof', rect(-96, -76, 184, 14, 6), { fill: '#35b3ab', material: 'paint', pen: [DARK, 0.8], effects: ROOF });
  const body = put('body', rect(-90, -64, 172, 66, 14), { fill: '#d3dae2', pen: [DARK, 0.9], effects: WALL });
  clipped('texture_chrome', body, [rect(-94, -57, 182, 4), rect(-94, -30, 182, 6), rect(-94, -6, 182, 2)], { fill: rgb('#ffffff', 115) });
  clipped('texture_horizon', body, rect(-94, -24, 182, 3), { fill: rgb('#596786', 92) });
  clipped('bands', body, [rect(-94, -20, 190, 5), rect(-94, -11, 190, 5)], { fill: '#e23f4a' });
  for (const x of [-80, -54, 26, 52]) put('window', rect(x, -54, 22, 26, 3), { fill: '#ffe9a0', pen: ['#5b6472', 2.2], effects: { inner: [4, 0.5] } });
  put('door', rect(-22, -54, 38, 56, 3), { fill: '#35b3ab', material: 'paint', pen: ['#5b6472', 2], effects: SMALL });
  put('door_glass', [rect(-17, -48, 12, 28, 2), rect(-1, -48, 12, 28, 2)], { fill: '#ffe9a0' });
  put('steps', rect(-28, 0, 50, 7, 2), { fill: '#9aa2ad', effects: SMALL });
  on(-122, 10, 1.15, () => cactus(0, 0, 1));
  on(-96, 14, 0.7, () => rock(0, 0, 1, '#a8492a'));
  on(126, 14, 0.8, () => cactus(0, 0, 1));
}

function manor() {
  const spire = (x, y, w, h) => { put('spire', `M${x - w} ${y} C${x - w * 0.4} ${y - h * 0.35} ${x - 3} ${y - h * 0.7} ${x} ${y - h} C${x + 3} ${y - h * 0.7} ${x + w * 0.4} ${y - h * 0.35} ${x + w} ${y} C${x + w * 0.4} ${y + 4} ${x - w * 0.4} ${y + 4} ${x - w} ${y} Z`, { fill: '#3a3558', pen: ['#17142a', 0.9], effects: ROOF }); put('weathervane', [rect(x - 0.9, y - h - 12, 1.8, 14), blob(x, y - h - 13, 2.6, 2.6)], { fill: '#8a7a4a' }); };
  const lit = (x, y, w = 13, h = 22) => put('lit_window', `M${x} ${y} L${x} ${y - h + 7} C${x} ${y - h - 2} ${x + w} ${y - h - 2} ${x + w} ${y - h + 7} L${x + w} ${y} Z`, { fill: NIGHT_WINDOW, pen: ['#2a2440', 2.2], effects: { outer: [2, 0, 0.3] } });
  glow(0, -46, 150, 96);
  // Stagger the courses on the same 9-unit rise as the tower cornerstones.
  const roll = dice(625);
  function courses(wall, from, to, rows) {
    const pale = [], dark = [];
    for (let j = 0; j < rows; j++) {
      for (let x = from - (j % 2)*9; x < to; x += 18) {
        const tone = roll();
        if (tone < .28) continue;
        (tone < .63 ? pale : dark).push(rect(x, -9*(j+1), 16.6, 7.6, 1.2));
      }
    }
    clipped('texture_limestone', wall, pale, { fill: rgb('#d6d1f0', 23) });
    clipped('texture_slate', wall, dark, { fill: rgb('#3b3059', 26) });
  }
  const wing = put('wing', rect(-84, -74, 168, 76, 2), { fill: '#6a6285', pen: ['#17142a', 0.8], effects: WALL });
  courses(wing, -84, 84, 9);
  put('wing_roof', poly([[-92, -72], [92, -72], [74, -104], [-74, -104]]), { fill: '#3a3558', pen: ['#17142a', 1], effects: ROOF });
  const left = put('left_tower', rect(-98, -112, 38, 114, 2), { fill: '#776e94', pen: ['#17142a', 0.8], effects: WALL });
  const right = put('right_tower', rect(60, -112, 38, 114, 2), { fill: '#776e94', pen: ['#17142a', 0.8], effects: WALL });
  for (const [tower, x] of [[left, -98], [right, 60]]) {
    courses(tower, x, x + 38, 13);
    const blocks = Array.from({ length: 12 }, (_, i) => {
      const width = i % 2 ? 8 : 12;
      return [rect(x, -108 + 9*i, width, 7.6, 1), rect(x+38-width, -108 + 9*i, width, 7.6, 1)];
    }).flat();
    clipped('texture_cornerstones', tower, blocks, { fill: rgb('#c5bedc', 60), effects: { bevel: [1, 1, .32] } });
  }
  spire(-79, -110, 27, 56); spire(79, -110, 27, 56);
  const middle = put('middle', poly([[-34, 2], [-34, -112], [0, -144], [34, -112], [34, 2]]), { fill: '#7d749b', pen: ['#17142a', 0.8], effects: WALL });
  courses(middle, -34, 34, 16);
  put('gable', tube([[-43, -106], [-21, -128], [0, -149], [21, -128], [43, -106]], 9), { fill: '#3a3558', effects: ROOF });
  put('round_window', blob(0, -112, 9, 9), { fill: NIGHT_WINDOW, pen: ['#2a2440', 2.2] });
  put('round_bars', [line([[0, -121], [0, -103]]), line([[-9, -112], [9, -112]])], { pen: ['#2a2440', 1.6] });
  for (const [x, y] of [[-85, -76], [72, -76], [-85, -34], [72, -34], [-54, -38], [41, -38], [-22, -66], [9, -66]]) lit(x, y);
  door(-14, 2, 28, 42, '#4a2a35');
  put('stairs', [rect(-22, 0, 44, 6, 2), rect(-28, 5, 56, 6, 2)], { fill: '#8f8aa3', effects: SMALL });
  const iron = [];
  for (const side of [-1, 1]) for (let i = 0; i < 8; i++) { const x = side * (44 + i * 13); iron.push(`M${x - 1.6} 16 L${x - 1.6} -8 L${x} -13 L${x + 1.6} -8 L${x + 1.6} 16 Z`); }
  put('railing', [...iron, rect(-138, -4, 97, 2.4), rect(41, -4, 97, 2.4), rect(-138, 9, 97, 2.4), rect(41, 9, 97, 2.4)], { fill: '#565c86', effects: { outer: [2, 0, 0.5] } });
  // Fog
  for (const [x, y, rx, ry, a] of [[-96, 8, 60, 13, 60], [-60, 20, 74, 12, 70], [70, 12, 72, 13, 60], [104, 22, 56, 11, 70], [10, 26, 90, 9, 55], [-110, -46, 46, 9, 40], [104, -56, 50, 9, 40]]) { put('fog', blob(x, y, rx, ry), { fill: rgb('#c9dcea', a * 0.55) }); put('fog', blob(x, y, rx * 0.75, ry * 0.65), { fill: rgb('#dbe9f3', a * 0.7) }); }
}

function theater() {
  beam(-104, -10, -142, -210, 28);
  beam(104, -10, 142, -210, 28);
  put('house', rect(-86, -108, 172, 110, 3), { fill: '#e6c98f', pen: [DARK, 0.9], effects: WALL });
  put('attic', rect(-94, -118, 188, 14, 3), { fill: '#f1dcae', pen: [DARK, 0.7], effects: SMALL });
  put('pediment', poly([[-74, -116], [74, -116], [0, -158]]), { fill: '#f1dcae', pen: [DARK, 0.9], effects: ROOF });
  on(0, -131, 1, () => {
    put('mask_glad', 'M-26 -10 C-18 -13 -8 -13 -2 -10 C-1 2 -7 13 -14 13 C-21 13 -27 2 -26 -10 Z', { fill: '#fffaf0', pen: ['#6b4a1e', 1.2], effects: SMALL });
    put('mask_sad', 'M2 -10 C8 -13 18 -13 26 -10 C27 2 21 13 14 13 C7 13 1 2 2 -10 Z', { fill: '#c9a4e8', pen: ['#6b4a1e', 1.2], effects: SMALL });
    put('faces', ['M-21 -3 L-17 -3', 'M-11 -3 L-7 -3', 'M-20 3 C-17 9 -11 9 -8 3', 'M7 -3 L11 -3', 'M17 -3 L21 -3', 'M8 8 C11 3 17 3 20 8'], { pen: ['#3a2418', 1.9] });
  });
  // The stage seen through the open front
  const stage = put('stage', rect(-54, -84, 108, 86, 2), { fill: '#3a1a2c', pen: [GOLD, 3.2], effects: { inner: [8, 0.6] } });
  clipped('spot', stage, blob(0, -8, 36, 10), { fill: rgb('#ffe9a0', 150) });
  clipped('boards', stage, rect(-60, -12, 120, 20), { fill: '#a8703c' });
  for (const side of [-1, 1]) {
    const c = clipped('curtain', stage, `M${side * 58} -90 L${side * 6} -90 C${side * 12} -62 ${side * 26} -44 ${side * 40} -36 C${side * 34} -22 ${side * 38} -8 ${side * 42} 4 L${side * 58} 4 Z`, { fill: '#c92338', effects: { bevel: [5, 4, 0.6], inner: [5, 0.5], outer: [5, 0, 0.5] } });
    put('folds', [18, 28, 38, 48].map((x) => `M${side * x} -90 C${side * (x + 2)} -66 ${side * (x + 5)} -50 ${side * (x + 8)} -34`), { pen: [rgb('#7a0f20', 150), 2], parent: c });
  }
  put('valance', 'M-56 -84 L56 -84 L56 -74 C48 -64 38 -64 32 -73 C24 -63 12 -63 6 -73 C2 -65 -4 -65 -8 -73 C-14 -63 -26 -63 -32 -73 C-38 -64 -48 -64 -56 -74 Z', { fill: '#a81a2e', pen: [GOLD, 1.4], effects: SMALL });
  put('columns', [-80, -66, 58, 72].map((x) => rect(x, -102, 9, 102, 2)), { fill: '#fbeed0', effects: SMALL });
  put('marquee', rect(-92, -106, 184, 14, 5), { fill: '#c92338', pen: [DARK, 0.8], effects: WALL });
  put('bulbs', Array.from({ length: 15 }, (_, i) => blob(-84 + i * 12, -99, 2.6, 2.6)), { fill: '#fff3b8', effects: { outer: [2, 0.2, 0.3] } });
  put('carpet', poly([[-20, 0], [20, 0], [27, 42], [-27, 42]]), { fill: '#c01e33', pen: [GOLD, 1.6], effects: { bevel: [2, 2, 0.4], outer: [3, 0, 0.4] } });
  for (const [x, y] of [[-32, 10], [-38, 32], [32, 10], [38, 32]]) put('stand', [rect(x - 1.8, y - 20, 3.6, 20, 1), blob(x, y - 21, 3.4, 3.4), blob(x, y, 5, 2.4)], { fill: GOLD, pen: [GOLD_EDGE, 0.7], effects: SMALL });
  put('ropes', ['M-32 -9 C-34 2 -37 6 -38 12', 'M32 -9 C34 2 37 6 38 12'], { pen: ['#8e1a3a', 3] });
  for (const x of [-104, 104]) put('spotlight', [rect(x - 9, -14, 18, 12, 4), rect(x - 4, -4, 8, 8, 1)], { fill: '#2e3040', effects: SMALL });
}

function lodge() {
  for (const [x, y, s] of [[-128, -30, 1], [-104, -10, 0.85], [126, -26, 1.05]]) pine(x, y, s, '#2a6a54', true);
  put('smoke', [blob(40, -168, 9, 8), blob(48, -184, 12, 10), blob(42, -204, 15, 12)], { fill: rgb('#f4f7fb', 170), effects: { bevel: [5, 5, 0.3] } });
  put('chimney', rect(30, -158, 20, 88, 2), { fill: '#8d8f98', pen: [DARK, 0.7], effects: WALL });
  const front = put('front', poly([[-78, 2], [0, -138], [78, 2]]), { fill: '#a96b38', pen: [DARK, 0.8], effects: WALL });
  clipped('texture_log_lips', front, Array.from({ length: 12 }, (_, i) => rect(-90, -6.8 - i*11, 180, 2)),
    { fill: rgb('#ffdf89', 58) });
  clipped('logs', front, Array.from({ length: 12 }, (_, i) => line([[-90, -8 - i * 11], [90, -8 - i * 11]])), { pen: [rgb('#5a3214', 150), 2] });
  put('big_window', poly([[-23, -62], [-23, -78], [0, -106], [23, -78], [23, -62]]), { fill: NIGHT_WINDOW, pen: ['#5a3214', 2.8] });
  put('window_bars', [line([[0, -104], [0, -62]]), line([[-23, -78], [23, -78]])], { pen: ['#5a3214', 2] });
  put('balcony', rect(-42, -62, 84, 7, 2), { fill: '#7a4a24', effects: SMALL });
  put('balusters', Array.from({ length: 9 }, (_, i) => rect(-39 + i * 9.2, -74, 3.4, 13, 1)), { fill: '#7a4a24', effects: SMALL });
  put('balcony_rail', rect(-42, -78, 84, 5, 2), { fill: '#8f5a2e', effects: SMALL });
  door(-13, 2, 26, 42, '#7a3a24');
  pane(-46, -36, 22, 20, '#5a3214', NIGHT_WINDOW); pane(24, -36, 22, 20, '#5a3214', NIGHT_WINDOW);
  for (const side of [-1, 1]) put('snow_roof', smooth([[0, -158], [side * 14, -146], [side * 58, -66], [side * 98, 0], [side * 96, 12], [side * 82, 10], [side * 70, -8], [side * 34, -72], [0, -132], [side * -4, -148]]), { fill: '#f3f8ff', pen: ['#8ba6c4', 0.8], effects: { bevel: [7, 6, 0.55], inner: [6, 0.5], outer: [6, 0, 0.5] } });
  put('ridge_snow', blob(0, -150, 12, 10), { fill: '#f3f8ff', effects: { bevel: [5, 5, 0.4] } });
  // Skis in the snow and a snowman
  put('skis', [tube([[-96, 6], [-88, -48], [-92, -58]], 6, 5), tube([[-84, 6], [-94, -46], [-90, -57]], 6, 5)], { fill: '#e23f4a', effects: SMALL });
  on(108, 12, 1, () => {
    for (const [y, r] of [[-10, 14], [-30, 10]]) put('snowball', blob(0, y, r, r * 0.95), { fill: '#fbfdff', effects: { bevel: [5, 5, 0.5], inner: [5, 0.5], outer: [4, 0, 0.45] } });
    put('snow_ears', [poly([[-9, -35], [-7, -47], [-1, -39]]), poly([[9, -35], [7, -47], [1, -39]])], { fill: '#fbfdff', effects: SMALL });
    put('coal', [blob(-3.6, -32, 1.4, 1.4), blob(3.6, -32, 1.4, 1.4), blob(0, -12, 1.5, 1.5), blob(0, -6, 1.5, 1.5)], { fill: '#24262e' });
    put('carrot', poly([[-1, -29], [10, -26.5], [-1, -26]]), { fill: '#f08a2a' });
  });
}

function harbor() {
  // Lighthouse
  beam(-92, -174, -168, -174, 22, 18);
  beam(-92, -174, 40, -174, 30, 18);
  const tower = put('lighthouse', poly([[-114, 2], [-105, -158], [-79, -158], [-70, 2]]), { fill: '#f6f0e4', pen: [DARK, 0.8], effects: WALL });
  clipped('bands', tower, [rect(-120, -132, 60, 26), rect(-120, -80, 60, 26), rect(-120, -28, 60, 26)], { fill: '#d23a36' });
  put('gallery', rect(-111, -163, 38, 7, 2), { fill: '#3a4456', effects: SMALL });
  put('lantern', rect(-102, -184, 20, 22, 3), { fill: '#ffe27a', pen: ['#3a4456', 2.4], effects: { outer: [4, 0.3, 0.3] } });
  put('lantern_top', 'M-107 -183 C-104 -196 -80 -196 -77 -183 Z', { fill: '#d23a36', effects: ROOF });
  door(-100, 2, 16, 26, '#5b3a26');
  // Fishermen's hall
  const hall = put('hall', poly([[-44, 2], [-44, -66], [16, -106], [76, -66], [76, 2]]), { fill: '#3f7f9a', material: 'shed', pen: [DARK, 0.8], effects: WALL });
  clipped('boards', hall, Array.from({ length: 11 }, (_, i) => line([[-50, -6 - i * 10], [80, -6 - i * 10]])), { pen: [rgb('#1d4a60', 140), 1.6] });
  put('hall_roof', tube([[-55, -57], [-20, -82], [16, -109], [52, -82], [87, -57]], 13), { fill: '#54443c', effects: ROOF });
  on(16, -76, 1, () => {
    put('fish_sign', ['M-19 0 C-12 -10 6 -10 13 0 C6 10 -12 10 -19 0 Z', poly([[10, 0], [23, -9], [23, 9]])], { fill: '#f6f0e4', pen: ['#1d3a4c', 1.4], effects: SMALL });
    put('fish_eye', blob(-10, -2, 1.9, 1.9), { fill: '#1d3a4c' });
  });
  put('gate', rect(-14, -48, 60, 50, 2), { fill: '#22303c', pen: ['#e9dcc0', 3], effects: { inner: [6, 0.6] } });
  pane(54, -42, 14, 18, '#e9dcc0', NIGHT_WINDOW); pane(-38, -42, 14, 18, '#e9dcc0', NIGHT_WINDOW);
  // Crates of fish
  const crate = (x, y) => {
    put('fish', [blob(x - 8, y - 19, 7, 3.4, -30), blob(x + 1, y - 21, 7, 3.4, 15), blob(x + 9, y - 19, 6, 3.2, 40)], { fill: '#a9c4d6', effects: SMALL });
    put('crate', rect(x - 17, y - 18, 34, 19, 2), { fill: '#c08a4c', pen: [DARK, 0.7], effects: SMALL });
    put('slats', [line([[x - 17, y - 11.5], [x + 17, y - 11.5]]), line([[x - 17, y - 5], [x + 17, y - 5]])], { pen: [rgb('#6b4318', 190), 1.5] });
  };
  crate(8, -4); crate(27, 1); crate(98, -4); crate(121, -2); crate(110, -21);
  put('barrel', [rect(-60, -26, 20, 28, 6)], { fill: '#8a5a30', effects: WALL });
  put('hoops', [line([[-60, -19], [-40, -19]]), line([[-60, -6], [-40, -6]])], { pen: ['#3a4456', 2] });
}

function agency() {
  // Neighbors on both sides
  for (const [x, wall, roof] of [[-94, '#6d6a94', '#3f4a77'], [94, '#7a6690', '#5a3f66']]) {
    put('neighbor', rect(x - 38, -88, 76, 90, 2), { fill: wall, pen: ['#1a1a30', 0.8], effects: WALL });
    put('neighbor_roof', poly([[x - 44, -86], [x + 44, -86], [x + 30, -118], [x - 30, -118]]), { fill: roof, pen: ['#1a1a30', 0.9], effects: ROOF });
    for (const [dx, y, on_] of [[-28, -76, 0], [10, -76, 1], [10, -36, 0]]) pane(x + dx, y, 18, 22, '#2c2a48', on_ ? NIGHT_WINDOW : '#4a5680');
    door(x - 28, 2, 20, 36, '#3a3050');
  }
  glow(0, -46, 110, 84, 8);
  // The agency: a brick house with cat ears
  const house = put('agency', rect(-54, -108, 108, 110, 3), { fill: '#c4603c', pen: [DARK, 0.9], effects: WALL });
  const mortar = [];
  for (let j = 0; j < 14; j++) { mortar.push(line([[-54, -106 + j * 8], [54, -106 + j * 8]])); for (let i = 0; i < 8; i++) mortar.push(line([[-52 + i * 15 + (j % 2) * 7.5, -106 + j * 8], [-52 + i * 15 + (j % 2) * 7.5, -98 + j * 8]])); }
  clipped('mortar', house, mortar, { pen: [rgb('#7a2f18', 105), 1.1] });
  for (const side of [-1, 1]) {
    put('ear', `M${side * 54} -112 C${side * 58} -140 ${side * 56} -156 ${side * 50} -172 C${side * 34} -164 ${side * 20} -150 ${side * 10} -132 Z`, { fill: '#e8912c', pen: [DARK, 0.9], effects: ROOF });
    put('ear_inside', `M${side * 48} -124 C${side * 50} -140 ${side * 49} -150 ${side * 46} -158 C${side * 36} -152 ${side * 28} -144 ${side * 22} -134 Z`, { fill: '#f7c9a0', effects: { inner: [4, 0.5] } });
  }
  put('agency_roof', poly([[-64, -104], [64, -104], [46, -140], [-46, -140]]), { fill: '#e8912c', pen: [DARK, 0.9], effects: ROOF });
  put('roof_stripes', [[-22, 0], [0, 3], [22, 0]].map(([x, d]) => `M${x} -139 C${x + 2} -132 ${x + 1} -126 ${x} ${-120 + d}`), { pen: ['#b5601a', 5] });
  // The sign: a gold coin with a paw
  put('sign_coin', blob(0, -84, 21, 21), { fill: GOLD, pen: [GOLD_EDGE, 1.6], effects: { bevel: [4, 2, 0.75], inner: [4, 0.5], outer: [5, 0, 0.55] } });
  put('sign_paw', [blob(0, -78.5, 7.5, 6), blob(-9.6, -85, 3, 3.8, -20), blob(-3.7, -91.5, 3, 4), blob(3.7, -91.5, 3, 4), blob(9.6, -85, 3, 3.8, 20)], { fill: '#5a3a10', effects: { inner: [2, 0.5] } });
  pane(-45, -50, 26, 30, CREAM, NIGHT_WINDOW); pane(19, -50, 26, 30, CREAM, NIGHT_WINDOW);
  door(-14, 2, 28, 50, '#2f6f63');
  put('cat_flap', rect(-7, -13, 14, 12, 4), { fill: '#1d463f', pen: [CREAM, 1.2] });
  put('doorstep', rect(-20, 0, 40, 6, 2), { fill: '#8c90a8', effects: SMALL });
  lamp(-58, 14, 1.05); lamp(58, 14, 1.05);
  put('bin', [rect(118, -18, 18, 22, 3), rect(115, -22, 24, 6, 2)], { fill: '#7d8794', effects: SMALL });
}

/** The agency's van, on its way to the next job. */
function van() {
  put('van_ears', [-20, 12].map((x) => `M${x - 9} -47 L${x - 5} -64 L${x + 9} -49 Z`), { fill: '#e8912c', pen: [DARK, 0.8], effects: SMALL });
  const body = put('van', 'M-44 -6 L-44 -42 C-44 -48 -41 -51 -35 -51 L16 -51 C24 -51 28 -48 32 -41 L38 -30 C46 -28 50 -25 50 -18 L50 -6 Z', { fill: '#f0a030', pen: [DARK, 1], effects: { bevel: [7, 5, 0.6], inner: [6, 0.5], outer: [7, 0, 0.55] } });
  clipped('texture_gloss', body, ['M-42 -46 L31 -46 L37 -36 C8 -41 -9 -37 -42 -41 Z', rect(-42, -24, 90, 2)], { fill: rgb('#fff3a0', 69) });
  put('van_band', 'M-44 -20 L50 -20 L50 -12 L-44 -12 Z', { fill: '#fbf0d8' });
  const glass = put('van_window', 'M12 -45 L18 -45 C22 -45 24 -43 27 -38 L31 -30 L12 -30 Z', { fill: '#c9ecf8', pen: [DARK, 1.2], effects: { inner: [3, 0.5] } });
  clipped('texture_reflection', glass, ['M21 -46 L26 -46 L17 -29 L12 -29 Z', 'M28 -46 L30 -46 L21 -29 L19 -29 Z'], { fill: rgb('#ffffff', 158) });
  put('van_paw', [blob(-17, -31, 7, 5.6), blob(-26, -37, 2.8, 3.6, -20), blob(-20.5, -43, 2.8, 3.8), blob(-13.5, -43, 2.8, 3.8), blob(-8, -37, 2.8, 3.6, 20)], { fill: '#5a3a10' });
  put('van_light', blob(47, -21, 3, 4), { fill: '#fff3b8', pen: [DARK, 0.8] });
  put('van_whiskers', ['M44 -14 L58 -18', 'M44 -11 L59 -11', 'M44 -8 L58 -4'], { pen: ['#2a1c12', 1.3] });
  put('van_tail', tube([[-43, -14], [-54, -18], [-58, -30], [-52, -40]], 6, 4), { fill: '#f0a030', pen: [DARK, 0.7], effects: SMALL });
  for (const x of [-26, 30]) { put('tire', blob(x, -4, 9.5, 9.5), { fill: '#2a2c34', effects: SMALL }); put('hub', blob(x, -4, 4, 4), { fill: '#c5cad3', effects: SMALL }); }
}

/** A stop on the road: a disc for the level's number, gray while the level is locked. */
function stop(name, rim, face, edge) {
  canvas(84 * K, 84 * K);
  on(42, 40, 1, () => {
    put('rim', blob(0, 0, 32, 32), { fill: rim, pen: [edge, 1.6], effects: { bevel: [5, 2, 0.75], inner: [4, 0.5], outer: [7, 0, 0.6] } });
    put('face', blob(0, 0, 23.5, 23.5), { fill: face, pen: [edge, 1.2], effects: { inner: [6, 0.55] } });
  });
  applyTextures();
  png(name);
  save(name);
}

/** The soft shadow a place throws on the ground, away from the light in the top left. */
function footing(half) {
  const [x, y] = [(spot.x + 7) * K, (spot.y + 3) * K];
  const gradient = Gradient.create([150, 96, 0].map((alpha, i) => ({ colour: rgb('#0c1020', alpha), position: [0, 0.55, 1][i], midpoint: 0.5 })));
  const matrix = new TransformBuilder().scaleXY((half + 20) * K, 21 * K).translateXY(x, y).transform;
  draw('ground_shadow', place(blob(7, 3, half + 20, 21), spot.x * K, spot.y * K, 0, K), { fill: FillDescriptor.create(GradientFill.create(gradient, GradientFillType.Elliptical), true, matrix, BlendMode.Normal, false) });
}

const place_ = (name, paint, w = PLACE_W, h = PLACE_H, x = PLACE_X, y = PLACE_Y) => () => {
  canvas(w * K, h * K);
  on(x, y, 1, () => { if (FOOT[name]) footing(FOOT[name]); paint(); });
  applyTextures();
  png(`map_${name}`);
  save(`map_${name}`);
};
// Half the width of each place where it meets the ground.
const FOOT = { '01_garden': 74, '02_farm': 96, '03_temple': 96, '04_site': 92, '05_diner': 88, '06_manor': 102, '07_theater': 90, '08_lodge': 92, '09_harbor': 74, '10_agency': 130, van: 46 };
const PLACES = {
  ground,
  garden: place_('01_garden', garden), farm: place_('02_farm', farm), temple: place_('03_temple', temple), site: place_('04_site', site),
  diner: place_('05_diner', diner), manor: place_('06_manor', manor), theater: place_('07_theater', theater), lodge: place_('08_lodge', lodge),
  harbor: place_('09_harbor', harbor), agency: place_('10_agency', agency), van: place_('van', van, 130, 90, 62, 74),
  stops: () => { stop('map_stop', GOLD, '#3a2a4a', GOLD_EDGE); stop('map_stop_locked', '#9aa0ae', '#3c4050', '#2c3040'); },
};
for (const name of Object.keys(PLACES)) if (!ONLY.length || ONLY.includes(name)) {
  doc = null;
  try {
    PLACES[name]();
  } catch (error) {
    if (doc) doc.close();
    if (lender && lender !== doc) lender.close();
    throw error;
  }
}
