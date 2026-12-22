'use strict';
// Facade atlases (512, RGBA day with transparent glass + RGB night emissive).
// Rendered at 3x (1536) and box-filtered down so 12-row / 6-column grids land on whole pixels.
// Usage: node gen_facade.js <assets/textures dir>
const path = require('path');
const L = require('./lib');
const { clamp, mix, smoothstep } = L;
const OUT = process.argv[2];
const T = 512, S = 3, W3 = T * S;
const WARM = [255, 214, 150], COOL = [205, 225, 255], BLUE = [96, 140, 255];
const PALETTES = { '': { warm: WARM, cool: COOL, blue: BLUE }, '_cool': { warm: COOL, cool: WARM, blue: BLUE } };

function shuffle(a, rng) { for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(rng() * (i + 1)); const t = a[i]; a[i] = a[j]; a[j] = t; } return a; }

// Deterministic per-unit state: lit subset (~40 %), covered subset (~30 %), half-drawn blinds.
function assignStates(n, rng, o) {
  const order = shuffle([...Array(n).keys()], rng);
  const st = []; for (let i = 0; i < n; i++) st.push({ blind: false, half: 0, lit: false, kind: 'warm', bright: 1, lx: 0.5, blindCol: [70, 74, 80] });
  const nLit = Math.round(o.litFrac * n), nBlind = Math.round(o.blindFrac * n);
  const lit = order.filter((i) => !o.eligible || o.eligible(i)).slice(0, nLit);
  lit.forEach((i) => { st[i].lit = true; });
  order.filter((i) => !st[i].lit).slice(0, nBlind).forEach((i) => { st[i].blind = true; });
  const nBlue = Math.round(0.05 * lit.length), nCool = Math.round(0.25 * lit.length);
  lit.forEach((i, k) => { st[i].kind = k < nBlue ? 'blue' : k < nBlue + nCool ? 'cool' : 'warm'; });
  for (let i = 0; i < n; i++) {
    const s = st[i];
    s.bright = s.kind === 'blue' ? 0.55 + 0.25 * rng() : 0.70 + 0.30 * rng();
    s.lx = 0.25 + 0.5 * rng();
    { const bc = o.blindCols[Math.floor(rng() * o.blindCols.length)], k = 0.88 + 0.24 * rng(); s.blindCol = bc.map((v) => v * k); }
    if (!s.blind && rng() < o.halfProb) s.half = 0.28 + 0.34 * rng();
  }
  return st;
}

function paneDay(c, st, u, v, ypx, g) {
  if (st.blind || (st.half > 0 && v < st.half)) {
    let k = 1 - 0.10 * v;
    if (ypx % g.slat < 3) k *= 0.87;
    if (!st.blind && v > st.half - 0.04) k *= 0.72;
    c.r = st.blindCol[0] * k; c.g = st.blindCol[1] * k; c.b = st.blindCol[2] * k; c.a = 1;
  } else {
    let a = Math.max(g.dust, g.a0 * smoothstep(g.fade, 0, v));
    if (g.streak) { const d = (u * 0.9 + v * 1.1) % 0.9; if (d > 0.30 && d < 0.42) a = Math.max(a, 0.07); }
    c.r = g.c[0]; c.g = g.c[1]; c.b = g.c[2]; c.a = a;
  }
}
function paneNight(c, st, u, v, ypx, g) {
  if (!st.lit || st.blind) { c.r = c.g = c.b = 0; return; }
  let k = (1 - 0.30 * v) * (1 - 0.16 * (2 * u - 1) * (2 * u - 1));
  const hs = g.hot || [st.lx];
  for (const hx of hs) k += 0.20 * Math.exp(-(((u - hx) * (u - hx)) / g.hw + ((v - 0.10) * (v - 0.10)) / 0.025));
  if (v > 0.80) k *= mix(1, 0.68, smoothstep(0.80, 0.96, v));
  if (st.half > 0 && v < st.half) { k *= g.halfGlow; if (ypx % g.slat < 3) k *= 0.82; }
  k = Math.min(1, k) * st.bright;
  const col = c.pal[st.kind];
  c.r = col[0] * k; c.g = col[1] * k; c.b = col[2] * k;
}
const setc = (c, r, g, b, d) => { c.r = r + d; c.g = g + d; c.b = b + d; c.a = 1; };

// ---------- A: office tower, 8 x 12, slim mullions, spandrel band per floor ----------
function makeA() {
  const rng = L.mulberry32(0xFACADE0A), cols = 8, rows = 12, cw = 192, ch = 128;
  const st = assignStates(cols * rows, rng, { litFrac: 0.40, blindFrac: 0.30, halfProb: 0.15, blindCols: [[54, 60, 68], [84, 86, 90], [104, 98, 88], [66, 70, 76]] });
  const noise = L.fbm(W3, W3, 24, 3, rng), tone = []; for (let i = 0; i < cols * rows; i++) tone.push((rng() * 2 - 1) * 3.5);
  const G = { c: [14, 20, 28], a0: 0.30, fade: 0.5, dust: 0, slat: 9, hw: 0.035, halfGlow: 0.42 };
  return { name: 'facade_a', units: st, shade(x, y, c, night) {
    const cx = (x / cw) | 0, cy = (y / ch) | 0, lx = x - cx * cw, ly = y - cy * ch;
    const inX = lx >= 7 && lx < 185, inY = ly >= 18 && ly < 110;
    if (inX && inY) { const s = st[cy * cols + cx], u = (lx - 7) / 178, v = (ly - 18) / 92; night ? paneNight(c, s, u, v, ly - 18, G) : paneDay(c, s, u, v, ly - 18, G); return; }
    if (night) { c.r = c.g = c.b = 0; return; }
    const n = noise[y * W3 + x] * 2.6;
    if (!inX) { let d = n; if (lx < 2 || lx >= 190) d += 12; else if (lx >= 5 && lx < 187) d -= 14; setc(c, 92, 96, 103, d); }
    else { const bnd = (ly + 18) % ch, br = ly < 18 ? cy : (cy + 1) % rows; let d = n + tone[br * cols + cx]; if (bnd < 3) d += 18; else if (bnd >= 31) d -= 22; setc(c, 78, 83, 92, d); }
  } };
}

// ---------- B: residential, 6 x 8, punched windows with sills, balcony columns ----------
function makeB() {
  const rng = L.mulberry32(0xFACADE0B), cols = 6, rows = 8, cw = 256, ch = 192;
  const st = assignStates(cols * rows, rng, { litFrac: 0.40, blindFrac: 0.30, halfProb: 0.25, blindCols: [[112, 104, 92], [86, 88, 92], [128, 120, 106], [72, 76, 84]] });
  const noise = L.fbm(W3, W3, 12, 4, rng), grain = L.whiteNoise(T, T, rng);
  const G = { c: [18, 22, 28], a0: 0.36, fade: 0.45, dust: 0, slat: 12, hw: 0.04, halfGlow: 0.45 };
  const FR = [214, 212, 206];
  return { name: 'facade_b', units: st, shade(x, y, c, night) {
    const cx = (x / cw) | 0, cy = (y / ch) | 0, lx = x - cx * cw, ly = y - cy * ch, s = st[cy * cols + cx];
    const n = noise[y * W3 + x] * 4.2 + grain[((y / S) | 0) * T + ((x / S) | 0)] * 2.4;
    const bal = cx % 3 === 1;
    if (bal) {
      // railing and balusters sit in front of everything
      if (lx >= 20 && lx < 236 && ((ly >= 116 && ly < 124) || (ly >= 124 && ly < 176 && (lx - 20) % 12 < 3))) { night ? (c.r = c.g = c.b = 0) : setc(c, 60, 62, 66, ly < 124 ? 8 : 0); return; }
      if (lx >= 14 && lx < 242 && ly >= 174) { night ? (c.r = c.g = c.b = 0) : setc(c, 158, 154, 147, n * 0.6 + (ly < 177 ? 16 : ly >= 188 ? -18 : 0)); return; }
      if (lx >= 34 && lx < 222 && ly >= 40 && ly < 174) {
        const frame = lx < 41 || lx >= 215 || ly < 47 || (lx >= 97 && lx < 103) || (lx >= 153 && lx < 159);
        if (frame) { night ? (c.r = c.g = c.b = 0) : setc(c, FR[0], FR[1], FR[2], n * 0.4); return; }
        const u = (lx - 41) / 174, v = (ly - 47) / 127; night ? paneNight(c, s, u, v, ly - 47, G) : paneDay(c, s, u, v, ly - 47, G); return;
      }
    } else {
      if (lx >= 60 && lx < 196 && ly >= 44 && ly < 146) {
        const frame = lx < 67 || lx >= 189 || ly < 51 || ly >= 139 || (lx >= 125 && lx < 131);
        if (frame) { night ? (c.r = c.g = c.b = 0) : setc(c, FR[0], FR[1], FR[2], n * 0.4); return; }
        const u = (lx - 67) / 122, v = (ly - 51) / 88; night ? paneNight(c, s, u, v, ly - 51, G) : paneDay(c, s, u, v, ly - 51, G); return;
      }
      if (!night && lx >= 52 && lx < 204 && ly >= 146 && ly < 156) { setc(c, 198, 195, 188, n * 0.5 + (ly < 148 ? 10 : 0)); return; }
    }
    if (night) { c.r = c.g = c.b = 0; return; }
    if (ly >= 178) { setc(c, 142, 138, 131, n * 0.6 + (ly < 181 ? 14 : 0)); return; }   // floor slab line
    let k = 1;
    if (ly < 8) k *= 1 - 0.12 * (1 - ly / 8);                                           // shadow under slab
    if (bal && lx >= 14 && lx < 242 && ly < 16) k *= 1 - 0.20 * (1 - ly / 16);          // shadow under balcony
    if (!bal && lx >= 52 && lx < 204 && ly >= 156 && ly < 163) k *= 0.86;               // shadow under sill
    c.r = (172 + n) * k; c.g = (167 + n) * k; c.b = (156 + n) * k; c.a = 1;
  } };
}

// ---------- C: warehouse, 2 x 2 bays, ribbed metal panels, high strip windows (6 x 2 panes each) ----------
function makeC() {
  const rng = L.mulberry32(0xFACADE0C), cw = 768, ch = 768;
  const strips = shuffle([0, 1, 2, 3], rng).slice(0, 2);
  const st = assignStates(48, rng, { litFrac: 0.40, blindFrac: 0.30, halfProb: 0, eligible: (i) => strips.includes((i / 12) | 0), blindCols: [[96, 104, 102], [110, 94, 82], [120, 122, 124], [78, 84, 88]] });
  const noise = L.fbm(W3, W3, 16, 4, rng), drip = L.normalize(L.valueNoise(W3, W3, 96, 4, rng));
  const G = { c: [30, 34, 36], a0: 0.24, fade: 0.6, dust: 0.08, slat: 1e9, hw: 0.08, halfGlow: 1 };
  return { name: 'facade_c', units: st, shade(x, y, c, night) {
    const cx = (x / cw) | 0, cy = (y / ch) | 0, lx = x - cx * cw, ly = y - cy * ch;
    if (lx >= 86 && lx < 682 && ly >= 110 && ly < 274) {
      if (lx >= 96 && lx < 672 && ly >= 120 && ly < 264) {
        const px = (lx - 96) % 96, py = (ly - 120) % 72, pc = ((lx - 96) / 96) | 0, pr = ((ly - 120) / 72) | 0;
        if (px >= 3 && px < 93 && py >= 3 && py < 69) {
          const s = st[(cy * 2 + cx) * 12 + pr * 6 + pc], u = (px - 3) / 90, v = (py - 3) / 66;
          night ? paneNight(c, s, u, v, py, G) : paneDay(c, s, u, v, py, G); return;
        }
      }
      night ? (c.r = c.g = c.b = 0) : setc(c, 72, 76, 82, noise[y * W3 + x] * 1.5 + (ly < 113 ? 10 : 0)); return;
    }
    if (night) { c.r = c.g = c.b = 0; return; }
    const n = noise[y * W3 + x] * 3.6;
    if (lx >= 80 && lx < 688 && ly >= 274 && ly < 284) { setc(c, 176, 178, 182, n * 0.5 + (ly < 277 ? 10 : 0)); return; }
    const p = (x % 48) / 48, ys = y % 384;
    let d = n + 6 * Math.cos(6.2832 * (p - 0.5));
    if (p < 0.0625) d -= 17; else if (p < 0.125) d += 8;                 // rib groove + highlight
    if (ys < 4) d -= 22; else if (ys < 8) d += 9;                        // horizontal panel seam every 128 px
    d -= clamp(drip[y * W3 + x], 0, 2) * 6 * Math.exp(-ys / 150);        // dirt running down from seams
    if (lx >= 80 && lx < 688 && ly >= 284 && ly < 294) d -= 16;          // shadow under sill
    setc(c, 150, 154, 160, d);
  } };
}

// ---------- D: shopfront / podium, 4 x 2 bays, large glazing, fascia band, stall riser ----------
function makeD() {
  const cols = 4, cw = 384, ch = 768;
  let rng, st, seed = 0xFACADE0D;
  for (;; seed++) { // step the seed until both rows of bays have a lit and an unlit bay (still deterministic)
    rng = L.mulberry32(seed);
    st = assignStates(8, rng, { litFrac: 0.40, blindFrac: 0.25, halfProb: 0.25, blindCols: [[104, 108, 112], [92, 96, 102]] });
    const top = st.slice(0, 4).filter((s) => s.lit).length, bot = st.slice(4).filter((s) => s.lit).length;
    if (top >= 1 && bot >= 1) break;
  }
  const noise = L.fbm(W3, W3, 16, 3, rng);
  const G = { c: [12, 16, 22], a0: 0.24, fade: 0.35, dust: 0, slat: 15, hw: 0.012, halfGlow: 0, hot: [0.2, 0.5, 0.8], streak: true };
  const FRM = [46, 48, 52];
  return { name: 'facade_d', units: st, shade(x, y, c, night) {
    const cx = (x / cw) | 0, cy = (y / ch) | 0, lx = x - cx * cw, ly = y - cy * ch, s = st[cy * cols + cx];
    const n = night ? 0 : noise[y * W3 + x] * 2.4, door = cx % 2 === 1;
    const zero = () => { c.r = c.g = c.b = 0; };
    if (ly < 150) {                                                        // slab edge + fascia / sign band
      if (night) return zero();
      if (ly < 26) return setc(c, 178, 176, 170, n + (ly < 3 ? 12 : ly >= 22 ? -20 : 0));
      return setc(c, 58, 60, 66, n * 0.7 + (ly >= 144 ? 62 : 0) + (lx < 2 || lx >= 382 ? -12 : 0));
    }
    if (lx < 30 || lx >= 354) { if (night) return zero(); return setc(c, 166, 164, 158, n + (lx >= 26 && lx < 30 || lx >= 354 && lx < 358 ? -22 : lx < 3 || lx >= 381 ? 8 : 0)); } // pilaster
    if (ly < 162) { if (night) return zero(); return setc(c, FRM[0], FRM[1], FRM[2], n * 0.5); }
    const inDoor = door && lx >= 110 && lx < 274, bottom = inDoor ? 700 : 694;
    if (ly >= bottom) {                                                    // riser / door kick plate
      if (night) return zero();
      if (inDoor) return setc(c, 52, 54, 58, n * 0.5 + (ly < 704 ? 30 : 0));
      return setc(c, 78, 78, 82, n + (ly < 698 ? 46 : 0));
    }
    const u = (lx - 30) / 324, v = clamp((ly - 162) / 532, 0, 1);
    if (s.blind || (s.half > 0 && v < s.half)) { night ? zero() : paneDay(c, s, u, v, ly - 162, G); return; }   // roller shutter covers frames too
    let frame = (ly >= 286 && ly < 296);
    if (ly >= 296) {
      if (door) frame = frame || (lx >= 110 && lx < 118) || (lx >= 188 && lx < 196) || (lx >= 266 && lx < 274) || (inDoor && ly >= 654);
      else frame = frame || (lx >= 188 && lx < 196);
    }
    if (frame) { if (night) return zero(); return setc(c, FRM[0], FRM[1], FRM[2], n * 0.5); }
    if (door && ly >= 470 && ly < 540 && ((lx >= 176 && lx < 182) || (lx >= 202 && lx < 208))) { if (night) return zero(); return setc(c, 150, 152, 156, 0); }
    night ? paneNight(c, s, u, v, ly - 162, G) : paneDay(c, s, u, v, ly - 162, G);
  } };
}

function alphaBleed(rgb, A) { // fill RGB of fully transparent pixels from their neighbours (wrap-around)
  const N = T * T, known = new Uint8Array(N); let left = 0;
  for (let i = 0; i < N; i++) { known[i] = A[i] > 0 ? 1 : 0; if (!known[i]) left++; }
  while (left > 0) {
    const add = [];
    for (let y = 0; y < T; y++) for (let x = 0; x < T; x++) {
      const i = y * T + x; if (known[i]) continue;
      let r = 0, g = 0, b = 0, k = 0;
      for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
        const j = ((y + dy + T) % T) * T + ((x + dx + T) % T);
        if (known[j]) { r += rgb[j * 3]; g += rgb[j * 3 + 1]; b += rgb[j * 3 + 2]; k++; }
      }
      if (k) add.push(i, r / k, g / k, b / k);
    }
    if (!add.length) break;
    for (let q = 0; q < add.length; q += 4) { const i = add[q]; rgb[i * 3] = add[q + 1]; rgb[i * 3 + 1] = add[q + 2]; rgb[i * 3 + 2] = add[q + 3]; known[i] = 1; left--; }
  }
}

function render(spec) {
  const N = T * T, c = { r: 0, g: 0, b: 0, a: 1, pal: PALETTES[''] };
  // day (premultiplied accumulation)
  const acc = new Float32Array(N * 3), accA = new Float32Array(N);
  for (let y = 0; y < W3; y++) for (let x = 0; x < W3; x++) {
    spec.shade(x, y, c, false);
    const i = ((y / S) | 0) * T + ((x / S) | 0);
    acc[i * 3] += c.r * c.a; acc[i * 3 + 1] += c.g * c.a; acc[i * 3 + 2] += c.b * c.a; accA[i] += c.a;
  }
  const rgb = new Float32Array(N * 3), A = new Uint8Array(N);
  for (let i = 0; i < N; i++) {
    A[i] = Math.round(clamp(accA[i] / (S * S), 0, 1) * 255);
    if (A[i] > 0) { rgb[i * 3] = acc[i * 3] / accA[i]; rgb[i * 3 + 1] = acc[i * 3 + 1] / accA[i]; rgb[i * 3 + 2] = acc[i * 3 + 2] / accA[i]; }
  }
  alphaBleed(rgb, A);
  const day = new Uint8Array(N * 4);
  for (let i = 0; i < N; i++) { for (let k = 0; k < 3; k++) day[i * 4 + k] = Math.round(clamp(rgb[i * 3 + k], 0, 255)); day[i * 4 + 3] = A[i]; }
  const dir = path.join(OUT, 'facade'), sizes = {};
  sizes[spec.name] = L.writePNG(path.join(dir, spec.name + '.png'), T, T, 4, day);
  for (const suffix of Object.keys(PALETTES)) {
    c.pal = PALETTES[suffix];
    const nacc = new Float32Array(N * 3);
    for (let y = 0; y < W3; y++) for (let x = 0; x < W3; x++) {
      spec.shade(x, y, c, true);
      const i = ((y / S) | 0) * T + ((x / S) | 0);
      nacc[i * 3] += c.r; nacc[i * 3 + 1] += c.g; nacc[i * 3 + 2] += c.b;
    }
    const night = new Uint8Array(N * 3);
    for (let i = 0; i < N * 3; i++) night[i] = Math.round(clamp(nacc[i] / (S * S), 0, 255));
    const nm = spec.name + '_night' + suffix;
    sizes[nm] = L.writePNG(path.join(dir, nm + '.png'), T, T, 3, night);
  }
  const u = spec.units, n = u.length, lit = u.filter((s) => s.lit);
  const cnt = (k) => lit.filter((s) => s.kind === k).length;
  console.log(spec.name, JSON.stringify(sizes), `units ${n} lit ${lit.length} (${(100 * lit.length / n).toFixed(1)}%) warm ${cnt('warm')} cool ${cnt('cool')} blue ${cnt('blue')} covered ${u.filter((s) => s.blind).length} half ${u.filter((s) => s.half > 0).length}`);
}
[makeA, makeB, makeC, makeD].forEach((m) => render(m()));
