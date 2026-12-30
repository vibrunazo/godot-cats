// template: cat01
// template: cat01_hand
// crop: cat10_paw = sheet_cat10_paw 40 32 48 64
// Lucky Cat (Cat10): Cat01 as a maneki-neko, ivory with pink ears, a red collar with a gold bell and closed smiling eyes.
const IVORY = '#fbf5e6', RED = '#d42a2a', RED_EDGE = '#5f0d10', GOLD = '#f6b92c', GOLD_EDGE = '#6e4a0c', PINK = '#ef8f8f', EAR = '#f5a9a6';
open('cat01');
styleFrom(get('body'));
const head = get('head'), body = get('body'), face = get('Ellipse', 0, head);
const [ear_l, ear_r] = all('Poly Line', head);
for (const node of [get('hand_r'), get('hand_l'), body, face, ear_l, ear_r, get('tail')]) recolor(node, IVORY);
for (const eye of [get('Ellipse', 1, head), get('Ellipse', 2, head)]) show(eye, false);

// Pink inner ears as large as those of the Sniper cat. They lie between the ears and the face, which covers their lower edge.
const inner = { inner: [5, 0.45] };
const ears = [
  draw('ear_in_l', 'M42.2 56 C40.6 50 42.2 43.6 44 40.4 C44.8 39 46.2 39 47.4 40.2 C50.4 43.2 53.6 46.8 55.4 51 L54 58 Z', { fill: EAR, parent: head, effects: inner }),
  draw('ear_in_r', 'M85.8 56 C87.4 50 85.8 43.6 84 40.4 C83.2 39 81.8 39 80.6 40.2 C77.6 43.2 74.4 46.8 72.6 51 L74 58 Z', { fill: EAR, parent: head, effects: inner }),
  ear_l, ear_r,
];
for (const piece of ears) toBack(piece, head);

for (const x of [49.4, 78.6]) {
  draw('eye', `M${x - 6.4} 72.6 C${x - 4} 66.2 ${x + 4} 66.2 ${x + 6.4} 72.6`, { pen: ['#1d1512', 2.6], parent: head });
  oval('cheek', x < 64 ? 41.4 : 86.6, 79, 5, 3.4, { fill: rgb(PINK, 120), parent: head });
}

// The collar lies behind the head, so it hangs below the chin and its ends go in under the cheeks.
const strap = { bevel: [2.5, 1.5, 0.6], inner: [3, 0.4], outer: [4, 0, 0.55] };
const collar = [
  draw('band', 'M36 80 C44 95.4 84 95.4 92 80 L93.6 87 C85 103.4 43 103.4 34.4 87 Z', { fill: RED, pen: [RED_EDGE, 0.8], parent: head, effects: strap }),
  oval('bell', 64, 102, 7.6, 7.6, { fill: GOLD, pen: [GOLD_EDGE, 0.9], parent: head, effects: { bevel: [4, 2.4, 0.75], inner: [3, 0.4], outer: [5, 0, 0.6] } }),
  draw('bell_band', 'M56.8 101 C60 103 68 103 71.2 101 L71 103.4 C68 105.2 60 105.2 57 103.4 Z', { fill: '#ffdd7a', parent: head, effects: { bevel: [1, 0.5, 0.7] } }),
  oval('bell_hole', 64, 106, 1.5, 1.5, { fill: '#4a2f06', parent: head }),
];
for (const piece of collar.reverse()) toBack(piece, head);

png('cat10');
png('cat10_head', [head]);
png('cat10_body', [body]);
png('cat10_tail', [get('tail')]);
save('cat10_lucky');

open('cat01_hand');
recolor(get('cat_hand'), IVORY);
png('cat10_hand');
save('cat10_hand');

// The raised paw, drawn upright with its pads toward the player. The scene waves it.
open('cat01');
styleFrom(get('body'));
for (const node of [...doc.currentSpread.children]) node.delete();
draw('arm', 'M54 88 C52 74 50 62 50 53 C50 43 56 38 64 38 C72 38 78 43 78 53 C78 62 76 74 74 88 C72 93 56 93 54 88 Z', { fill: IVORY, effects: { bevel: [5, 5, 0.5], inner: [6, 0.5], outer: [5, 0, 0.5] } });
draw('cuff', 'M53.4 78 C58 81.4 70 81.4 74.6 78 L74 84 C69 87 59 87 54 84 Z', { fill: RED, pen: [RED_EDGE, 0.7], effects: { bevel: [2, 1.2, 0.6], inner: [2, 0.4], outer: [2.5, 0, 0.5] } });
const pad = { bevel: [1.6, 1, 0.5], inner: [1.5, 0.4] };
draw('pad', 'M64 54 C68 54 71 57 71 60 C71 63 67.6 63.6 64 63.6 C60.4 63.6 57 63 57 60 C57 57 60 54 64 54 Z', { fill: PINK, effects: pad });
for (const [x, y] of [[56, 50.4], [61.2, 46.4], [66.8, 46.4], [72, 50.4]]) oval('toe', x, y, 2.3, 2.9, { fill: PINK, effects: pad });
png('sheet_cat10_paw');
save('cat10_paw');
