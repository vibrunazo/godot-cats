// template: mouse01
// crop: mouse06_body = mouse06 36 34 89 60
// Rat King: Mouse01 in slate fur with a red cape trimmed in ermine and a gold crown seen from above.
const FUR = '#7d7580', RED = '#b81f2e', RED_EDGE = '#4a0a12', GOLD = '#f6b92c', GOLD_EDGE = '#6e4a0c', ERMINE = '#f6f1e6';
open('mouse01');
const root = get('body & head');
styleFrom(get('body', 0, root));
for (const node of [get('body', 0, root), get('head', 1, root)]) recolor(node, FUR);
for (const ear of all('Ellipse', root)) recolor(ear, '#b08a8c');
for (const eye of all('Circle', root)) recolor(eye, '#e3b21a');

// It hangs from the neck and leaves his rump, ears and face in sight, so he still reads as a rat.
const cloth = { bevel: [3, 2.4, 0.6], inner: [4, 0.45], outer: [4, 0, 0.6] };
draw('cape', 'M86 57 C80 52 72 49 63 48 C64 52 62 55 63.4 58 C61.6 61 63 62.6 62.4 64 C63 65.4 61.6 67 63.4 70 C62 73 64 76 63 80 C72 79 80 76 86 71 Z', { fill: RED, pen: [RED_EDGE, 0.7], parent: root, effects: cloth });
for (const s of [-1, 1]) for (const [d, e] of [[3.4, 2], [9.4, 5]]) draw('fold', `M66 ${64 + s * d} C71 ${64 + s * (d - 0.3)} 77 ${64 + s * (e + 0.6)} 82 ${64 + s * e}`, { pen: [rgb('#6d0f1a', 160), 0.9], parent: root });
const fur = { bevel: [1.8, 1.2, 0.5], inner: [1.6, 0.35], outer: [2.5, 0, 0.5] };
draw('trim_rear', 'M62.6 46.4 C66 46.2 66.8 48.4 66.2 50.6 C67.6 53 65.2 55 66.4 57.6 C64.8 60 66.4 62 65.4 64 C66.4 66 64.8 68 66.4 70.4 C65.2 73 67.6 75 66.2 77.4 C66.8 79.6 66 81.8 62.6 81.6 C60 81.2 60.4 79 59.8 77 C58.6 75 60 73 59.2 70.6 C57.6 68 59 66 58.2 64 C59 62 57.6 60 59.2 57.4 C60 55 58.6 53 59.8 51 C60.4 49 60 46.8 62.6 46.4 Z', { fill: ERMINE, pen: ['#8d8474', 0.5], parent: root, effects: fur });
for (const [x, y] of [[63, 50.4], [62.4, 57], [62, 64], [62.4, 71], [63, 77.6]]) draw('spot', `M${x - 1.4} ${y - 0.8} L${x + 1.4} ${y} L${x - 1.4} ${y + 0.8} Z`, { fill: '#26202a', parent: root });
draw('trim_neck', 'M84.4 55 C87 54.6 88 56.4 87.4 58.4 C88.6 60.4 87.4 62 88 64 C87.4 66 88.6 67.6 87.4 69.6 C88 71.6 87 73.4 84.4 73 C82.4 71.4 83.8 69.4 82.8 67.6 C83.6 65.6 83.6 62.4 82.8 60.4 C83.8 58.6 82.4 56.6 84.4 55 Z', { fill: ERMINE, pen: ['#8d8474', 0.5], parent: root, effects: fur });

// The crown: a ring of points around a velvet cap, between the ears and clear of the eyes.
const [cx, cy] = [92.6, 64];
let points = '';
for (let i = 0; i < 14; i++) {
  const a = Math.PI * 2 * i / 14, r = i % 2 ? 4.9 : 7.8;
  points += `${i ? 'L' : 'M'}${(cx + Math.cos(a) * r).toFixed(2)} ${(cy + Math.sin(a) * r).toFixed(2)} `;
}
draw('crown', points + 'Z', { fill: GOLD, pen: [GOLD_EDGE, 0.7], parent: root, effects: { bevel: [1.8, 0.9, 0.8], inner: [1.4, 0.35], outer: [3.5, 0, 0.65] } });
for (let i = 0; i < 7; i++) {
  const a = Math.PI * 2 * i / 7;
  oval('pearl', cx + Math.cos(a) * 7.4, cy + Math.sin(a) * 7.4, 1.15, 1.15, { fill: '#fff4d2', pen: [GOLD_EDGE, 0.4], parent: root, effects: { bevel: [0.9, 0.5, 0.8] } });
}
oval('cap', cx, cy, 3.6, 3.6, { fill: RED, pen: [GOLD_EDGE, 0.6], parent: root, effects: { bevel: [2, 1.6, 0.6], inner: [2, 0.4] } });
oval('cap_knob', cx, cy, 1.2, 1.2, { fill: '#ffd968', pen: [GOLD_EDGE, 0.4], parent: root, effects: { bevel: [0.9, 0.5, 0.8] } });
png('mouse06', [root]);
save('mouse06_king');
