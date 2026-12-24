// template: cat01
// crop: star = sheet_star 0 0 128 128
// crop: star_empty = sheet_star_empty 0 0 128 128
// crop: lock = sheet_lock 0 0 128 128
// Signs of the menus: a star for a level's rating, the empty place of a star not earned yet, and a padlock whose
// keyhole is a paw print. They are drawn on a 64x64 grid and doubled, since the win screen shows them large.
const GOLD = '#f2b938', GOLD_EDGE = '#6e4c12';
// prop() moves everything by 32 pixels, which this takes back.
const big = (text) => place(text, -32, -32, 0, 2);

/** Path text of a star with rounded tips and notches around 32, 33. */
function star(tip, notch, round) {
  const corners = Array.from({ length: 10 }, (_, i) => {
    const a = i * Math.PI / 5 - Math.PI / 2, r = i % 2 ? notch : tip;
    return [32 + Math.cos(a) * r, 33.5 + Math.sin(a) * r];
  });
  const toward = (a, b, far) => { const d = Math.hypot(b[0] - a[0], b[1] - a[1]); return fixed(a[0] + (b[0] - a[0]) * far / d, a[1] + (b[1] - a[1]) * far / d); };
  let text = '';
  corners.forEach((c, i) => {
    const before = corners[(i + 9) % 10], after = corners[(i + 1) % 10], cut = i % 2 ? round * 0.6 : round;
    text += `${i ? 'L' : 'M'}${toward(c, before, cut)} C${toward(c, before, cut * 0.35)} ${toward(c, after, cut * 0.35)} ${toward(c, after, cut)} `;
  });
  return text + 'Z';
}

prop('star', () => {
  draw('star', big(star(28, 14.5, 6)), { fill: GOLD, pen: [GOLD_EDGE, 3.2], effects: { bevel: [14, 6, 0.75], inner: [10, 0.4], outer: [8, 0, 0.6] } });
});

prop('star_empty', () => {
  draw('star_empty', big(star(28, 14.5, 6)), { fill: rgb('#2b2838', 190), pen: ['#c8c4dc', 3.6], effects: { inner: [12, 0.7], outer: [6, 0, 0.4] } });
});

prop('lock', () => {
  draw('shackle', big('M17.5 31 L17.5 21.5 C17.5 1.5 46.5 1.5 46.5 21.5 L46.5 31 L39.5 31 L39.5 22 C39.5 11 24.5 11 24.5 22 L24.5 31 Z'), { fill: '#aab4c6', pen: ['#262b38', 2.4], effects: { bevel: [6, 4, 0.75], inner: [8, 0.4], outer: [8, 0, 0.55] } });
  draw('lock_body', big('M16 28 L48 28 C52 28 54 30 54 34 L54 52 C54 56.5 51.5 59 47 59 L17 59 C12.5 59 10 56.5 10 52 L10 34 C10 30 12 28 16 28 Z'), { fill: GOLD, pen: [GOLD_EDGE, 2.8], effects: { bevel: [10, 6, 0.7], inner: [10, 0.45], outer: [8, 0, 0.6] } });
  const paw = { fill: '#4a3110', effects: { inner: [4, 0.6] } };
  draw('paw_pad', big('M32 42 C36 42 40.5 47.5 39.5 51 C38.6 54.2 35 52.6 32 52.6 C29 52.6 25.4 54.2 24.5 51 C23.5 47.5 28 42 32 42 Z'), paw);
  for (const [x, y, r] of [[23.2, 42.2, 2.7], [28.8, 37.4, 2.9], [35.2, 37.4, 2.9], [40.8, 42.2, 2.7]]) draw('paw_toe', big(blob(x, y, r, r * 1.2)), paw);
});
