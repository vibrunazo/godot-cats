// template: mouse01
// crop: mouse05_body = mouse05 36 34 89 60
// Prankster mouse: Mouse01 in sandy fur with a three-pointed jester's cap with bells.
const FUR = '#d6c39c', PURPLE = '#7d3cc0', GOLD = '#f2bb35', RED = '#d6324a';
open('mouse01');
const root = get('body & head');
styleFrom(get('body', 0, root));
for (const node of [get('body', 0, root), get('head', 1, root)]) recolor(node, FUR);
for (const ear of all('Ellipse', root)) recolor(ear, '#dcae90');
for (const eye of all('Circle', root)) recolor(eye, '#17121c');
const felt = { bevel: [3, 2, 0.6], inner: [4, 0.4], outer: [4, 0, 0.55] };
const bell = (x, y) => oval('bell', x, y, 3.1, 3.1, { fill: '#ffd75e', pen: ['#7a5410', 0.8], parent: root, effects: { bevel: [2, 1, 0.8], inner: [2, 0.4], outer: [3, 0, 0.5] } });
draw('cap_back', 'M91 58.4 C84 58.6 77 60.6 68.6 65.4 C77 66.4 84 69.4 91 69.6 Z', { fill: RED, parent: root, effects: felt });
bell(67.4, 65.6);
for (const [s, fill] of [[-1, PURPLE], [1, GOLD]]) {
  const y = (d) => (64 + s * d).toFixed(2);
  draw('cap_side', `M97.4 64 C97.4 ${y(8)} 94 ${y(14.6)} 87.6 ${y(17.2)} C84 ${y(18.6)} 79.6 ${y(18)} 77 ${y(15.4)} C82.4 ${y(14.4)} 85.4 ${y(10)} 85.6 64 Z`, { fill, parent: root, effects: felt });
  bell(76, 64 + s * 15.6);
}
draw('cap_brim', 'M95.4 55.2 C100.2 59 100.2 69 95.4 72.8 C94 72.2 93.2 71.2 93 70 C95.6 67 95.6 61 93 58 C93.2 56.8 94 55.8 95.4 55.2 Z', { fill: RED, parent: root, effects: { bevel: [2, 1, 0.6], inner: [2, 0.4], outer: [3, 0, 0.5] } });
png('mouse05', [root]);
save('mouse05_prankster');
