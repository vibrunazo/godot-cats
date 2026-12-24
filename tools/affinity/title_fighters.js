// template: cat01
// Fighters for the title screen: cats face right, mice face left. Each one stands on y = 860 of its own 900 x 900 image.
// Same recipe as the sprites, about seven times larger: flat fills, then bevel, inner and outer shadow.
// Places in docs/title_mockup.jpg (1664 x 768), back to front, as scale, left edge, floor line: witch 0.52 -30 585,
// prankster 0.50 1212 585, frisky 0.61 196 728, king 0.65 868 728, ninja 0.48 14 760, mouse 0.47 1236 760.
const DARK = '#14100c', WHITE = '#ffffff', PINK = '#e85a9c', MOUTH = '#5a1022', TONGUE = '#d8506a', CLAW = '#fdf8ea';
const soft = { bevel: [42, 42, 0.5], inner: [42, 0.5], outer: [34, 0, 0.5] };
const limb = { bevel: [30, 30, 0.5], inner: [30, 0.5], outer: [24, 0, 0.5] };
const small = { bevel: [9, 8, 0.6], inner: [9, 0.4], outer: [10, 0, 0.45] };
const eyeball = { inner: [12, 0.5], outer: [10, 0, 0.35] };

/** Four claws fanning out of a paw towards `dir` degrees. */
function claws(x, y, r, dir, size = 1, fill = CLAW) {
  for (const k of [-1.5, -0.5, 0.5, 1.5]) {
    const a = (dir + k * 27) * Math.PI / 180;
    draw('claw', place('M-11 0 C-8 -16 2 -34 15 -44 C15 -26 13 -12 11 0 Z', x + Math.cos(a) * r * 0.86, y + Math.sin(a) * r * 0.86, dir + k * 27 + 90, size), { fill, pen: ['#4a3a2a', 2], effects: { bevel: [5, 4, 0.6], outer: [6, 0, 0.4] } });
  }
}

function paw(x, y, r, dir, fill, size = 1) {
  claws(x, y, r, dir, size);
  draw('paw', blob(x, y, r * 1.06, r * 0.98, dir), { fill, effects: limb });
}

/** A cat's head around 0, 0, turned a little to the right. */
function catHead(c, x, y, turn, s) {
  const at = (text) => place(text, x, y, turn, s);
  const d = (name, text, options) => draw(name, at(text), options);
  for (const [ear, inner] of [
    ['M-97 -26 C-98 -62 -92 -104 -80 -134 C-56 -120 -30 -96 -14 -70 Z', 'M-84 -52 C-84 -76 -80 -96 -75 -110 C-60 -100 -46 -86 -36 -72 Z'],
    ['M24 -72 C40 -98 62 -120 86 -132 C98 -102 102 -62 98 -24 Z', 'M46 -72 C56 -88 68 -100 80 -108 C86 -92 88 -74 86 -52 Z'],
  ]) {
    d('ear', ear, { fill: c.fur, effects: limb });
    d('ear_inner', inner, { fill: c.ear, effects: { inner: [14, 0.5] } });
  }
  d('face', blob(0, 0, 108, 84), { fill: c.fur, effects: soft });
  for (const w of ['M-52 20 L-142 2', 'M-52 29 L-146 30', 'M-50 38 L-136 60', 'M92 20 L160 0', 'M93 29 L166 28', 'M90 38 L156 58']) d('whisker', w, { pen: [c.whisker || DARK, 4] });
  const eyes = [['M-46 -34 L6 -7 C6 13 -8 25 -21 23 C-38 21 -48 -6 -46 -34 Z', -14, -52, 12], ['M86 -34 L42 -7 C42 13 54 25 65 23 C79 21 88 -6 86 -34 Z', 58, 92, 36]];
  for (const [shape, px, outer, inner] of eyes) {
    d('eye', shape, { fill: c.eye, pen: [DARK, 3], effects: eyeball });
    d('pupil', blob(px + 3, 5, 6.5, 14), { fill: DARK });
    d('glint', blob(px - 2, -2, 3.4, 3.4), { fill: WHITE });
    d('brow', tube([[outer, -46], [(outer + inner) / 2, -31], [inner, -10]], 11, 15), { fill: c.brow, effects: small });
  }
  d('mouth', 'M-12 41 C2 36 14 40 25 35 C36 40 48 36 62 41 C60 60 44 71 25 71 C6 71 -10 60 -12 41 Z', { fill: MOUTH, pen: [DARK, 3], effects: { inner: [10, 0.6] } });
  d('tongue', 'M6 62 C12 54 38 54 44 62 C38 69 12 69 6 62 Z', { fill: TONGUE });
  for (const f of ['M-3 39 L11 38 L5 56 Z', 'M39 38 L53 39 L45 56 Z']) d('fang', f, { fill: CLAW, pen: [DARK, 1.5] });
  d('nose', 'M13 19 C20 15 30 15 37 19 C35 27 29 32 25 34 C21 32 15 27 13 19 Z', { fill: PINK, effects: small });
  if (c.hat) c.hat(d);
}

/** `--only witch king` draws just those. */
const wanted = (name) => !ONLY.length || ONLY.some((part) => name.endsWith(part));

function cat(name, c) {
  if (!wanted(name)) return;
  canvas(900, 900);
  draw('tail', tube(c.tail, 66, 52), { fill: c.fur, effects: limb });
  const foot = ([x, y], turn = 0) => draw('foot', blob(x, y, 82, 40, turn), { fill: c.fur, effects: limb });
  if (c.behind) c.behind();
  draw('leg_back', tube(c.legs[0], 128, 86), { fill: c.fur, effects: limb }); foot(c.feet[0]);
  draw('arm_back', tube(c.arms[0], 104, 80), { fill: c.fur, effects: limb }); paw(...c.paws[0], c.fur);
  draw('body', blob(...c.body), { fill: c.fur, effects: soft });
  draw('leg_front', tube(c.legs[1], 134, 88), { fill: c.fur, effects: limb }); foot(c.feet[1]);
  catHead(c, ...c.head);
  draw('arm_front', tube(c.arms[1], 104, 80), { fill: c.fur, effects: limb }); paw(...c.paws[1], c.fur);
  if (c.front) c.front();
  png(name);
  save(name);
}

/** A mouse's head around 0, 0, seen from the side with the snout to the left. */
function mouseHead(m, x, y, turn, s) {
  const d = (name, text, options) => draw(name, place(text, x, y, turn, s), options);
  const ear = (cx, cy, r, turned) => {
    d('ear', blob(cx, cy, r, r * 1.08, turned), { fill: m.ear, effects: limb });
    d('ear_inner', blob(cx - 3, cy + 3, r * 0.68, r * 0.76, turned), { fill: m.earInner, effects: { inner: [16, 0.55] } });
  };
  ear(...m.ears[0], -12);
  d('mouth', 'M-142 36 C-110 40 -70 40 -36 34 C-40 66 -72 92 -104 82 C-126 76 -138 58 -142 36 Z', { fill: MOUTH, pen: [DARK, 3], effects: { inner: [10, 0.6] } });
  d('tongue', 'M-116 72 C-104 58 -74 56 -60 62 C-70 78 -98 86 -116 72 Z', { fill: TONGUE });
  d('jaw', 'M-122 78 C-104 88 -66 78 -44 46 C-20 40 10 50 20 62 C-10 92 -86 108 -122 78 Z', { fill: m.fur, effects: limb });
  for (const t of ['M-134 34 L-114 36 L-116 64 C-120 68 -130 66 -132 62 Z', 'M-112 36 L-93 36 L-97 62 C-101 67 -111 66 -114 62 Z']) d('tooth', t, { fill: CLAW, pen: [DARK, 2], effects: { bevel: [6, 4, 0.6] } });
  d('skull', 'M78 -48 C48 -92 -14 -92 -54 -48 C-84 -30 -134 -14 -156 10 C-164 24 -156 40 -138 42 C-96 48 -40 46 -10 56 C28 72 84 58 98 20 C106 -8 96 -28 78 -48 Z', { fill: m.fur, effects: soft });
  for (const w of ['M-112 16 L-168 -28', 'M-108 22 L-186 6', 'M-108 28 L-184 44']) d('whisker', w, { pen: [m.whisker || DARK, 4] });
  d('nose', blob(-154, 14, 17, 14, -20), { fill: PINK, effects: small });
  d('eye_far', 'M-89 -38 L-66 -21 C-68 -10 -75 -7 -80 -10 C-86 -15 -90 -26 -89 -38 Z', { fill: m.eye, pen: [DARK, 3], effects: eyeball });
  d('eye', 'M8 -52 L-52 -20 C-52 4 -36 16 -21 13 C0 9 12 -22 8 -52 Z', { fill: m.eye, pen: [DARK, 3], effects: eyeball });
  d('pupil', blob(-28, -8, 8, 12, 12), { fill: DARK });
  d('glint', blob(-32, -15, 3.6, 3.6), { fill: WHITE });
  d('brow', tube([[18, -64], [-20, -46], [-60, -20]], 12, 17), { fill: m.brow, effects: small });
  ear(...m.ears[1], 14);
  if (m.hat) m.hat(d);
}

function mouse(name, m) {
  if (!wanted(name)) return;
  canvas(900, 900);
  draw('tail', tube(m.tail, 34, 12), { fill: m.skin, effects: small });
  const hand = ([x, y, r, dir]) => {
    claws(x, y, r, dir, 0.62);
    draw('hand', blob(x, y, r * 1.08, r * 0.95, dir), { fill: m.skin, effects: small });
  };
  const foot = ([x, y]) => draw('foot', blob(x, y, 92, 27), { fill: m.skin, effects: small });
  if (m.behind) m.behind();
  foot(m.feet[0]); draw('leg_back', tube(m.legs[0], 128, 64), { fill: m.fur, effects: limb });
  draw('arm_back', tube(m.arms[0], 80, 54), { fill: m.fur, effects: limb }); if (m.held) m.held(); hand(m.hands[0]);
  draw('body', blob(...m.body), { fill: m.fur, effects: soft });
  if (m.dress) m.dress();
  foot(m.feet[1]); draw('leg_front', tube(m.legs[1], 138, 66), { fill: m.fur, effects: limb });
  mouseHead(m, ...m.head);
  if (m.front) m.front();
  draw('arm_front', tube(m.arms[1], 82, 54), { fill: m.fur, effects: limb }); hand(m.hands[1]);
  if (m.over) m.over();
  png(name);
  save(name);
}

cat('fighter_frisky', {
  fur: '#dda321', ear: '#b9791f', eye: '#fdf6d8', brow: '#6d4708',
  tail: [[300, 690], [180, 690], [110, 590], [160, 480], [110, 380]],
  legs: [[[350, 660], [262, 742], [236, 822]], [[470, 680], [590, 728], [608, 822]]],
  feet: [[252, 838], [636, 838]],
  body: [404, 570, 168, 204, 14],
  arms: [[[330, 460], [216, 440], [176, 330]], [[474, 530], [606, 590], [708, 520]]],
  paws: [[168, 296, 60, -62], [736, 492, 62, -22]],
  head: [486, 316, 5, 1.72],
});

mouse('fighter_mouse', {
  fur: '#e4e2e2', skin: '#eaa2ac', ear: '#b4b09a', earInner: '#e7a6b0', eye: '#e23b46', brow: '#6a6464',
  tail: [[590, 760], [720, 800], [800, 720], [770, 610], [840, 520]],
  legs: [[[560, 700], [630, 750], [640, 826]], [[430, 700], [336, 744], [340, 826]]],
  feet: [[610, 842], [306, 842]],
  body: [500, 610, 142, 182, -12],
  arms: [[[560, 520], [660, 500], [690, 400]], [[430, 560], [310, 640], [196, 610]]],
  hands: [[694, 372, 36, -110], [168, 596, 38, 200]],
  head: [440, 392, -4, 1.45], ears: [[-14, -92, 44], [62, -78, 56]],
});

const HAT = '#b92a9c', GOLD = '#f2b938', GOLD_EDGE = '#6e4c12', RED = '#cf2329';
const cloth = { bevel: [20, 16, 0.55], inner: [20, 0.45], outer: [18, 0, 0.5] };
const metal = { bevel: [12, 6, 0.75], inner: [10, 0.4], outer: [14, 0, 0.5] };

cat('fighter_witch', {
  fur: '#85735e', ear: '#b98a7c', eye: '#8fb4ff', brow: '#3a2c20',
  tail: [[320, 700], [200, 720], [120, 640], [150, 540], [90, 460]],
  legs: [[[360, 670], [300, 746], [290, 822]], [[460, 680], [548, 736], [560, 822]]],
  feet: [[306, 838], [588, 838]],
  body: [404, 590, 158, 194, 8],
  arms: [[[330, 490], [226, 480], [180, 390]], [[468, 540], [600, 560], [690, 470]]],
  paws: [[172, 356, 58, -80], [716, 440, 60, -50]],
  head: [452, 384, -4, 1.56],
  hat: (d) => {
    d('hat_cone', 'M-60 -78 C-48 -120 -36 -156 -12 -184 C-2 -198 -22 -208 -46 -198 C-28 -228 26 -230 42 -192 C56 -158 62 -116 70 -78 Z', { fill: HAT, effects: cloth });
    d('hat_band', 'M-62 -72 C-58 -88 -54 -100 -51 -110 C-20 -98 34 -98 64 -110 C67 -98 69 -86 71 -72 Z', { fill: '#4a1450', effects: small });
    d('hat_brim', blob(4, -70, 132, 25, -2), { fill: HAT, effects: cloth });
  },
  front: () => {
    const flame = 'M4 -122 C22 -84 66 -56 64 2 C62 42 34 64 0 64 C-36 64 -64 40 -64 0 C-64 -32 -44 -46 -42 -76 C-28 -62 -22 -56 -16 -48 C-16 -76 -8 -100 4 -122 Z';
    draw('spell', place(flame, 756, 326, 14, 1.12), { fill: '#a63df0', effects: { bevel: [18, 18, 0.5], outer: [40, 0.2, 0.5] } });
    draw('spell_mid', place(flame, 756, 340, 14, 0.76), { fill: '#d98bff', effects: { bevel: [10, 10, 0.4] } });
    draw('spell_core', place(flame, 756, 354, 14, 0.42), { fill: '#fff0ff' });
  },
});

const STAR = 'M0 -92 C6 -52 14 -32 22 -22 C32 -14 52 -6 92 0 C52 6 32 14 22 22 C14 32 6 52 0 92 C-6 52 -14 32 -22 22 C-32 14 -52 6 -92 0 C-52 -6 -32 -14 -22 -22 C-14 -32 -6 -52 0 -92 Z';
cat('fighter_ninja', {
  fur: '#30313a', ear: '#5b4650', eye: '#f7b733', brow: '#6a6f84', whisker: WHITE,
  tail: [[300, 760], [180, 784], [80, 740], [92, 640], [44, 570]],
  legs: [[[350, 720], [240, 760], [200, 824]], [[470, 730], [610, 750], [716, 822]]],
  feet: [[196, 840], [748, 838]],
  body: [404, 640, 160, 184, 26],
  arms: [[[330, 560], [200, 540], [142, 430]], [[500, 590], [640, 640], [752, 590]]],
  paws: [[130, 392, 58, -70], [784, 570, 58, -14]],
  head: [500, 426, 8, 1.6],
  front: () => {
    draw('star', place(STAR, 128, 318, 18, 1.18), { fill: '#aab4c6', pen: ['#262b38', 4], effects: metal });
    draw('star_ring', blob(128, 318, 20, 20), { fill: '#3a4152', pen: ['#262b38', 3], effects: small });
  },
  hat: (d) => {
    d('ribbon', 'M-92 -46 C-124 -84 -158 -58 -204 -92 C-204 -74 -206 -64 -200 -54 C-158 -28 -128 -44 -92 -34 Z', { fill: RED, effects: cloth });
    d('ribbon', 'M-92 -42 C-124 -42 -146 -14 -188 -22 C-184 -8 -182 2 -172 12 C-138 14 -112 -10 -88 -28 Z', { fill: RED, effects: cloth });
    d('headband', 'M-101 -30 C-62 -60 64 -60 103 -28 C100 -44 92 -56 84 -62 C50 -86 -50 -86 -78 -62 C-88 -54 -96 -44 -101 -30 Z', { fill: RED, effects: cloth });
    d('knot', blob(-95, -40, 15, 18, 20), { fill: RED, effects: cloth });
  },
});

const ERMINE = '#f6f1e6';
mouse('fighter_king', {
  fur: '#7d7580', skin: '#cf949c', ear: '#8c828e', earInner: '#c58e96', eye: '#f6c421', brow: '#322c36',
  tail: [[620, 780], [740, 830], [830, 750], [800, 650], [870, 570]],
  legs: [[[560, 700], [630, 750], [640, 826]], [[420, 700], [326, 744], [330, 826]]],
  feet: [[610, 842], [296, 842]],
  body: [494, 610, 158, 190, -12],
  arms: [[[570, 520], [690, 520], [742, 420]], [[420, 560], [300, 650], [180, 620]]],
  hands: [[752, 388, 42, -100], [150, 604, 44, 196]],
  head: [430, 382, -4, 1.56], ears: [[-50, -70, 36], [92, -50, 46]],
  behind: () => {
    draw('cape', 'M452 470 C560 420 650 470 706 590 C750 690 830 740 846 838 C780 862 640 860 560 838 Z', { fill: '#b81f2e', effects: soft });
    draw('cape_trim', tube([[852, 832], [760, 852], [660, 856], [556, 838]], 44), { fill: ERMINE, effects: cloth });
    for (const [x, y] of [[800, 842], [740, 854], [676, 856], [612, 848]]) draw('ermine_spot', place('M0 -12 L6 10 L-6 10 Z', x, y), { fill: DARK });
  },
  dress: () => {
    draw('collar', tube([[366, 520], [440, 566], [540, 552], [614, 486]], 64), { fill: ERMINE, effects: cloth });
    for (const [x, y] of [[400, 542], [462, 564], [530, 552], [586, 510]]) draw('ermine_spot', place('M0 -13 L7 11 L-7 11 Z', x, y), { fill: DARK });
    draw('clasp', blob(438, 574, 24, 24), { fill: GOLD, pen: [GOLD_EDGE, 4], effects: metal });
    draw('clasp_gem', blob(438, 574, 11, 11), { fill: RED, effects: small });
  },
  hat: (d) => {
    d('crown_cap', blob(22, -92, 50, 34, 4), { fill: '#b81f2e', effects: cloth });
    d('crown', 'M-34 -66 L-50 -142 L-14 -108 L16 -164 L42 -106 L84 -132 L76 -58 C46 -72 0 -76 -34 -66 Z', { fill: GOLD, pen: [GOLD_EDGE, 4], effects: metal });
    for (const [x, y] of [[-50, -146], [17, -168], [85, -136]]) d('crown_pearl', blob(x, y, 10, 10), { fill: '#fff4d2', pen: [GOLD_EDGE, 2], effects: small });
    for (const [x, y, c] of [[-14, -88, '#e2304a'], [24, -92, '#3f97ea'], [60, -84, '#e2304a']]) d('crown_gem', blob(x, y, 8, 9), { fill: c, pen: [GOLD_EDGE, 2], effects: small });
  },
});

mouse('fighter_prankster', {
  fur: '#d3bf96', skin: '#e8a08e', ear: '#b9a378', earInner: '#e3a090', eye: '#fdf6d8', brow: '#5e4a26',
  tail: [[600, 770], [710, 810], [800, 760], [790, 650], [850, 590]],
  legs: [[[560, 700], [640, 744], [660, 826]], [[430, 700], [330, 734], [312, 826]]],
  feet: [[636, 842], [280, 842]],
  body: [500, 612, 146, 182, -10],
  arms: [[[560, 520], [670, 530], [716, 430]], [[430, 560], [330, 620], [226, 560]]],
  hands: [[722, 398, 38, -100], [200, 540, 38, 214]],
  head: [444, 404, -2, 1.42], ears: [[-52, -66, 34], [96, -34, 44]],
  held: () => {
    draw('cucumber', tube([[690, 500], [722, 400], [776, 290], [850, 200]], 72, 84), { fill: '#3f9140', effects: limb });
    for (const o of [-18, 4, 24]) draw('stripe', `M${692 + o} ${488} C${716 + o} ${400} ${764 + o} ${300} ${838 + o * 0.8} ${206 + o * 0.6}`, { pen: ['#8fcf6a', 4] });
  },
  hat: (d) => {
    const bell = (x, y) => d('bell', blob(x, y, 15, 15), { fill: GOLD, pen: [GOLD_EDGE, 3], effects: metal });
    d('horn_far', tube([[-16, -70], [-46, -138], [-100, -142], [-128, -100]], 62, 16), { fill: '#7a37b8', effects: cloth }); bell(-130, -90);
    d('horn_near', tube([[54, -64], [88, -146], [146, -150], [176, -100]], 66, 16), { fill: RED, effects: cloth }); bell(178, -90);
    d('horn_mid', tube([[20, -72], [16, -140], [44, -188]], 74, 16), { fill: GOLD, effects: cloth }); bell(50, -196);
    d('hat_brim', tube([[-42, -58], [20, -80], [88, -46]], 30), { fill: '#7a37b8', effects: cloth });
  },
});
