'use strict';
// Shared helpers: seeded RNG, periodic noise, wrap blur, PNG encode/decode.
const zlib = require('zlib');
const fs = require('fs');
const path = require('path');

function mulberry32(a) {
  return function () {
    a |= 0; a = (a + 0x6D2B79F5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
const mix = (a, b, t) => a + (b - a) * t;
function smoothstep(e0, e1, x) {
  let t = clamp((x - e0) / (e1 - e0), 0, 1);
  return t * t * (3 - 2 * t);
}

// Periodic value noise: lattice of cx by cy cells wraps exactly at the tile edge.
function valueNoise(W, H, cx, cy, rng) {
  const lat = new Float32Array(cx * cy);
  for (let i = 0; i < lat.length; i++) lat[i] = rng();
  const out = new Float32Array(W * H);
  const xi0 = new Int32Array(W), xi1 = new Int32Array(W), xs = new Float32Array(W);
  for (let x = 0; x < W; x++) {
    const f = ((x + 0.5) / W) * cx, i = Math.floor(f), t = f - i;
    xi0[x] = i % cx; xi1[x] = (i + 1) % cx; xs[x] = t * t * t * (t * (6 * t - 15) + 10);
  }
  for (let y = 0; y < H; y++) {
    const f = ((y + 0.5) / H) * cy, i = Math.floor(f), t = f - i;
    const y0 = (i % cy) * cx, y1 = ((i + 1) % cy) * cx, sy = t * t * t * (t * (6 * t - 15) + 10);
    for (let x = 0; x < W; x++) {
      const a = lat[y0 + xi0[x]], b = lat[y0 + xi1[x]], c = lat[y1 + xi0[x]], d = lat[y1 + xi1[x]];
      const top = a + (b - a) * xs[x], bot = c + (d - c) * xs[x];
      out[y * W + x] = top + (bot - top) * sy;
    }
  }
  return out;
}
function normalize(a) { // zero mean, unit std (in place)
  let m = 0; for (let i = 0; i < a.length; i++) m += a[i]; m /= a.length;
  let v = 0; for (let i = 0; i < a.length; i++) { a[i] -= m; v += a[i] * a[i]; }
  const s = Math.sqrt(v / a.length) || 1;
  for (let i = 0; i < a.length; i++) a[i] /= s;
  return a;
}
// Sum of wrapped value-noise octaves, normalised to zero mean / unit std.
function fbm(W, H, cells, oct, rng, gain = 0.5, cellsY) {
  const out = new Float32Array(W * H);
  let amp = 1, cx = cells, cy = cellsY || cells;
  for (let o = 0; o < oct; o++) {
    const n = valueNoise(W, H, cx, cy, rng);
    for (let i = 0; i < out.length; i++) out[i] += (n[i] - 0.5) * amp;
    amp *= gain; cx *= 2; cy *= 2;
  }
  return normalize(out);
}
function whiteNoise(W, H, rng) {
  const out = new Float32Array(W * H);
  for (let i = 0; i < out.length; i++) out[i] = rng() + rng() + rng() - 1.5;
  return out;
}
// Separable gaussian blur with wrap-around indexing (keeps the field tileable).
function blurWrap(src, W, H, sigma) {
  const r = Math.max(1, Math.ceil(sigma * 3)), k = new Float32Array(2 * r + 1);
  let s = 0; for (let i = -r; i <= r; i++) { k[i + r] = Math.exp(-(i * i) / (2 * sigma * sigma)); s += k[i + r]; }
  for (let i = 0; i < k.length; i++) k[i] /= s;
  const tmp = new Float32Array(W * H), out = new Float32Array(W * H);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    let a = 0; for (let i = -r; i <= r; i++) a += src[y * W + ((x + i) % W + W) % W] * k[i + r];
    tmp[y * W + x] = a;
  }
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    let a = 0; for (let i = -r; i <= r; i++) a += tmp[(((y + i) % H + H) % H) * W + x] * k[i + r];
    out[y * W + x] = a;
  }
  return out;
}
// OpenGL (Y+) tangent normal map from a height field, wrap-around differences.
// strength scales the slope; returns Uint8Array RGB. Image row 0 is the top.
function normalFromHeight(h, W, H, strength, flatten) {
  const out = new Uint8Array(W * H * 3);
  for (let y = 0; y < H; y++) {
    const yu = ((y - 1 + H) % H) * W, yd = ((y + 1) % H) * W;
    for (let x = 0; x < W; x++) {
      const xl = (x - 1 + W) % W, xr = (x + 1) % W;
      let k = strength; if (flatten) k *= flatten[y * W + x];
      const dx = (h[y * W + xr] - h[y * W + xl]) * 0.5 * k;
      const dyDown = (h[yd + x] - h[yu + x]) * 0.5 * k; // slope toward image bottom
      const nx = -dx, ny = dyDown, nz = 1; // +Y is image-up, so ny = -d/dyUp = +d/dyDown
      const l = Math.sqrt(nx * nx + ny * ny + nz * nz);
      const o = (y * W + x) * 3;
      out[o] = Math.round(clamp((nx / l) * 0.5 + 0.5, 0, 1) * 255);
      out[o + 1] = Math.round(clamp((ny / l) * 0.5 + 0.5, 0, 1) * 255);
      out[o + 2] = Math.round(clamp((nz / l) * 0.5 + 0.5, 0, 1) * 255);
    }
  }
  return out;
}
function slopeRms(h, W, H) {
  let s = 0;
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const dx = (h[y * W + (x + 1) % W] - h[y * W + (x - 1 + W) % W]) * 0.5;
    const dy = (h[((y + 1) % H) * W + x] - h[((y - 1 + H) % H) * W + x]) * 0.5;
    s += dx * dx + dy * dy;
  }
  return Math.sqrt(s / (W * H));
}

// ---- PNG ----
const CRC_T = (() => { const t = new Uint32Array(256); for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1; t[n] = c >>> 0; } return t; })();
function crc32(buf) { let c = 0xFFFFFFFF; for (let i = 0; i < buf.length; i++) c = CRC_T[(c ^ buf[i]) & 255] ^ (c >>> 8); return (c ^ 0xFFFFFFFF) >>> 0; }
function chunk(type, data) {
  const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
  const td = Buffer.concat([Buffer.from(type, 'ascii'), data]);
  const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(td));
  return Buffer.concat([len, td, crc]);
}
function filterImage(data, w, h, ch, ft) {
  const stride = w * ch, raw = Buffer.alloc((stride + 1) * h);
  for (let y = 0; y < h; y++) {
    const o = y * (stride + 1); raw[o] = ft;
    for (let i = 0; i < stride; i++) {
      const v = data[y * stride + i];
      const a = i >= ch ? data[y * stride + i - ch] : 0;
      const b = y > 0 ? data[(y - 1) * stride + i] : 0;
      raw[o + 1 + i] = ft === 0 ? v : ft === 1 ? (v - a) & 255 : (v - b) & 255;
    }
  }
  return raw;
}
// data: Uint8Array w*h*channels (1 grey, 3 RGB, 4 RGBA), row 0 = top. 8-bit, no gamma/colour chunks.
function writePNG(file, w, h, ch, data) {
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(w, 0); ihdr.writeUInt32BE(h, 4); ihdr[8] = 8; ihdr[9] = ch === 4 ? 6 : ch === 3 ? 2 : 0;
  let best = null;
  for (const ft of [0, 1, 2]) {
    const z = zlib.deflateSync(filterImage(data, w, h, ch, ft), { level: 9 });
    if (!best || z.length < best.length) best = z;
  }
  const png = Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', best), chunk('IEND', Buffer.alloc(0))]);
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, png);
  return png.length;
}
function readPNG(file) {
  const b = fs.readFileSync(file);
  let p = 8, w = 0, h = 0, ct = 0; const idat = [];
  while (p < b.length) {
    const len = b.readUInt32BE(p), type = b.toString('ascii', p + 4, p + 8), d = b.subarray(p + 8, p + 8 + len);
    if (type === 'IHDR') { w = d.readUInt32BE(0); h = d.readUInt32BE(4); ct = d[9]; if (d[8] !== 8) throw new Error('8-bit only'); }
    else if (type === 'IDAT') idat.push(d);
    p += 12 + len;
  }
  const ch = ct === 6 ? 4 : ct === 2 ? 3 : ct === 0 ? 1 : ct === 4 ? 2 : 0;
  if (!ch) throw new Error('unsupported colour type ' + ct);
  const raw = zlib.inflateSync(Buffer.concat(idat)), stride = w * ch, out = new Uint8Array(stride * h);
  for (let y = 0; y < h; y++) {
    const ft = raw[y * (stride + 1)], o = y * (stride + 1) + 1;
    for (let i = 0; i < stride; i++) {
      const a = i >= ch ? out[y * stride + i - ch] : 0, bb = y > 0 ? out[(y - 1) * stride + i] : 0, c = i >= ch && y > 0 ? out[(y - 1) * stride + i - ch] : 0;
      let v = raw[o + i];
      if (ft === 1) v += a; else if (ft === 2) v += bb; else if (ft === 3) v += (a + bb) >> 1;
      else if (ft === 4) { const pp = a + bb - c, pa = Math.abs(pp - a), pb = Math.abs(pp - bb), pc = Math.abs(pp - c); v += pa <= pb && pa <= pc ? a : pb <= pc ? bb : c; }
      out[y * stride + i] = v & 255;
    }
  }
  return { w, h, ch, data: out };
}
module.exports = { mulberry32, clamp, mix, smoothstep, valueNoise, normalize, fbm, whiteNoise, blurWrap, normalFromHeight, slopeRms, writePNG, readPNG };
