// template: mouse01
// crop: mouse04_body = mouse04 36 34 89 60
// Mother rat: Mouse01 in brown fur with a pink bow behind the ears.
const FUR = '#a37c60';
open('mouse01');
const root = get('body & head');
styleFrom(get('body', 0, root));
for (const node of [get('body', 0, root), get('head', 1, root)]) recolor(node, FUR);
for (const ear of all('Ellipse', root)) recolor(ear, '#d49a86');
for (const eye of all('Circle', root)) recolor(eye, '#1a1210');
const silk = { bevel: [3, 2, 0.6], inner: [4, 0.4], outer: [4, 0, 0.55] };
for (const s of [-1, 1]) draw('bow_loop', `M83.4 64 C79.6 ${64 + s * 3} 75.4 ${64 + s * 8} 76.4 ${64 + s * 12} C77.6 ${64 + s * 13.6} 81 ${64 + s * 11.4} 83.6 ${64 + s * 11.2} C86 ${64 + s * 11.4} 88.6 ${64 + s * 12.6} 89.6 ${64 + s * 10.8} C90.4 ${64 + s * 7.4} 86.8 ${64 + s * 3} 83.4 64 Z`, { fill: '#ee5f9c', parent: root, effects: silk });
oval('bow_knot', 83.4, 64, 3.5, 3.9, { fill: '#f887b6', parent: root, effects: silk });
png('mouse04', [root]);
save('mouse04_mother');
