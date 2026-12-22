// Drawing helpers shared by the sprite scripts in this folder. tools/affinity/build.py puts this file in
// front of each script and runs both inside Affinity through its MCP server.
// WORK is the working folder on the Desktop, the only place Affinity scripts may read and write.
'use strict';
const { Document, FileExportOptions } = require('/document.js');
const { CurveBuilder, PolyCurve } = require('/geometry.js');
const { PolyCurveNodeDefinition, ShapeNodeDefinition, ContainerNodeDefinition } = require('/nodes.js');
const { FillDescriptor } = require('/fills.js');
const { RGBA8 } = require('/colours.js');
const { LineStyleDescriptor } = require('/linestyle.js');
const { AddChildNodesCommandBuilder, DocumentCommand } = require('/commands.js');
const { Selection } = require('/selections.js');
const { NodeChildType, NodeMoveType } = require('affinity:dom');
const { ShapeEllipse } = require('/shapes.js');

let doc = null;
// One layer whose bevel, inner shadow and outer shadow are the source for every new layer's effects.
let style = null;
// Added to every coordinate of path() and oval(), so a small prop can be drawn from its own 0, 0.
let origin = [0, 0];

const rgb = (hex, alpha = 255) => {
  const v = parseInt(hex.slice(1), 16);
  return RGBA8((v >> 16) & 255, (v >> 8) & 255, v & 255, alpha);
};
const only = (node) => Selection.create(doc, [node]);
const run = (cmd) => { doc.executeCommand(cmd); return cmd; };

function open(name) {
  doc = Document.load(`${WORK}/${name}.afdesign`);
  return doc.currentSpread;
}

/** Every node called `name` below `root`, in drawing order. */
function all(name, root = doc.rootNode) {
  const found = [];
  for (const child of root.children) {
    if ((child.userDescription || child.defaultDescription) === name) found.push(child);
    found.push(...all(name, child));
  }
  return found;
}
const get = (name, index = 0, root = undefined) => {
  const node = all(name, root)[index];
  if (!node) throw new Error(`no layer "${name}" #${index}`);
  return node;
};

const effectOf = (node, kind) => node.layerEffectsInterface.effects.find((e) => e[Symbol.toStringTag] === kind + 'LayerEffect');

/** Takes the effects of an existing layer as the style for the layers drawn after this call. */
function styleFrom(node) {
  style = { bevel: effectOf(node, 'BevelEmboss'), inner: effectOf(node, 'InnerShadow'), outer: effectOf(node, 'OuterShadow') };
}

/** Sets effects from the style. bevel: [radius, soften, opacity], inner: [radius, opacity], outer: [radius, intensity, opacity]. */
function fx(node, { bevel, inner, outer }) {
  const target = only(node);
  if (bevel) {
    const e = style.bevel;
    e.radius = bevel[0]; e.soften = bevel[1] ?? bevel[0]; e.opacity = bevel[2] ?? 0.5; e.depth = 5; e.enabled = true;
    run(DocumentCommand.createSetBevelEmbossLayerEffect(target, e));
  }
  if (inner) {
    const e = style.inner;
    e.radius = inner[0]; e.opacity = inner[1] ?? 0.5; e.enabled = true;
    run(DocumentCommand.createSetInnerShadowLayerEffect(target, e, 0));
  }
  if (outer) {
    const e = style.outer;
    e.radius = outer[0]; e.intensity = outer[1] ?? 0; e.opacity = outer[2] ?? 0.5; e.enabled = true;
    run(DocumentCommand.createSetOuterShadowLayerEffect(target, e, 0));
  }
  return node;
}

/** Builds curves from a small part of SVG path syntax: absolute M, L, C and Z. */
function path(text) {
  const poly = PolyCurve.create();
  let builder = null;
  const flush = () => { if (builder) poly.addCurve(builder.createCurve()); builder = null; };
  for (const [, op, rest] of text.matchAll(/([MLCZ])([^MLCZ]*)/g)) {
    const n = (rest.match(/-?[\d.]+/g) || []).map((v, i) => Number(v) + origin[i % 2]);
    if (op === 'M') { flush(); builder = CurveBuilder.create(); builder.beginXY(n[0], n[1]); }
    if (op === 'L') for (let i = 0; i < n.length; i += 2) builder.lineToXY(n[i], n[i + 1]);
    if (op === 'C') for (let i = 0; i < n.length; i += 6) builder.addBezierXY(...n.slice(i, i + 6));
    if (op === 'Z') { builder.close(); flush(); }
  }
  flush();
  return poly;
}

function add(definition, name, parent, effects) {
  const builder = AddChildNodesCommandBuilder.create();
  builder.setInsertionTarget(parent || doc.currentSpread);
  definition.userDescription = name;
  builder.addNode(definition);
  const node = run(builder.createCommand(false)).newNodes[0];
  if (effects) fx(node, effects);
  return node;
}

const brush = (fill) => (fill ? FillDescriptor.createSolid(typeof fill === 'string' ? rgb(fill) : fill) : FillDescriptor.createNone());

/** Adds a filled and/or stroked path. `pen` is [color, width]. */
function draw(name, text, { fill, pen, parent, effects } = {}) {
  return add(PolyCurveNodeDefinition.create(path(text), brush(fill), brush(pen && pen[0]), LineStyleDescriptor.createDefault(pen ? pen[1] : 0)), name, parent, effects);
}

/** Adds an ellipse from its center and radii. */
function oval(name, cx, cy, rx, ry, { fill, pen, parent, effects } = {}) {
  const box = { x: cx - rx + origin[0], y: cy - ry + origin[1], width: rx * 2, height: ry * 2 };
  return add(ShapeNodeDefinition.create(ShapeEllipse.create(), box, brush(fill), brush(pen && pen[0]), LineStyleDescriptor.createDefault(pen ? pen[1] : 0)), name, parent, effects);
}

/** Adds an empty group-like layer to draw into. */
const layer = (name, parent) => add(ContainerNodeDefinition.create(name), name, parent);

const recolor = (node, fill) => run(DocumentCommand.createSetBrushFill(only(node), brush(fill)));
const repen = (node, fill) => run(DocumentCommand.createSetPenFill(only(node), brush(fill)));
const show = (node, visible = true) => run(DocumentCommand.createSetVisibility(only(node), visible));
const rename = (node, name) => { node.userDescription = name; return node; };

/** Moves a layer to the bottom of its parent, behind everything drawn there. */
function toBack(node, parent) {
  const first = [...parent.children][0];
  if (String(first.nodeId) !== String(node.nodeId)) run(DocumentCommand.createMoveNodes(only(node), first, NodeMoveType.Before, NodeChildType.Main));
  return node;
}

/** Exports only the given top-level layers, at the size of the document. */
function png(name, layers) {
  const top = doc.currentSpread.children.toArray ? doc.currentSpread.children.toArray() : [...doc.currentSpread.children];
  const before = top.map((n) => n.visibilityInterface.isVisible);
  const ids = layers && layers.map((n) => String(n.nodeId));
  if (ids) top.forEach((n) => show(n, ids.includes(String(n.nodeId))));
  doc.export(`${WORK}/out/${name}.png`, FileExportOptions.createWithPresetName('PNG'));
  if (ids) top.forEach((n, i) => show(n, before[i]));
  console.log(`exported ${name}.png`);
}

function save(name) {
  doc.saveAs(`${WORK}/out/${name}.afdesign`);
  doc.close();
  console.log(`saved ${name}.afdesign`);
}

/** Draws a small prop from its own 0, 0 in a new document, and exports it as `sheet_<name>` for a `// crop:` line. */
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
