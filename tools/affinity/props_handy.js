// template: cat01
// crop: mousetrap = sheet_mousetrap 32 32 64 64
// crop: mousetrap_snapped = sheet_mousetrap_snapped 32 32 64 64
// crop: toolbox = sheet_toolbox 32 32 64 64
// crop: spring = sheet_spring 32 32 64 64
// crop: spark = sheet_spark 32 32 48 48
// Props of the Handy Cat, and the spark of a Ninja star hitting a mouse.
const WOOD = '#cf9d5c', WOOD_EDGE = '#6a441d', STEEL = '#c2cad8', STEEL_EDGE = '#3a4256';
const steel = { bevel: [1.6, 0.6, 0.8], inner: [1.5, 0.3], outer: [2.5, 0, 0.6] };

// Seen from above, with the bait on the left: a mouse walks onto it from there.
function trap(snapped) {
  draw('board', 'M7 14 L57 14 C59 14 60 15 60 17 L60 47 C60 49 59 50 57 50 L7 50 C5 50 4 49 4 47 L4 17 C4 15 5 14 7 14 Z', { fill: WOOD, pen: [WOOD_EDGE, 1.2], effects: { bevel: [3, 1.5, 0.65], inner: [4, 0.35], outer: [5, 0, 0.6] } });
  for (const [y, a, b] of [[19, 8, 40], [25.5, 28, 56], [38, 30, 57], [44.6, 9, 44]]) draw('grain', `M${a} ${y} C${a + 10} ${y - 1.2} ${b - 10} ${y + 1.2} ${b} ${y}`, { pen: [rgb('#8d5f2c', 120), 1] });
  draw('plate', 'M10 25 L25 25 L25 39 L10 39 Z', { fill: '#c9803a', pen: ['#5e3512', 0.9], effects: { bevel: [1.6, 0.8, 0.7], outer: [2, 0, 0.5] } });
  draw('cheese', 'M11.6 36.6 L15.4 26 C20.4 26.4 24 30.4 24.4 36.6 Z', { fill: '#ffdf2b', pen: ['#a06d08', 0.9], effects: { bevel: [2.4, 1.2, 0.7], inner: [2, 0.35], outer: [2.5, 0, 0.55] } });
  for (const [x, y, r] of [[16.4, 33.4, 1.4], [20.4, 32, 1.1], [17.2, 29.2, 0.9]]) oval('cheese_hole', x, y, r, r, { fill: '#c98f12', parent: null });
  if (!snapped) draw('trigger', 'M23 32 L55 32', { pen: ['#8b93a6', 1.8], effects: steel });
  const end = snapped ? 8 : 55;
  const bend = snapped ? 3 : -3;
  draw('bar', `M32 19 L${end + bend} 19 C${end} 19 ${end} 19 ${end} 22 L${end} 42 C${end} 45 ${end} 45 ${end + bend} 45 L32 45`, { pen: [STEEL, 3], effects: steel });
  draw('axle', 'M32 16.6 L32 47.4', { pen: ['#8f98ac', 2.6], effects: steel });
  for (const y of [20.6, 24, 27.4, 36.6, 40, 43.4]) draw('coil', `M28.4 ${y + 1.2} L35.6 ${y - 1.2}`, { pen: [STEEL, 2.6], effects: steel });
}

prop('mousetrap', () => trap(false));
prop('mousetrap_snapped', () => trap(true));

prop('toolbox', () => {
  const box = { bevel: [3, 1.5, 0.65], inner: [4, 0.4], outer: [5, 0, 0.6] };
  draw('handle', 'M21 25 L21 16 C21 13 23 11.4 26 11.4 L38 11.4 C41 11.4 43 13 43 16 L43 25', { pen: ['#4a5266', 4], effects: { bevel: [2, 1, 0.75], outer: [3, 0, 0.55] } });
  draw('wrench', 'M46 27 L51.4 13 C48.6 11.6 48.4 7.6 51.4 5.4 L52.6 9.4 L56 9.6 L58 6.8 C60 10.6 58 14.4 54.8 14.4 L50.4 28 Z', { fill: STEEL, pen: [STEEL_EDGE, 0.9], effects: steel });
  draw('box', 'M8 30 C8 27 10 25 13 25 L51 25 C54 25 56 27 56 30 L58 52 C58 55 56 57 53 57 L11 57 C8 57 6 55 6 52 Z', { fill: '#d5322c', pen: ['#5f0f0e', 1.2], effects: box });
  draw('lid', 'M7.4 36 L56.6 36 L56.9 39.6 L7.1 39.6 Z', { fill: '#8e1c1a', effects: { bevel: [1.2, 0.6, 0.6] } });
  draw('latch', 'M26.6 33 L37.4 33 L37.4 44 C37.4 46 36 47 34.4 47 L29.6 47 C28 47 26.6 46 26.6 44 Z', { fill: '#f2b938', pen: ['#6e4c12', 1], effects: { bevel: [2, 1, 0.75], outer: [3, 0, 0.5] } });
});

prop('spring', () => {
  const coil = { bevel: [2.6, 1, 0.8], inner: [2, 0.3], outer: [3.5, 0, 0.6] };
  for (let i = 0; i < 4; i++) {
    const y = 13 + i * 9.6;
    draw('coil_back', `M49 ${y - 2} C46 ${y + 4} 18 ${y + 6} 15 ${y + 11.6}`, { pen: ['#69738a', 3.6], effects: coil });
  }
  for (let i = 0; i < 5; i++) {
    const y = 13 + i * 9.6;
    draw('coil', `M15 ${y + 2} C17 ${y + 7} 45 ${y + 3} 49 ${y - 2}`, { pen: [STEEL, 5], effects: coil });
  }
});

prop('spark', () => {
  const star = (points, long, short, turn) => {
    let d = '';
    for (let i = 0; i < points * 2; i++) {
      const a = turn + i * Math.PI / points, r = i % 2 ? short : long;
      d += `${i ? 'L' : 'M'}${(24 + Math.cos(a) * r).toFixed(2)} ${(24 + Math.sin(a) * r).toFixed(2)} `;
    }
    return d + 'Z';
  };
  draw('spark_rays', star(4, 14, 3.4, Math.PI / 4), { fill: '#ffb52e' });
  draw('spark_star', star(4, 22, 4, 0), { fill: '#ffe06a' });
  draw('spark_core', star(4, 13, 3, 0), { fill: '#fffdf0' });
});
