// template: cat01
// text: Merienda-Regular HIRED CLAWS Play
// Title screen: the split stage behind the fighters, the logo and the Play button.
const DARK = '#1d1016', GOLD = '#f6b92c', GOLD_EDGE = '#6e4c12';
const poly = (points) => `M${points.map((p) => p.join(' ')).join(' L')} Z`;

/** Rays spreading from x, y, drawn inside `parent` so its outline cuts them off. */
function rays(x, y, count, fill, parent, offset = 0) {
  for (let i = 0; i < count; i++) {
    const a = Math.PI * 2 * (i + offset) / count, b = a + Math.PI / count;
    draw('ray', poly([[x, y], [x + Math.cos(a) * 2200, y + Math.sin(a) * 2200], [x + Math.cos(b) * 2200, y + Math.sin(b) * 2200]]), { fill, parent });
  }
}

function stage() {
  canvas(1664, 768);
  const [W, H] = [1664, 768];
  const split = [[930, -20], [846, 214], [908, 232], [784, 486], [852, 506], [738, 788]];
  const left = draw('left', poly([[-20, -20], [W + 20, -20], [W + 20, H + 20], [-20, H + 20]]), { fill: '#e07f1a' });
  rays(430, 420, 18, '#ec9a34', left);
  draw('left_ground', 'M-20 572 C300 548 600 548 900 572 L900 800 L-20 800 Z', { fill: '#2c7a34', parent: left, effects: { bevel: [16, 14, 0.5], inner: [30, 0.4] } });
  const right = draw('right', poly([...split, [W + 40, 788], [W + 40, -20]]), { fill: '#33265f' });
  rays(1240, 420, 18, '#42337a', right, 0.5);
  draw('right_ground', 'M680 572 C1000 548 1300 548 1700 572 L1700 800 L680 800 Z', { fill: '#1d4a4c', parent: right, effects: { bevel: [16, 14, 0.5], inner: [30, 0.4] } });
  const bolt = (wide) => poly([...split.map(([x, y]) => [x - wide, y]), ...[...split].reverse().map(([x, y]) => [x + wide, y])]);
  draw('bolt', bolt(15), { fill: '#ffd23e', effects: { outer: [40, 0.3, 0.6] } });
  draw('bolt_core', bolt(6), { fill: '#fffbe0' });
  png('title_stage');
  save('title_stage');
}

/** Lettering made heavy by stroking it: a dark outline, a colored rim, then the shaded face. */
function lettering(text, fill, rim, weight = 1) {
  draw('outline', text, { fill: DARK, pen: [DARK, 44 * weight], effects: { outer: [18, 0.2, 0.6] } });
  draw('rim', text, { fill: rim, pen: [rim, 26 * weight] });
  draw('face', text, { fill, pen: [fill, 13 * weight], effects: { bevel: [9 * weight, 5 * weight, 0.8], inner: [8 * weight, 0.3] } });
}

function logo() {
  canvas(900, 460);
  lettering(place(TEXT.HIRED, 440, 122, -4, 1.45), GOLD, '#8c2f10', 0.95);
  lettering(place(TEXT.CLAWS, 456, 312, -4, 1.85), '#f4f0ea', '#a3182a', 1.1);
  png('title_logo');
  save('title_logo');
}

function button() {
  canvas(360, 170);
  draw('plate', 'M70 24 C40 24 22 44 22 84 C22 126 40 146 70 146 L290 146 C320 146 338 126 338 84 C338 44 320 24 290 24 Z', { fill: '#cf2329', pen: [DARK, 7], effects: { bevel: [22, 16, 0.6], inner: [18, 0.4], outer: [16, 0.1, 0.5] } });
  draw('label', place(TEXT.Play, 180, 84, 0, 0.62), { fill: '#fff6dc', pen: ['#fff6dc', 5], effects: { bevel: [4, 3, 0.5], outer: [8, 0.1, 0.6] } });
  png('title_play');
  save('title_play');
}

for (const [name, paint] of [['stage', stage], ['logo', logo], ['play', button]]) if (!ONLY.length || ONLY.includes(name)) paint();
