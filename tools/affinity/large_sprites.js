// template: star
// template: star_empty
// template: cheese
// template: cat01
// template: cat02
// template: cat03
// template: cat05_furry
// template: cat06_sniper
// template: cat07_ninja
// template: cat08_diva
// template: cat09_handy
// template: cat10_lucky
// template: mouse01
// template: mouse02_burrow
// template: mouse03_kangaroo
// template: mouse04_mother
// template: mouse05_prankster
// template: mouse06_king
// folder: report
// crop: cat03_large = cat03_sheet 55 2 384 384
// Exports existing designs three times as large, for the screens that show them larger than the battles do.
// The designs stay as they are: a changed one only needs this script again. Frisky and Witch get a second picture with
// a sad face, for a lost job. The Detective has no design file, so
// cat04_large.png is assets/cat04.png enlarged by the Smooth Generator (gen image upscale).
const SIZE = { width: 384, height: 384 };
const DESIGNS = ['star', 'star_empty', 'cheese', 'cat01', 'cat02', 'cat03', 'cat05_furry', 'cat06_sniper', 'cat07_ninja', 'cat08_diva', 'cat09_handy', 'cat10_lucky',
  'mouse01', 'mouse02_burrow', 'mouse03_kangaroo', 'mouse04_mother', 'mouse05_prankster', 'mouse06_king'];

/** Gives the cat a drooping mouth, tilted lids in the color of its fur and a tear. */
function sadden(name) {
  const head = get('head');
  show(get('Curve', 1, head), false);
  draw('sad_mouth', 'M57.2 90.4 C59 86.2 61.6 85 64 85 C66.4 85 69 86.2 70.8 90.4', { pen: ['#1d1512', 1.8], parent: head });
  const [fur, line, r] = name === 'cat01' ? ['#cf9620', '#6b440a', 4.2] : ['#766a55', '#332b20', 5.4];
  for (const [x, side] of [[name === 'cat01' ? 49.6 : 51.2, -1], [name === 'cat01' ? 78.4 : 76.8, 1]]) {
    const y = name === 'cat01' ? 70.8 : 72;
    const out = x + side * (r + 1), into = x - side * (r + 0.6);
    draw('lid', `M${out} ${y + 1.6} L${into} ${y - r * 0.62} C${into} ${y - r - 1.6} ${x} ${y - r - 2} ${x} ${y - r - 1.6} C${x + side * r * 0.8} ${y - r - 1} ${out} ${y - r * 0.4} ${out} ${y + 1.6} Z`, { fill: fur, parent: head });
    draw('lid_line', `M${out + side * 0.6} ${y + 1.9} L${into - side * 0.4} ${y - r * 0.62 - 0.3}`, { pen: [line, 1.7], parent: head });
  }
  const tear = name === 'cat01' ? 45.8 : 82.4;
  draw('tear', `M${tear} 74.6 C${tear + 1.4} 77.4 ${tear + 2.7} 79 ${tear + 2.7} 80.8 C${tear + 2.7} 82.5 ${tear + 1.5} 83.6 ${tear} 83.6 C${tear - 1.5} 83.6 ${tear - 2.7} 82.5 ${tear - 2.7} 80.8 C${tear - 2.7} 79 ${tear - 1.4} 77.4 ${tear} 74.6 Z`,
    { fill: '#8fd3f5', pen: ['#2f7fa8', 0.5], parent: head, effects: { bevel: [2, 1, 0.8], inner: [1.5, 0.4] } });
}

for (const name of DESIGNS) {
  if (ONLY.length && !ONLY.includes(name)) continue;
  open(name);
  // Some designs were last saved with parts of the cat hidden. Other hidden layers are leftovers of the template.
  const hidden = [...doc.currentSpread.children].filter((node) => !node.visibilityInterface.isVisible && ['tail', 'body', 'hands', 'head'].includes(node.userDescription));
  hidden.forEach((node) => show(node));
  // The Fat cat's document is wider than the others, so his picture is cut out of a larger one to the same scale.
  const fat = name === 'cat03';
  const short = name.match(/^(cat|mouse)\d\d/) ? name.match(/^\D+\d\d/)[0] : name;
  doc.export(`${WORK}/out/${short}${fat ? '_sheet' : '_large'}.png`, FileExportOptions.createWithPresetName('PNG'), null, fat ? { width: 496, height: 496 } : SIZE);
  if (name === 'cat01' || name === 'cat02') {
    styleFrom(get('body'));
    sadden(name);
    doc.export(`${WORK}/out/${name}_sad_large.png`, FileExportOptions.createWithPresetName('PNG'), null, SIZE);
  }
  doc.close();
}
