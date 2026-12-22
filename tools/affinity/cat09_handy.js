// template: cat01
// template: cat01_hand
// Handy Cat (Cat09): Cat01 as a calico with a yellow hard hat and a tool belt.
const CREAM = '#f8f1e8', ORANGE = '#e8923a', DARK = '#4b403f', LEATHER = '#8d5a2b', LEATHER_EDGE = '#44270f', HAT = '#ffc51f', HAT_EDGE = '#85580a';
const STEEL = '#c2cad8', STEEL_EDGE = '#3a4256';
open('cat01');
styleFrom(get('body'));
const head = get('head'), body = get('body'), face = get('Ellipse', 0, head);
const [ear_l, ear_r] = all('Poly Line', head);
for (const node of [get('hand_r'), get('hand_l'), body, face]) recolor(node, CREAM);
recolor(get('tail'), ORANGE);
recolor(ear_l, ORANGE);
recolor(ear_r, DARK);
for (const eye of [get('Ellipse', 1, head), get('Ellipse', 2, head)]) show(eye, false);

// Patches lie inside the face and body, which clip them and shade them like the rest of the fur.
draw('patch_l', 'M26 44 L58 44 C60 52 57 58 58 64 C59 72 53 78 45 79 C38 80 33 76 26 78 Z', { fill: ORANGE, parent: face });
draw('patch_r', 'M102 44 L73 44 C72 52 76 56 74 63 C73 70 78 76 84 75 C90 74 95 70 102 72 Z', { fill: DARK, parent: face });
draw('patch_body_l', 'M26 16 L62 16 C58 26 50 30 48 38 C46 46 36 46 26 42 Z', { fill: DARK, parent: body });
draw('patch_body_r', 'M102 26 L76 18 C74 30 82 36 84 46 C86 54 94 56 102 54 Z', { fill: ORANGE, parent: body });

for (const x of [49.6, 78.4]) {
  oval('eye', x, 71, 5.4, 5.4, { fill: '#8fd14c', parent: head, effects: { inner: [2, 0.5], outer: [8, 0.2] } });
  oval('pupil', x, 71.4, 2.5, 3.6, { fill: '#14100c', parent: head });
  oval('glint', x - 1.9, 69.4, 1.3, 1.3, { fill: '#ffffff', parent: head });
}

// The belt goes round the body behind the head, so only its ends show, with a wrench and a hammer.
const leather = { bevel: [2.5, 1.5, 0.65], inner: [3, 0.4], outer: [4, 0, 0.55] };
const steel = { bevel: [2, 0.8, 0.8], inner: [2, 0.35], outer: [3, 0, 0.6] };
const belt = layer('tool_belt');
draw('strap', 'M29.6 49 C46 41 82 41 98.4 49 L98.4 56 C82 48 46 48 29.6 56 Z', { fill: LEATHER, pen: [LEATHER_EDGE, 0.8], parent: belt, effects: leather });
draw('wrench', 'M27.6 50 L26 33 C21.4 31.4 20 26 23 22 L25.4 27.4 L29.6 27 L31 21.4 C35 24.6 35 30.4 31.2 32.8 L33 50 Z', { fill: STEEL, pen: [STEEL_EDGE, 1], parent: belt, effects: steel });
draw('hammer_handle', 'M96.6 50 L97.6 30 L102.4 30.4 L102 50 Z', { fill: '#c98a43', pen: ['#5f3a13', 0.9], parent: belt, effects: { bevel: [2, 1, 0.6], outer: [3, 0, 0.5] } });
draw('hammer_head', 'M90 23.6 C95 21.6 103 22 107.6 24.4 C109.4 25.6 109.4 30.6 107.6 31.6 C103 33 96 32.6 90 31 C88.6 29.6 88.6 25 90 23.6 Z', { fill: STEEL, pen: [STEEL_EDGE, 1], parent: belt, effects: steel });
draw('pouch_l', 'M23 45 C27 43.4 34 43.4 38 45 L37 59 C36.6 62.4 24.6 62.4 24 59 Z', { fill: LEATHER, pen: [LEATHER_EDGE, 1], parent: belt, effects: leather });
draw('pouch_r', 'M90 45 C94 43.4 102 43.4 106 45 L105 59 C104.4 62.4 91.6 62.4 91 59 Z', { fill: LEATHER, pen: [LEATHER_EDGE, 1], parent: belt, effects: leather });
for (const x of [30.4, 98]) oval('stud', x, 51, 1.8, 1.8, { fill: '#f2b938', parent: belt, effects: { bevel: [1.2, 0.6, 0.8], outer: [1.5, 0, 0.5] } });
run(DocumentCommand.createMoveNodes(only(belt), head, NodeMoveType.Before, NodeChildType.Main));

// The hat is drawn at full head width and shrunk toward its brim, so the ears stick out beside it.
const hat = (d) => d.replace(/(-?[\d.]+) (-?[\d.]+)/g, (_, x, y) => `${(64 + (x - 64) * 0.8).toFixed(2)} ${(57 + (y - 57) * 0.84).toFixed(2)}`);
const shell = { bevel: [6, 5, 0.6], inner: [6, 0.4], outer: [6, 0, 0.55] };
draw('hat_dome', hat('M42.6 55 C41.6 38 50 27.6 64 27.6 C78 27.6 86.4 38 85.4 55 C76 50.6 52 50.6 42.6 55 Z'), { fill: HAT, pen: [HAT_EDGE, 0.9], parent: head, effects: shell });
for (const side of [-1, 1]) {
  const x = (d) => (64 + side * d).toFixed(2);
  draw('hat_rib', hat(`M${x(9.6)} 32.6 C${x(12.8)} 36.4 ${x(14)} 43 ${x(14)} 50.6 L${x(17)} 51.2 C${x(17)} 43.6 ${x(15)} 37.4 ${x(12)} 33.8 Z`), { fill: '#ffd34a', parent: head, effects: { bevel: [1.4, 1, 0.65], outer: [2, 0, 0.35] } });
}
draw('hat_ridge', hat('M59.4 27.8 C60.6 25 67.4 25 68.6 27.8 L70 51 L58 51 Z'), { fill: '#ffd34a', pen: [HAT_EDGE, 0.6], parent: head, effects: { bevel: [2.5, 1.5, 0.65], inner: [2, 0.3], outer: [3, 0, 0.45] } });
draw('hat_brim', hat('M38 56.4 C46 49.6 82 49.6 90 56.4 C92 59.4 89.6 61.8 86 60.8 C74 57.2 54 57.2 42 60.8 C38.4 61.8 36 59.4 38 56.4 Z'), { fill: HAT, pen: [HAT_EDGE, 0.9], parent: head, effects: { bevel: [2.5, 1.5, 0.65], inner: [3, 0.4], outer: [5, 0, 0.55] } });

png('cat09');
png('cat09_head', [head]);
png('cat09_body', [body, belt]);
png('cat09_tail', [get('tail')]);
save('cat09_handy');

open('cat01_hand');
recolor(get('cat_hand'), CREAM);
png('cat09_hand');
save('cat09_hand');
