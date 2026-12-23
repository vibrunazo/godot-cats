// template: cat01
// crop: bell = sheet_bell 32 32 64 64
// crop: coin_gold = sheet_coin_gold 32 32 64 64
// crop: piggy_bank = sheet_piggy_bank 32 32 64 64
// crop: coin_stack = sheet_coin_stack 32 32 64 64
// Upgrade icons of the Lucky Cat. The coin also pops up when she earns one.
const GOLD = '#f6b92c', GOLD_LIGHT = '#ffd968', GOLD_EDGE = '#6e4a0c', RED = '#d42a2a';
const metal = { bevel: [4, 2, 0.75], inner: [4, 0.4], outer: [5, 0, 0.6] };

prop('bell', () => {
  draw('ribbon', 'M14 13 C24 18 40 18 50 13 L52 20 C41 26 23 26 12 20 Z', { fill: RED, pen: ['#5f0d10', 1], effects: { bevel: [2.5, 1.5, 0.6], inner: [3, 0.4], outer: [4, 0, 0.55] } });
  oval('ring', 32, 20.6, 4.6, 4.6, { pen: ['#c98f1c', 2.6], effects: { bevel: [1.6, 0.8, 0.7], outer: [3, 0, 0.5] } });
  oval('ball', 32, 40, 17.6, 17.6, { fill: GOLD, pen: [GOLD_EDGE, 1.2], effects: { bevel: [8, 5, 0.75], inner: [6, 0.45], outer: [6, 0, 0.6] } });
  draw('belt', 'M14.8 37 C22 42 42 42 49.2 37 L49.6 42 C42 47 22 47 14.4 42 Z', { fill: GOLD_LIGHT, pen: [GOLD_EDGE, 0.8], effects: { bevel: [1.8, 0.9, 0.7], outer: [2, 0, 0.4] } });
  draw('slot', 'M30.8 48 L33.2 48 L33.2 55 L30.8 55 Z', { fill: '#4a2f06' });
  oval('hole', 32, 48.4, 2.9, 2.9, { fill: '#4a2f06' });
});

function coin(cx, cy, r) {
  oval('coin', cx, cy, r, r, { fill: GOLD, pen: [GOLD_EDGE, 1.2], effects: metal });
  oval('rim', cx, cy, r * 0.74, r * 0.74, { fill: GOLD_LIGHT, pen: ['#b97d14', 1], effects: { bevel: [2, 1, 0.55], inner: [3, 0.45] } });
}

// A paw print rather than a letter, so it reads in every language.
prop('coin_gold', () => {
  coin(32, 32, 25);
  const print = { bevel: [1.4, 0.7, 0.6], inner: [2, 0.5] };
  draw('paw', 'M32 31 C37.4 31 42 36 42 40.4 C42 44.8 37 44.6 32 44.6 C27 44.6 22 44.8 22 40.4 C22 36 26.6 31 32 31 Z', { fill: '#b26f0c', effects: print });
  for (const [x, y] of [[20.6, 30.4], [27.6, 23.4], [36.4, 23.4], [43.4, 30.4]]) oval('toe', x, y, 3.3, 4.3, { fill: '#b26f0c', effects: print });
});

prop('piggy_bank', () => {
  const pig = { bevel: [7, 5, 0.6], inner: [7, 0.45], outer: [6, 0, 0.6] };
  const PINK = '#f59ab0', EDGE = '#8a3550';
  for (const x of [20, 41]) draw('leg', `M${x - 4.6} 44 L${x + 4.6} 44 L${x + 3.8} 56 C${x + 2} 57.6 ${x - 2} 57.6 ${x - 3.8} 56 Z`, { fill: '#e0809a', pen: [EDGE, 1], effects: { bevel: [2.5, 1.5, 0.6], outer: [3, 0, 0.5] } });
  draw('tail', 'M10 34 C4 32 5 25 9.4 27 C12 28.6 8 32 5.6 30.4', { pen: ['#d56f8c', 2.2], effects: { bevel: [1.2, 0.6, 0.6], outer: [2, 0, 0.4] } });
  draw('ear', 'M39 21 L48.6 12.6 L49.6 26 Z', { fill: '#e0809a', pen: [EDGE, 1], effects: { bevel: [2.5, 1.5, 0.6], outer: [3, 0, 0.5] } });
  oval('body', 31, 36, 22, 16.6, { fill: PINK, pen: [EDGE, 1.2], effects: pig });
  draw('snout', 'M49 31 C54 29.6 58.6 31.6 58.6 36.4 C58.6 41.4 54 43.2 49 42 C47.4 39 47.4 34 49 31 Z', { fill: '#ffb7c6', pen: [EDGE, 1], effects: { bevel: [2.5, 1.5, 0.65], inner: [2.5, 0.35], outer: [3, 0, 0.5] } });
  for (const y of [34.4, 38.8]) oval('nostril', 55, y, 1.1, 1.5, { fill: '#8a3550' });
  oval('eye', 43.6, 31, 1.9, 2.3, { fill: '#1d1512' });
  draw('slot', 'M22 22.6 L36 21.4 L36.2 23.8 L22.2 25 Z', { fill: '#6d2238' });
  oval('coin', 29, 13.4, 8, 8, { fill: GOLD, pen: [GOLD_EDGE, 1], effects: { bevel: [2.6, 1.4, 0.75], inner: [2.5, 0.4], outer: [3, 0, 0.55] } });
});

prop('coin_stack', () => {
  const side = (cx, top, count) => {
    for (let i = 0; i < count; i++) {
      const y = 53 - i * 6.4;
      draw('edge', `M${cx - 13} ${y - 5} L${cx - 13} ${y} C${cx - 13} ${y + 6.4} ${cx + 13} ${y + 6.4} ${cx + 13} ${y} L${cx + 13} ${y - 5} Z`, { fill: '#dc9a1c', pen: [GOLD_EDGE, 1], effects: { bevel: [2, 1, 0.7], inner: [2, 0.35], outer: [3, 0, 0.5] } });
      oval('face', cx, y - 5, 13, 5, { fill: GOLD_LIGHT, pen: [GOLD_EDGE, 1], effects: { bevel: [1.8, 1, 0.65], inner: [2, 0.4] } });
    }
  };
  side(20.4, 0, 6);
  side(44, 0, 4);
});
