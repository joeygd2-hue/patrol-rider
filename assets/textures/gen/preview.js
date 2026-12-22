'use strict';
// Contact sheet: each texture tiled 2x2 at reduced size, plus 1:1 crops centred on the tile corner.
// Usage: node preview.js <assets dir> <out png> <labels json>
const fs = require('fs'), path = require('path');
const L = require('./lib');
const A = process.argv[2], OUTPNG = process.argv[3], LABELS = process.argv[4];
const CELL = 384, GAP = 10, LAB = 22, COLS = 5;
const tex = (p) => L.readPNG(path.join(A, 'textures', p + '.png'));
// sample returns [r,g,b] 0..255 at integer source coords (wrapping)
const plain = (im) => (x, y) => { const i = ((y % im.h) * im.w + (x % im.w)) * im.ch; return im.ch === 1 ? [im.data[i], im.data[i], im.data[i]] : [im.data[i], im.data[i + 1], im.data[i + 2]]; };
const overCore = (im, core) => (x, y) => { const i = ((y % im.h) * im.w + (x % im.w)) * 4, a = im.data[i + 3] / 255; return [0, 1, 2].map((k) => im.data[i + k] * a + core[k] * (1 - a)); };
const nightComp = (day, night) => (x, y) => { const i = ((y % day.h) * day.w + (x % day.w)) * 4, a = day.data[i + 3] / 255, j = ((y % night.h) * night.w + (x % night.w)) * 3; return [0, 1, 2].map((k) => day.data[i + k] * 0.20 * a + night.data[j + k] * (1 - a)); };
const cells = [];
const tiled = (label, im, fn) => cells.push({ label: label + ' (2x2)', w: im.w, fn, mode: 'tiled' });
const crop = (label, im, fn) => cells.push({ label: label + ' 1:1 seam', w: im.w, fn, mode: 'crop' });
const fa = {}; for (const k of ['a', 'b', 'c', 'd']) { fa[k] = tex('facade/facade_' + k); fa[k + 'n'] = tex('facade/facade_' + k + '_night'); }
const core = [38, 50, 62];
for (const k of ['a', 'b', 'c', 'd']) tiled('facade_' + k + ' over dark glass', fa[k], overCore(fa[k], core));
crop('facade_a', fa.a, overCore(fa.a, core));
for (const k of ['a', 'b', 'c', 'd']) tiled('facade_' + k + '_night', fa[k + 'n'], plain(fa[k + 'n']));
const anc = tex('facade/facade_a_night_cool'); tiled('facade_a_night_cool', anc, plain(anc));
for (const k of ['a', 'b', 'c', 'd']) tiled('night composite ' + k, fa[k], nightComp(fa[k], fa[k + 'n']));
tiled('night composite a cool', fa.a, nightComp(fa.a, anc));
const road = {}; for (const n of ['asphalt_color', 'asphalt_normal', 'asphalt_rough', 'asphalt_wet_color', 'asphalt_wet_rough', 'concrete_color', 'concrete_normal', 'concrete_rough', 'asphalt_wet_normal']) road[n] = tex('road/' + n);
for (const n of ['asphalt_color', 'asphalt_normal', 'asphalt_rough', 'asphalt_wet_color', 'asphalt_wet_rough', 'concrete_color', 'concrete_normal', 'concrete_rough', 'asphalt_wet_normal']) tiled(n, road[n], plain(road[n]));
crop('concrete_normal', road.concrete_normal, plain(road.concrete_normal));
for (const n of ['asphalt_color', 'asphalt_normal', 'asphalt_wet_rough', 'concrete_color', 'asphalt_wet_color']) crop(n, road[n], plain(road[n]));

const ROWS = Math.ceil(cells.length / COLS), W = GAP + COLS * (CELL + GAP), H = GAP + ROWS * (CELL + LAB + GAP);
const out = new Uint8Array(W * H * 3).fill(24), labels = [];
cells.forEach((c, n) => {
  const ox = GAP + (n % COLS) * (CELL + GAP), oy = GAP + Math.floor(n / COLS) * (CELL + LAB + GAP) + LAB;
  labels.push({ x: ox, y: oy - LAB + 2, text: c.label });
  for (let y = 0; y < CELL; y++) for (let x = 0; x < CELL; x++) {
    let r = 0, g = 0, b = 0;
    if (c.mode === 'crop') { const p = c.fn(x + c.w - CELL / 2, y + c.w - CELL / 2); r = p[0]; g = p[1]; b = p[2]; }
    else {
      const sc = (2 * c.w) / CELL, ns = Math.ceil(sc); let k = 0;
      for (let sy = 0; sy < ns; sy++) for (let sx = 0; sx < ns; sx++) { const p = c.fn(Math.floor((x + (sx + 0.5) / ns) * sc), Math.floor((y + (sy + 0.5) / ns) * sc)); r += p[0]; g += p[1]; b += p[2]; k++; }
      r /= k; g /= k; b /= k;
    }
    const o = ((oy + y) * W + ox + x) * 3; out[o] = Math.round(r); out[o + 1] = Math.round(g); out[o + 2] = Math.round(b);
  }
});
L.writePNG(OUTPNG, W, H, 3, out);
fs.writeFileSync(LABELS, JSON.stringify(labels));
console.log('sheet', W, H, cells.length, 'cells');
