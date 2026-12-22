'use strict';
// Asphalt (1024) and concrete (512) PBR sets. Usage: node gen_road.js <assets/textures dir>
const path = require('path');
const L = require('./lib');
const { clamp, mix, smoothstep } = L;
const OUT = process.argv[2];
const u8 = (v) => Math.round(clamp(v, 0, 255));

function greyRGB(arr01, W, H) { // 0..1 field -> RGB bytes with r=g=b
  const o = new Uint8Array(W * H * 3);
  for (let i = 0; i < W * H; i++) { const v = u8(arr01[i] * 255); o[i * 3] = v; o[i * 3 + 1] = v; o[i * 3 + 2] = v; }
  return o;
}

function asphalt() {
  const W = 1024, H = 1024, N = W * H, rng = L.mulberry32(0x0A5F4171);
  const sd = new Float32Array(N);   // stone brightness delta (8-bit units)
  const cov = new Float32Array(N);  // stone coverage 0..1
  const hg = new Float32Array(N);   // height
  const tw = new Float32Array(N);   // warm/cool tint (-1..1) * coverage
  function stamp(count, rmin, rmax, big) {
    for (let s = 0; s < count; s++) {
      const cx = rng() * W, cy = rng() * H, r = rmin + (rmax - rmin) * Math.pow(rng(), 1.6);
      const asp = 0.62 + 0.38 * rng(), ang = rng() * Math.PI, ca = Math.cos(ang), sa = Math.sin(ang);
      const p3 = rng() * 6.283, p5 = rng() * 6.283, u = rng();
      let d;
      if (big) d = 8 + 24 * rng();
      else if (u < 0.10) d = 36 + 40 * rng();      // bright chips
      else if (u < 0.24) d = -9 + 7 * rng();       // dark stones
      else d = 5 + 26 * rng();                     // ordinary aggregate
      const hv = (0.45 + 0.55 * rng()) * (0.55 + 0.45 * (r / 7));
      const tint = (rng() * 2 - 1) * (u < 0.10 ? 1 : 0.5);
      const R = Math.ceil(r * 1.35 + 1.5), ix = Math.floor(cx), iy = Math.floor(cy);
      for (let dy = -R; dy <= R; dy++) for (let dx = -R; dx <= R; dx++) {
        const px = ix + dx + 0.5 - cx, py = iy + dy + 0.5 - cy;
        const lx = (px * ca + py * sa) / r, ly = (-px * sa + py * ca) / (r * asp);
        const th = Math.atan2(ly, lx);
        const dist = Math.sqrt(lx * lx + ly * ly) / (1 + 0.16 * Math.cos(3 * th + p3) + 0.09 * Math.cos(5 * th + p5));
        if (dist >= 1) continue;
        const a = smoothstep(1.0, 0.72, dist);
        const i = (((iy + dy) % H + H) % H) * W + (((ix + dx) % W + W) % W);
        sd[i] = sd[i] * (1 - a) + d * a;
        tw[i] = tw[i] * (1 - a) + tint * a;
        if (a > cov[i]) cov[i] = a;
        const hh = hv * (1 - dist * dist * dist);
        if (hh > hg[i]) hg[i] = hh;
      }
    }
  }
  stamp(420, 4.6, 7.0, true);
  stamp(5200, 2.6, 4.6, false);
  stamp(30000, 1.1, 2.7, false);

  const fine = L.normalize(L.blurWrap(L.whiteNoise(W, H, rng), W, H, 0.6));   // per-pixel grain
  const grit = L.normalize(L.whiteNoise(W, H, rng));                          // raw sparkle
  const mid = L.fbm(W, H, 40, 3, rng, 0.6);                                   // 6..25 px mottling
  const patch = L.fbm(W, H, 12, 2, rng);                                      // aggregate exposure patches
  const blot = L.fbm(W, H, 4, 2, rng);                                        // faint large blotches

  // luminance
  const lum = new Float32Array(N); let m = 0;
  for (let i = 0; i < N; i++) {
    const expo = 1 + 0.22 * clamp(patch[i], -2, 2);
    let v = 40 + 6.0 * fine[i] + 2.6 * grit[i] + 4.0 * mid[i] + 2.6 * blot[i];
    v += sd[i] * expo * (1 + 0.12 * grit[i]);
    lum[i] = v; m += v;
  }
  m /= N;
  const color = new Uint8Array(N * 3), wet = new Uint8Array(N * 3);
  const target = [52, 54, 58], tl = (52 + 54 + 58) / 3;
  for (let i = 0; i < N; i++) {
    const v0 = Math.max(14, lum[i] - m + tl), v = v0 > 140 ? 140 + (v0 - 140) * 0.35 : v0, t = tw[i] * cov[i] * 4.5; // soft cap on the brightest chips
    const r = u8(v + (target[0] - tl) + t), g = u8(v + (target[1] - tl) + 0.2 * t), b = u8(v + (target[2] - tl) - t);
    color[i * 3] = r; color[i * 3 + 1] = g; color[i * 3 + 2] = b;
    wet[i * 3] = Math.round(r * 0.65); wet[i * 3 + 1] = Math.round(g * 0.65); wet[i * 3 + 2] = Math.round(b * 0.65);
  }

  // height: stones stand proud of the binder, plus micro texture
  const micro = L.normalize(L.blurWrap(L.whiteNoise(W, H, rng), W, H, 0.9));
  const height = new Float32Array(N);
  for (let i = 0; i < N; i++) height[i] = hg[i] + 0.10 * micro[i] + 0.05 * mid[i];
  const hs = L.blurWrap(height, W, H, 0.55); // soften single-pixel stair steps
  const rms = L.slopeRms(hs, W, H);
  const normal = L.normalFromHeight(hs, W, H, 0.42 / rms);

  // roughness (dry): 0.85..0.95 mostly, polished stone tops slightly smoother
  const rn = L.normalize(L.blurWrap(L.whiteNoise(W, H, rng), W, H, 1.2));
  const rough = new Float32Array(N), wrough = new Float32Array(N), flat = new Float32Array(N);
  const pn = L.fbm(W, H, 5, 3, rng, 0.55), rip = L.fbm(W, H, 48, 2, rng);
  let hmax = 0; for (let i = 0; i < N; i++) if (hg[i] > hmax) hmax = hg[i];
  let puddle = 0;
  for (let i = 0; i < N; i++) {
    rough[i] = clamp(0.905 - 0.05 * cov[i] * (hg[i] / hmax) + 0.016 * rn[i] + 0.008 * blot[i], 0.80, 0.97);
    const P = smoothstep(0.35, 0.95, pn[i]); puddle += P;
    const film = clamp(0.225 + 0.19 * cov[i] * (hg[i] / hmax) + 0.018 * rn[i] + 0.012 * mid[i], 0.18, 0.40);
    wrough[i] = clamp(mix(film, 0.152 + 0.004 * rip[i], P), 0.15, 0.40);
    flat[i] = 0.5 * (1 - 0.92 * P); // wet normal: half strength, flat water in puddles
  }
  const wnormal = L.normalFromHeight(hs, W, H, 0.42 / rms, flat);
  const d = path.join(OUT, 'road');
  const sizes = {};
  sizes.asphalt_color = L.writePNG(path.join(d, 'asphalt_color.png'), W, H, 3, color);
  sizes.asphalt_normal = L.writePNG(path.join(d, 'asphalt_normal.png'), W, H, 3, normal);
  sizes.asphalt_rough = L.writePNG(path.join(d, 'asphalt_rough.png'), W, H, 3, greyRGB(rough, W, H));
  sizes.asphalt_wet_color = L.writePNG(path.join(d, 'asphalt_wet_color.png'), W, H, 3, wet);
  sizes.asphalt_wet_normal = L.writePNG(path.join(d, 'asphalt_wet_normal.png'), W, H, 3, wnormal);
  sizes.asphalt_wet_rough = L.writePNG(path.join(d, 'asphalt_wet_rough.png'), W, H, 3, greyRGB(wrough, W, H));
  console.log('asphalt', JSON.stringify(sizes), 'puddle area', (puddle / N).toFixed(3));
}

function concrete() {
  const W = 512, H = 512, N = W * H, rng = L.mulberry32(0x0C0C4E7E), P = 128;
  const fine = L.normalize(L.blurWrap(L.whiteNoise(W, H, rng), W, H, 0.6));
  const sand = L.normalize(L.whiteNoise(W, H, rng));
  const mott = L.fbm(W, H, 10, 4, rng, 0.55);
  const stainN = L.fbm(W, H, 3, 4, rng, 0.5);
  const effl = L.fbm(W, H, 4, 3, rng, 0.5);
  const streak = L.normalize(L.blurWrap(L.valueNoise(W, H, 128, 2, rng), W, H, 0.8)); // vertical drip streaks
  const streak2 = L.normalize(L.valueNoise(W, H, 40, 3, rng));
  const panelTone = []; for (let i = 0; i < 16; i++) panelTone.push((rng() * 2 - 1) * 3.2);
  const lum = new Float32Array(N), warm = new Float32Array(N), hgt = new Float32Array(N), rgh = new Float32Array(N);
  // pores / bug holes
  const pore = new Float32Array(N);
  for (let s = 0; s < 1500; s++) {
    const cx = rng() * W, cy = rng() * H, r = 0.6 + 2.0 * Math.pow(rng(), 2.2), dep = 0.5 + 0.5 * rng();
    const R = Math.ceil(r + 1), ix = Math.floor(cx), iy = Math.floor(cy);
    for (let dy = -R; dy <= R; dy++) for (let dx = -R; dx <= R; dx++) {
      const px = ix + dx + 0.5 - cx, py = iy + dy + 0.5 - cy, dd = Math.sqrt(px * px + py * py) / r;
      if (dd >= 1) continue;
      const i = (((iy + dy) % H + H) % H) * W + (((ix + dx) % W + W) % W), v = dep * (1 - dd * dd);
      if (v > pore[i]) pore[i] = v;
    }
  }
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const i = y * W + x, lx = x % P, ly = y % P;
    // formwork seams every 128 px (centred on the panel boundary, so they wrap)
    const dxs = Math.min(lx, P - 1 - lx) + (lx < P / 2 ? 0 : 1), dys = Math.min(ly, P - 1 - ly) + (ly < P / 2 ? 0 : 1);
    const gv = 1 - smoothstep(0.6, 2.2, dxs), gh = 1 - smoothstep(0.6, 2.2, dys);   // groove masks
    const groove = Math.max(gv, gh * 0.85);
    const ridge = Math.max(lx >= 2 && lx <= 4 ? 1 - Math.abs(lx - 3) * 0.5 : 0, ly >= 2 && ly <= 4 ? (1 - Math.abs(ly - 3) * 0.5) * 0.8 : 0) * (1 - groove);
    // tie holes: two per panel at mid height
    let tie = 0, ring = 0;
    for (const tx of [32, 96]) { const dd = Math.hypot(lx + 0.5 - tx, ly + 0.5 - 64); tie = Math.max(tie, 1 - smoothstep(2.2, 3.8, dd)); ring = Math.max(ring, smoothstep(3.4, 4.4, dd) * (1 - smoothstep(5.0, 6.5, dd))); }
    const below = Math.exp(-ly / 46); // grime runs down from each horizontal seam
    const st = smoothstep(0.35, 1.5, stainN[i]);
    const dr = clamp(streak[i] * 0.7 + streak2[i] * 0.5, 0, 2.2) * (0.25 + 0.75 * below);
    const ef = smoothstep(0.9, 2.0, effl[i]);
    const pt = panelTone[Math.floor(y / P) * 4 + Math.floor(x / P)];
    let v = 166 + 3.2 * fine[i] + 2.2 * sand[i] + 5.5 * mott[i] + pt;
    v -= 13 * st + 7.5 * dr; v += 7 * ef;
    v -= 26 * pore[i] + 30 * groove + 34 * tie; v += 7 * ridge + 6 * ring;
    lum[i] = v; warm[i] = st * 1.0 + dr * 0.8 - ef * 0.5;
    hgt[i] = 0.12 * fine[i] + 0.10 * mott[i] - 1.6 * pore[i] - 2.4 * groove - 3.0 * tie + 0.5 * ridge + 0.3 * ring;
    rgh[i] = clamp(0.80 + 0.018 * fine[i] + 0.022 * mott[i] + 0.05 * st + 0.03 * dr - 0.04 * ef + 0.09 * Math.max(groove, tie, pore[i]), 0.66, 0.95);
  }
  let m = 0; for (let i = 0; i < N; i++) m += lum[i]; m /= N;
  const target = [168, 166, 160], tl = (168 + 166 + 160) / 3;
  const color = new Uint8Array(N * 3);
  for (let i = 0; i < N; i++) {
    const v = lum[i] - m + tl, wv = warm[i];
    color[i * 3] = u8(v + (target[0] - tl) + 1.6 * wv); color[i * 3 + 1] = u8(v + (target[1] - tl) + 0.3 * wv); color[i * 3 + 2] = u8(v + (target[2] - tl) - 2.6 * wv);
  }
  const hs = L.blurWrap(hgt, W, H, 0.6);
  const normal = L.normalFromHeight(hs, W, H, 0.24 / L.slopeRms(hs, W, H));
  const d = path.join(OUT, 'road'), sizes = {};
  sizes.concrete_color = L.writePNG(path.join(d, 'concrete_color.png'), W, H, 3, color);
  sizes.concrete_normal = L.writePNG(path.join(d, 'concrete_normal.png'), W, H, 3, normal);
  sizes.concrete_rough = L.writePNG(path.join(d, 'concrete_rough.png'), W, H, 3, greyRGB(rgh, W, H));
  console.log('concrete', JSON.stringify(sizes));
}
asphalt();
concrete();
