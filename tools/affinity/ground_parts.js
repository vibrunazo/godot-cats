// template: terrain
// Takes the ground tiles apart, twice as large as the design, so a level can have any ground without losing their shading:
// `road_black` and `road_white` are the road tiles filled with black and with white, from which tools/ground/build.py works out
// what the bevel and the inner shadow do to a color, and `blades_1` to `blades_4` hold single blades of grass, each turned its
// own way in a cell of 102 pixels, so the light still comes from the top left on all of them.
const { TransformBuilder } = require('/geometry.js');
const TWICE = { width: 2048, height: 2048 };
const CELL = 102, ACROSS = 10;
const FOUR_TIMES = { width: 4096, height: 4096 };
const save2 = (name, size = TWICE) => { doc.export(`${WORK}/out/${name}.png`, FileExportOptions.createWithPresetName('PNG'), null, size); console.log(`exported ${name}`); };

const named = (node) => node.userDescription || node.defaultDescription;
const wanted = (part) => !ONLY.length || ONLY.includes(part);

if (wanted('road')) {
  doc = Document.load(`${WORK}/terrain.afdesign`);
  const top = [...doc.currentSpread.children];
  const tiles = top.filter((node) => named(node) === 'Rectangle' && node.getSpreadBaseBox(false).width < 140);
  for (const node of top) if (!tiles.includes(node)) show(node, false);
  for (const [name, color] of [['road_black', '#000000'], ['road_white', '#ffffff']]) {
    for (const tile of tiles) {
      run(DocumentCommand.createSetBrushFill(only(tile), FillDescriptor.createNone()));
      for (const road of tile.children) recolor(road, color);
    }
    save2(name);
  }
  doc.close();
}


for (let sheet = 1; sheet <= 4; sheet++) {
  if (!wanted(`blades_${sheet}`)) continue;
  // A simple generator, so a sheet comes out the same each time.
  let seed = 7 + sheet * 101;
  const random = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; };
  doc = Document.load(`${WORK}/terrain.afdesign`);
  const top = [...doc.currentSpread.children];
  const groups = top.filter((node) => named(node) === 'grass tile');
  for (const node of top) if (!groups.includes(node)) show(node, false);
  const blades = groups.flatMap((group) => [...group.children]);
  // Sheets 1 and 2 show the first and second half of the blades, 3 and 4 the same halves turned another way.
  const half = Math.ceil(blades.length / 2), from = sheet % 2 ? 0 : half;
  const shown = blades.slice(from, from + half);
  for (const blade of blades) if (!shown.includes(blade)) blade.delete();
  shown.forEach((blade, i) => {
    run(DocumentCommand.createTransform(only(blade), new TransformBuilder().rotate(random() * Math.PI * 2).transform));
    const box = blade.getSpreadBaseBox(false);
    const x = (i % ACROSS + 0.5) * CELL, y = (Math.floor(i / ACROSS) + 0.5) * CELL;
    run(DocumentCommand.createTransform(only(blade), new TransformBuilder().translateXY(x - box.x - box.width / 2, y - box.y - box.height / 2).transform));
  });
  for (const [name, color] of [['black', '#000000'], ['white', '#ffffff']]) {
    for (const blade of shown) repen(blade, color);
    save2(`blades_${name}_${sheet}`, FOUR_TIMES);
  }
  doc.close();
}
