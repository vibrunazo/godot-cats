// template: cat05_furry
// template: cat01_hand
// Diva Cat (Cat08): the Furry Cat's plush coat in white, with a tiara, blue eyes and a pearl necklace.
const FUR = '#f4f0f4', GOLD = '#f0b838', GOLD_EDGE = '#6e4c12';
open('cat05_furry');
styleFrom(get('body'));
const head = get('head');
for (const name of ['white_flank_l', 'white_flank_r', 'white_chest_bib', 'head_blaze', 'chin_smudge', 'pupil_l', 'pupil_r', 'glint_l', 'glint_r', 'brow_l1', 'brow_l2', 'brow_r1', 'brow_r2']) get(name).delete();
for (const eye of [get('Ellipse', 1, head), get('Ellipse', 2, head)]) show(eye, false);
for (const node of [get('tail'), get('tail_plume'), get('hand_r'), get('hand_l'), get('body'), get('fluffy_body'), ...all('Poly Line', head), get('Ellipse', 0, head), get('plush_head')]) recolor(node, FUR);
for (const name of ['ear_inner_l', 'ear_inner_r']) recolor(get(name), '#f0aac4');
for (const line of all('Line', head)) repen(line, rgb('#000000', 148));
recolor(get('Curve', 0, head), '#e0559a');
repen(get('Curve', 1, head), '#8a5f7c');

for (const x of [49.6, 78.4]) {
  const side = x < 64 ? -1 : 1;
  const sx = (d) => (x + side * d).toFixed(2);
  oval('eye', x, 71.4, 5.8, 5.6, { fill: '#3f97ea', parent: head, effects: { inner: [2.5, 0.5], outer: [8, 0.2] } });
  oval('pupil', x, 72, 2.7, 3.4, { fill: '#101626', parent: head });
  oval('glint', x - 2, 70.2, 1.5, 1.5, { fill: '#ffffff', parent: head });
  draw('lid', `M${sx(-6.4)} 70.4 C${sx(-6)} 62.6 ${sx(5.4)} 61.8 ${sx(7)} 69.6 C${sx(3)} 67.6 ${sx(-3)} 67.8 ${sx(-6.4)} 70.4 Z`, { fill: '#d876b8', parent: head, effects: { bevel: [2, 2, 0.5], inner: [2, 0.3] } });
  draw('lashes', `M${sx(-6.4)} 70.4 C${sx(-3)} 67.8 ${sx(3)} 67.6 ${sx(7)} 69.6 L${sx(10.6)} 66.4 M${sx(5.4)} 68.8 L${sx(8.4)} 64.2`, { pen: ['#33203c', 1.5], parent: head });
}

const pearl = { bevel: [2.5, 1.5, 0.8], inner: [3, 0.45], outer: [3, 0, 0.55] };
// The necklace lies behind the head, so it hangs below the chin and its ends go in under the cheeks.
const necklace = [];
for (let i = 0; i < 9; i++) {
  const a = (146 - i * 14) * Math.PI / 180;
  if (i !== 4) necklace.push(oval('pearl', 64 + Math.cos(a) * 28, 72.5 + Math.sin(a) * 28.4, 4, 4, { fill: '#fffaf2', parent: head, effects: pearl }));
}
necklace.push(oval('pendant', 64, 103, 5, 5.2, { fill: '#e03a7c', pen: [GOLD, 1.4], parent: head, effects: pearl }));
for (const bead of necklace.reverse()) toBack(bead, head);

const metal = { bevel: [2.5, 1, 0.75], inner: [2, 0.35], outer: [4, 0, 0.55] };
draw('tiara', 'M46.6 55.6 L45.4 43.4 L54 49.8 L64 37.4 L74 49.8 L82.6 43.4 L81.4 55.6 C72 51.6 56 51.6 46.6 55.6 Z', { fill: GOLD, pen: [GOLD_EDGE, 0.9], parent: head, effects: metal });
for (const [x, y, r] of [[45.6, 43.2, 2.2], [82.4, 43.2, 2.2], [64, 37.2, 2.8]]) oval('tiara_pearl', x, y, r, r, { fill: '#fbf3ea', parent: head, effects: { bevel: [1.5, 1, 0.8], outer: [2, 0, 0.5] } });
oval('tiara_gem', 64, 48, 2.9, 3.3, { fill: '#e03a7c', parent: head, effects: { bevel: [1.5, 0.5, 0.9], inner: [1.5, 0.5] } });

const tail = [get('tail'), get('tail_plume')].filter((n) => n.visibilityInterface.isVisible);
const body = [get('body'), get('fluffy_body')].filter((n) => n.visibilityInterface.isVisible);
png('cat08');
png('cat08_head', [head]);
png('cat08_body', body);
png('cat08_tail', tail);
save('cat08_diva');

open('cat01_hand');
recolor(get('cat_hand'), FUR);
png('cat08_hand');
save('cat08_hand');
