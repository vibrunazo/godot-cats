// template: cat01
// folder: options
// uses: panel
// The parts of the options screen: the clipboard, grooves and a paw knob for sliders and switches, plates for the
// languages, a red button and an icon for each row. The sign and the other buttons come from job_report.js.
const STEEL = { face: ['#8b7a62', '#a3917a', '#b5a48b'] };
const groove = (colors) => (left, top, right, bottom) => draw('groove', big(box(left, top, right, bottom, (bottom - top) / 2)), { fill: shade(colors, top, bottom), pen: ['#5a3a1c', 1.6 * K], effects: { inner: [9 * K, 0.7] } });
const INK = { fill: shade(['#8a5a30', '#5f3a1b'], 6, 74), effects: { bevel: [4 * K, 3 * K, 0.6], inner: [3 * K, 0.4], outer: [4 * K, 0, 0.4] } };

picture('options_board', 1100, 680, () => {
  draw('board', big(box(20, 16, 1080, 658, 28)), { fill: shade(['#c58447', '#96592b', '#633618'], 16, 658), pen: ['#3d200d', 1.8 * K],
    effects: { bevel: [11 * K, 4 * K, 0.65], inner: [9 * K, 0.5], outer: [12 * K, 0, 0.6] } });
  draw('sheet_below', big(place(box(-496, -296, 496, 296, 5), 551, 338, -0.7)), { fill: shade(['#efdfbb', '#d9c08c'], 40, 640), effects: { bevel: [2 * K, 2 * K, 0.5], outer: [5 * K, 0, 0.45] } });
  draw('sheet', big(box(52, 38, 1048, 634, 4)), { fill: shade(['#fffaf0', '#fdf2da', '#f0ddb4'], 38, 634), effects: { bevel: [2.5 * K, 2 * K, 0.5], outer: [6 * K, 0, 0.5] } });
  paw(930, 520, 190, rgb('#e2c995', 80));
});
picture('options_groove', 500, 56, () => groove(['#7d6548', '#a48b68', '#bda581'])(6, 6, 494, 50));
picture('options_fill', 500, 56, () => {
  draw('fill', big(box(12, 12, 488, 44, 16)), { fill: shade(['#ffd860', '#f2ab2c', '#d8831a'], 12, 44), pen: ['#8a5312', 1.2 * K], effects: { bevel: [8 * K, 5 * K, 0.6], inner: [3 * K, 0.4] } });
});
picture('options_switch_off', 164, 80, () => groove(['#7d6548', '#a48b68', '#bda581'])(8, 8, 156, 72));
picture('options_switch_on', 164, 80, () => groove(['#3f7f22', '#5fae33', '#7cc548'])(8, 8, 156, 72));
picture('options_knob', 92, 92, () => {
  draw('rim', big(blob(46, 44, 37, 37)), { fill: shade(GOLD.rim, 7, 81), pen: [GOLD.edge, 1.6 * K], effects: { bevel: [6 * K, 3 * K, 0.75], inner: [3 * K, 0.5], outer: [6 * K, 0, 0.6] } });
  draw('face', big(blob(46, 44, 28, 28)), { fill: shade(['#fff3cf', '#ffe09a', '#f3bd5a'], 16, 72), pen: [GOLD.edge, 1.1 * K], effects: { bevel: [5 * K, 4 * K, 0.5], inner: [3 * K, 0.4] } });
  paw(46, 42, 36, '#9a5f1c', { inner: [2 * K, 0.5] });
});
picture('options_choice', 270, 88, () => draw('face', big(box(10, 8, 260, 78, 20)), { fill: shade(['#f7e7c2', '#e8cf9c', '#d9ba7f'], 8, 78), pen: ['#9b7542', 1.6 * K], effects: { bevel: [5 * K, 4 * K, 0.5], inner: [3 * K, 0.3], outer: [4 * K, 0, 0.45] } }));
picture('options_choice_on', 270, 88, () => plate(10, 8, 260, 78, 22, 7, GOLD, GREEN));
picture('options_button_red', 290, 100, () => plate(10, 8, 280, 88, 25, 8, GOLD, RED));

picture('options_music', 80, 80, () => {
  draw('note', big('M30 17 L68 9 L68 50 C68 57 62 61.5 55.5 61.5 C48.5 61.5 44.5 57.5 44.5 53 C44.5 47 50 42.5 56.5 42.5 C58.5 42.5 60.5 43 62 44 L62 25 L36 30.5 L36 58 C36 65 30 69.5 23.5 69.5 C16.5 69.5 12.5 65.5 12.5 61 C12.5 55 18 50.5 24.5 50.5 C26.5 50.5 28.5 51 30 52 Z'), INK);
});
picture('options_sound', 80, 80, () => {
  draw('horn', big('M10 30 L22 30 L42 13 C44 11.5 46 12.5 46 15 L46 65 C46 67.5 44 68.5 42 67 L22 50 L10 50 C8 50 7 49 7 47 L7 33 C7 31 8 30 10 30 Z'), INK);
  for (const [r, w] of [[13, 5.5], [25, 6]]) {
    const points = [-48, -24, 0, 24, 48].map((a) => [46 + Math.cos(a * Math.PI / 180) * r, 40 + Math.sin(a * Math.PI / 180) * r]);
    draw('wave', big(tube(points, w)), INK);
  }
});
picture('options_language', 80, 80, () => {
  draw('bubble', big('M20 12 L60 12 C68 12 73 17 73 25 L73 43 C73 51 68 56 60 56 L40 56 L24 70 C22.5 71 21 70 21.5 68 L24 56 L20 56 C12 56 7 51 7 43 L7 25 C7 17 12 12 20 12 Z'), INK);
  for (const x of [23, 40, 57]) oval('dot', x * K, 34 * K, 5 * K, 5 * K, { fill: '#fdf2da', effects: { inner: [2 * K, 0.4] } });
});
picture('options_confirm', 80, 80, () => {
  draw('coin', big(blob(40, 40, 32, 32)), INK);
  draw('mark', big([tube([[29, 32], [31, 24.5], [40, 21], [49, 25], [49.5, 33], [42, 38.5], [40, 46]], 6.5), blob(40, 57, 4.4, 4.4)].join(' ')), { fill: '#fdf2da', effects: { inner: [1.5 * K, 0.3] } });
});
