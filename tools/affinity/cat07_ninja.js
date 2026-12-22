// template: cat01
// template: cat01_hand
// Ninja Cat (Cat07): Cat01 in black fur with amber eyes and a red headband.
const FUR = '#2a2b32', RED = '#cf2329';
open('cat01');
styleFrom(get('body'));
const head = get('head');
for (const node of [get('tail'), get('hand_r'), get('hand_l'), get('body'), ...all('Poly Line', head), get('Ellipse', 0, head)]) recolor(node, FUR);
for (const eye of [get('Ellipse', 1, head), get('Ellipse', 2, head)]) show(eye, false);
for (const line of [...all('Line', head), get('Curve', 1, head)]) repen(line, '#ffffff');

for (const x of [49.6, 78.4]) {
  const side = x < 64 ? 1 : -1;
  oval('eye', x, 71, 5.4, 4.1, { fill: '#f5b52e', parent: head, effects: { inner: [2, 0.5], outer: [8, 0.2] } });
  oval('pupil', x + side * 0.4, 71, 1.5, 3.6, { fill: '#14100c', parent: head });
  oval('glint', x - 1.9, 69.4, 1.15, 1.15, { fill: '#ffffff', parent: head });
}

const cloth = { bevel: [3, 2, 0.6], inner: [4, 0.4], outer: [4, 0, 0.55] };
draw('ribbon_low', 'M91 60 C99 57 106 61 112 60 C117 59 120 58 124 60 C121 63 121 66 121 70 C113 71 103 70 92 64 Z', { fill: RED, parent: head, effects: cloth });
draw('ribbon_high', 'M91 57 C96 49 103 49 109 46 C114 44 116 40 120 38 C120 42 121 46 123 50 C113 54 104 57 93 62 Z', { fill: RED, parent: head, effects: cloth });
draw('headband', 'M41.5 54.4 C52 50.4 76 50.4 86.5 54.4 C90 57 92.4 60 94 63.6 C80 58.6 48 58.6 34 63.6 C35.6 60 38 57 41.5 54.4 Z', { fill: RED, parent: head, effects: cloth });
oval('knot', 91.6, 58.6, 4.6, 5.2, { fill: RED, parent: head, effects: cloth });

png('cat07');
png('cat07_head', [head]);
png('cat07_body', [get('body')]);
png('cat07_tail', [get('tail')]);
save('cat07_ninja');

open('cat01_hand');
recolor(get('cat_hand'), FUR);
png('cat07_hand');
save('cat07_hand');
