// template: cat01
// crop: ninja_star = sheet_ninja_star 32 32 64 64
// crop: microphone = sheet_microphone 32 32 64 64
// crop: music_note = sheet_music_note 32 32 48 48
// crop: rose = sheet_rose 32 32 64 64
// crop: fright_mark = sheet_fright_mark 32 32 40 56
// crop: cucumber = sheet_cucumber 32 32 72 32
// Props of the Ninja Cat, Diva Cat and Prankster mouse. Each one is drawn from 0, 0 in a document of its own.
const GOLD = '#f2b938', GOLD_EDGE = '#6e4c12';
const solid = { bevel: [3.5, 2, 0.65], inner: [4, 0.45], outer: [4, 0, 0.55] };

function prop(name, paint) {
  open('cat01');
  styleFrom(get('body'));
  for (const node of [...doc.currentSpread.children]) node.delete();
  origin = [32, 32];
  paint();
  origin = [0, 0];
  png(`sheet_${name}`);
  save(name);
}

prop('ninja_star', () => {
  const at = (a, r) => `${(32 + Math.cos(a) * r).toFixed(2)} ${(32 + Math.sin(a) * r).toFixed(2)}`;
  let blade = '';
  for (let i = 0; i < 4; i++) {
    const a = i * Math.PI / 2 - Math.PI / 2;
    blade += `${i ? 'L' : 'M'}${at(a, 26)} C${at(a + 0.16, 17)} ${at(a + 0.42, 11)} ${at(a + Math.PI / 4, 10)} C${at(a + Math.PI / 2 - 0.42, 11)} ${at(a + Math.PI / 2 - 0.16, 17)} ${at(a + Math.PI / 2, 26)} `;
  }
  draw('blade', blade + 'Z', { fill: '#aab4c6', pen: ['#262b38', 1.2], effects: { bevel: [5, 1, 0.8], inner: [4, 0.4], outer: [4, 0, 0.6] } });
  oval('ring', 32, 32, 6, 6, { fill: '#4a5266', pen: ['#262b38', 1], effects: { bevel: [2, 1, 0.7] } });
  oval('hole', 32, 32, 2.8, 2.8, { fill: '#14161c' });
});

prop('microphone', () => {
  draw('mic_handle', 'M25.5 29 L38.5 29 L35.6 57 C35.4 60 28.6 60 28.4 57 Z', { fill: '#4a4460', pen: ['#1c1828', 1], effects: solid });
  oval('mic_head', 32, 17.4, 12.6, 12.6, { fill: '#c3c9d8', pen: ['#3a4054', 1.1], effects: { bevel: [6, 5, 0.75], inner: [6, 0.5], outer: [4, 0, 0.55] } });
  for (const d of [-6, 0, 6]) {
    const w = Math.sqrt(11.4 * 11.4 - d * d);
    draw('mic_mesh', `M${32 + d} ${17.4 - w} C${32 + d * 1.5} ${17.4 - w / 3} ${32 + d * 1.5} ${17.4 + w / 3} ${32 + d} ${17.4 + w} M${32 - w} ${17.4 + d} C${32 - w / 3} ${17.4 + d * 1.5} ${32 + w / 3} ${17.4 + d * 1.5} ${32 + w} ${17.4 + d}`, { pen: [rgb('#4c546c', 170), 0.9] });
  }
  draw('mic_collar', 'M23.6 27 C28 29.4 36 29.4 40.4 27 L39.8 32 C36 34 28 34 24.2 32 Z', { fill: GOLD, pen: [GOLD_EDGE, 0.9], effects: { bevel: [2, 1, 0.75], outer: [3, 0, 0.5] } });
});

prop('music_note', () => {
  draw('note', 'M16 12 L40 6.4 L40 33 C40 37.4 35.6 40.4 31.4 40 C27.4 39.4 26 35.8 28.4 32.6 C30.4 30 33.4 29.2 36 29.8 L36 15.4 L20 19.2 L20 37.6 C20 42 15.6 45 11.4 44.6 C7.4 44 6 40.4 8.4 37.2 C10.4 34.6 13.4 33.8 16 34.4 Z', { fill: GOLD, pen: [GOLD_EDGE, 1.1], effects: { bevel: [2.4, 1, 0.75], inner: [2, 0.35], outer: [4, 0, 0.6] } });
});

prop('rose', () => {
  draw('rose_stem', 'M30.4 33 C29 43 29.4 52 33 61 L36.6 60 C33.4 51 33 43 34 33 Z', { fill: '#3f9440', effects: { bevel: [2, 1, 0.6], outer: [3, 0, 0.5] } });
  draw('rose_leaf', 'M31.6 50 C36 41 44 40 51 43.4 C48 51 40 54 31.6 50 Z', { fill: '#4eae4c', effects: { bevel: [3, 2, 0.6], inner: [3, 0.4], outer: [3, 0, 0.5] } });
  for (let i = 0; i < 5; i++) {
    const a = i / 5 * Math.PI * 2 - Math.PI / 2;
    oval('rose_petal', 32 + Math.cos(a) * 8.6, 21.5 + Math.sin(a) * 8.6, 9, 9, { fill: '#d3203f', effects: { bevel: [4, 3, 0.55], inner: [5, 0.5], outer: [3, 0, 0.45] } });
  }
  oval('rose_heart', 32, 21.5, 8, 8, { fill: '#dc2f4e', effects: { bevel: [3, 2, 0.6], inner: [4, 0.5], outer: [3, 0, 0.5] } });
  draw('rose_curl', 'M27.6 22.4 C27.4 17.4 35.6 16.6 36.4 21.4 C36.8 25.4 31 26.2 31 22.6', { pen: ['#8c1029', 1.6] });
});

prop('fright_mark', () => {
  const alarm = { bevel: [3.5, 2, 0.7], inner: [3, 0.4], outer: [5, 0.1, 0.6] };
  draw('mark_bar', 'M12.6 5.6 C16 3.6 24 3.6 27.4 5.6 L23.6 33 C22.6 35.4 17.4 35.4 16.4 33 Z', { fill: '#ffd02e', pen: ['#8e1a12', 1.8], effects: alarm });
  oval('mark_dot', 20, 44.4, 5.4, 5.4, { fill: '#ffd02e', pen: ['#8e1a12', 1.8], effects: alarm });
});

prop('cucumber', () => {
  draw('cucumber', 'M8 16 C8 9 14 7.4 22 7.8 C34 8.4 46 8 54 8.6 C61 9.4 64 12 64 16 C64 20.4 60 23 53 23.6 C44 24.4 32 24.6 21 24.4 C12 24.2 8 22 8 16 Z', { fill: '#4fa33f', effects: { bevel: [6, 5, 0.6], inner: [6, 0.5], outer: [4, 0, 0.55] } });
  for (const [y, c] of [[12.4, 0.4], [19.6, -0.4]]) draw('cucumber_stripe', `M15 ${y} C29 ${y - c} 43 ${y - c} 57 ${y}`, { pen: [rgb('#a6d66e', 150), 1.3] });
  for (const [x, y] of [[18, 16], [27, 15.4], [36, 16.4], [45, 15.6], [54, 16.2]]) oval('cucumber_bump', x, y, 1.3, 1.3, { fill: '#2f7a2c', effects: { bevel: [1, 0.5, 0.7] } });
  draw('cucumber_stalk', 'M63 14 L67.6 13.4 L67.6 18.4 L63 18 Z', { fill: '#a98d4c', effects: { bevel: [1.4, 1, 0.6], outer: [2, 0, 0.5] } });
});
