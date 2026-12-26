import * as THREE from 'three';

export interface PBRSet {
  map: THREE.CanvasTexture;
  normalMap: THREE.CanvasTexture;
  roughnessMap: THREE.CanvasTexture;
  metalnessMap?: THREE.CanvasTexture;
}

// Fast deterministic hash for procedural canvas synthesis
function hash2(x: number, y: number, seed: number): number {
  const n = Math.sin(x * 127.1 + y * 311.7 + seed * 74.7) * 43758.5453123;
  return n - Math.floor(n);
}

function valueNoise(x: number, y: number, seed: number): number {
  const xi = Math.floor(x);
  const yi = Math.floor(y);
  const xf = x - xi;
  const yf = y - yi;
  const u = xf * xf * (3 - 2 * xf);
  const v = yf * yf * (3 - 2 * yf);
  const a = hash2(xi, yi, seed);
  const b = hash2(xi + 1, yi, seed);
  const c = hash2(xi, yi + 1, seed);
  const d = hash2(xi + 1, yi + 1, seed);
  return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v;
}

function fbm(x: number, y: number, octaves: number, seed: number): number {
  let sum = 0;
  let amp = 0.5;
  let freq = 1;
  for (let i = 0; i < octaves; i++) {
    sum += valueNoise(x * freq, y * freq, seed + i * 17) * amp;
    freq *= 2.02;
    amp *= 0.5;
  }
  return sum;
}

function heightToNormal(
  height: Float32Array,
  size: number,
  strength: number,
  wrap = true,
): THREE.CanvasTexture {
  const canvas = document.createElement('canvas');
  canvas.width = size;
  canvas.height = size;
  const ctx = canvas.getContext('2d')!;
  const img = ctx.createImageData(size, size);
  const data = img.data;
  const at = (x: number, y: number) => {
    const xi = wrap ? ((x % size) + size) % size : Math.max(0, Math.min(size - 1, x));
    const yi = wrap ? ((y % size) + size) % size : Math.max(0, Math.min(size - 1, y));
    return height[yi * size + xi];
  };
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const dx = (at(x + 1, y) - at(x - 1, y)) * strength;
      const dy = (at(x, y + 1) - at(x, y - 1)) * strength;
      const len = Math.sqrt(dx * dx + dy * dy + 1);
      const i = (y * size + x) * 4;
      data[i] = Math.round(((-dx / len) * 0.5 + 0.5) * 255);
      data[i + 1] = Math.round(((-dy / len) * 0.5 + 0.5) * 255);
      data[i + 2] = Math.round(((1 / len) * 0.5 + 0.5) * 255);
      data[i + 3] = 255;
    }
  }
  ctx.putImageData(img, 0, 0);
  const tex = new THREE.CanvasTexture(canvas);
  tex.wrapS = tex.wrapT = wrap ? THREE.RepeatWrapping : THREE.ClampToEdgeWrapping;
  return tex;
}

function makeTex(canvas: HTMLCanvasElement, srgb: boolean, repeatX = 1, repeatY = 1): THREE.CanvasTexture {
  const tex = new THREE.CanvasTexture(canvas);
  tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
  tex.repeat.set(repeatX, repeatY);
  tex.anisotropy = 8;
  if (srgb) tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

// NATO Air Superiority Grey Typhoon airframe panels + rivets + weathering
export function createAircraftPBR(): PBRSet {
  const size = 512;
  const colC = document.createElement('canvas');
  const rghC = document.createElement('canvas');
  const metC = document.createElement('canvas');
  colC.width = rghC.width = metC.width = size;
  colC.height = rghC.height = metC.height = size;
  const col = colC.getContext('2d')!;
  const rgh = rghC.getContext('2d')!;
  const met = metC.getContext('2d')!;

  col.fillStyle = '#9aa3ac';
  col.fillRect(0, 0, size, size);
  rgh.fillStyle = '#757575';
  rgh.fillRect(0, 0, size, size);
  met.fillStyle = '#5c5c5c';
  met.fillRect(0, 0, size, size);

  const height = new Float32Array(size * size);
  height.fill(0.5);

  // Subtle panel grid with tone, roughness, and metalness variation
  const cols = 8;
  const rows = 8;
  const pw = size / cols;
  const ph = size / rows;
  for (let r = 0; r < rows; r++) {
    for (let c = 0; c < cols; c++) {
      const h = hash2(c, r, 11);
      const tone = Math.round(145 + (h - 0.5) * 18);
      const blue = Math.round(tone + 11);
      const green = Math.round(tone + 4);
      col.fillStyle = `rgb(${tone},${green},${blue})`;
      col.fillRect(c * pw + 1, r * ph + 1, pw - 2, ph - 2);

      const rg = Math.round(105 + hash2(c, r, 29) * 55);
      rgh.fillStyle = `rgb(${rg},${rg},${rg})`;
      rgh.fillRect(c * pw + 1, r * ph + 1, pw - 2, ph - 2);

      const mt = Math.round(75 + hash2(c, r, 47) * 50);
      met.fillStyle = `rgb(${mt},${mt},${mt})`;
      met.fillRect(c * pw + 1, r * ph + 1, pw - 2, ph - 2);
    }
  }

  // Airflow grime streaks & subtle oil wear
  for (let i = 0; i < 650; i++) {
    const x = hash2(i, 1, 71) * size;
    const y = hash2(i, 2, 71) * size;
    const len = 12 + hash2(i, 3, 71) * 70;
    const a = 0.02 + hash2(i, 4, 71) * 0.06;
    const dark = hash2(i, 5, 71) > 0.35;
    col.strokeStyle = dark ? `rgba(52,58,66,${a})` : `rgba(195,205,214,${a * 0.7})`;
    col.lineWidth = 1 + hash2(i, 6, 71) * 2.5;
    col.beginPath();
    col.moveTo(x, y);
    col.lineTo(x + len, y + (hash2(i, 7, 71) - 0.5) * 3);
    col.stroke();

    rgh.strokeStyle = dark ? `rgba(180,180,180,${a * 2})` : `rgba(80,80,80,${a * 1.5})`;
    rgh.beginPath();
    rgh.moveTo(x, y);
    rgh.lineTo(x + len, y);
    rgh.stroke();
  }

  // Recessed panel seams & rivet rows
  col.strokeStyle = 'rgba(38,44,50,0.48)';
  col.lineWidth = 1.2;
  rgh.strokeStyle = 'rgba(220,220,220,0.65)';
  rgh.lineWidth = 1.5;

  for (let r = 0; r <= rows; r++) {
    const y = Math.round(r * ph);
    col.beginPath();
    col.moveTo(0, y);
    col.lineTo(size, y);
    col.stroke();
    rgh.beginPath();
    rgh.moveTo(0, y);
    rgh.lineTo(size, y);
    rgh.stroke();
    if (y >= 0 && y < size) {
      for (let x = 0; x < size; x++) {
        height[y * size + x] = 0.2;
        if (y + 1 < size) height[(y + 1) * size + x] = 0.32;
      }
    }
    // Rivets along seam
    for (let x = 6; x < size; x += 12) {
      const ry = (y + 4) % size;
      height[ry * size + x] = 0.25;
      col.fillStyle = 'rgba(42,48,54,0.35)';
      col.fillRect(x, ry, 1.5, 1.5);
    }
  }
  for (let c = 0; c <= cols; c++) {
    const x = Math.round(c * pw);
    col.beginPath();
    col.moveTo(x, 0);
    col.lineTo(x, size);
    col.stroke();
    rgh.beginPath();
    rgh.moveTo(x, 0);
    rgh.lineTo(x, size);
    rgh.stroke();
    if (x >= 0 && x < size) {
      for (let y = 0; y < size; y++) {
        height[y * size + x] = 0.2;
        if (x + 1 < size) height[y * size + (x + 1)] = 0.32;
      }
    }
    for (let y = 6; y < size; y += 12) {
      const rx = (x + 4) % size;
      height[y * size + rx] = 0.25;
      col.fillStyle = 'rgba(42,48,54,0.35)';
      col.fillRect(rx, y, 1.5, 1.5);
    }
  }

  // Subtle surface micro-grain for tactile PBR response
  const colImg = col.getImageData(0, 0, size, size);
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const n = (fbm(x * 0.08, y * 0.08, 3, 5) - 0.5) * 14;
      const i = (y * size + x) * 4;
      colImg.data[i] = Math.min(255, Math.max(0, colImg.data[i] + n));
      colImg.data[i + 1] = Math.min(255, Math.max(0, colImg.data[i + 1] + n));
      colImg.data[i + 2] = Math.min(255, Math.max(0, colImg.data[i + 2] + n));
      height[y * size + x] += n * 0.004;
    }
  }
  col.putImageData(colImg, 0, 0);

  return {
    map: makeTex(colC, true, 2, 2),
    normalMap: heightToNormal(height, size, 2.2),
    roughnessMap: makeTex(rghC, false, 2, 2),
    metalnessMap: makeTex(metC, false, 2, 2),
  };
}

// Heat-stained brushed titanium for EJ200 exhaust nozzles & spine shields
export function createTitaniumPBR(): PBRSet {
  const size = 256;
  const colC = document.createElement('canvas');
  const rghC = document.createElement('canvas');
  colC.width = rghC.width = size;
  colC.height = rghC.height = size;
  const col = colC.getContext('2d')!;
  const rgh = rghC.getContext('2d')!;
  const height = new Float32Array(size * size);

  const grad = col.createLinearGradient(0, 0, 0, size);
  grad.addColorStop(0.0, '#4d535c');
  grad.addColorStop(0.35, '#665b55');
  grad.addColorStop(0.65, '#464a5b');
  grad.addColorStop(1.0, '#2a2b32');
  col.fillStyle = grad;
  col.fillRect(0, 0, size, size);

  rgh.fillStyle = '#555555';
  rgh.fillRect(0, 0, size, size);

  for (let x = 0; x < size; x += 16) {
    col.fillStyle = 'rgba(18,18,22,0.45)';
    col.fillRect(x, 0, 2, size);
    for (let y = 0; y < size; y++) {
      height[y * size + x] = 0.1;
      height[y * size + ((x + 1) % size)] = 0.25;
      height[y * size + ((x + 8) % size)] = 0.72;
    }
  }
  for (let i = 0; i < 400; i++) {
    const x = hash2(i, 1, 91) * size;
    const w = 1 + hash2(i, 2, 91) * 2;
    col.fillStyle = `rgba(210,195,220,${0.03 + hash2(i, 3, 91) * 0.05})`;
    col.fillRect(x, 0, w, size);
    rgh.fillStyle = `rgba(${60 + hash2(i, 4, 91) * 110},${60 + hash2(i, 4, 91) * 110},${60 + hash2(i, 4, 91) * 110},0.4)`;
    rgh.fillRect(x, 0, w, size);
  }

  return {
    map: makeTex(colC, true, 1, 1),
    normalMap: heightToNormal(height, size, 3.0),
    roughnessMap: makeTex(rghC, false, 1, 1),
  };
}

// Weathered coastal asphalt runway with markings, skid marks & damp patches
export function createRunwayPBR(): PBRSet {
  const size = 512;
  const colC = document.createElement('canvas');
  const rghC = document.createElement('canvas');
  colC.width = rghC.width = size;
  colC.height = rghC.height = size;
  const col = colC.getContext('2d')!;
  const rgh = rghC.getContext('2d')!;
  const height = new Float32Array(size * size);

  const img = col.createImageData(size, size);
  const rImg = rgh.createImageData(size, size);

  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const i = (y * size + x) * 4;
      const coarse = fbm(x * 0.025, y * 0.015, 4, 3);
      const fine = hash2(x, y, 17);
      const patch = fbm(x * 0.012, y * 0.012, 3, 88);
      const base = 40 + coarse * 20 + fine * 16;
      img.data[i] = base;
      img.data[i + 1] = base + 1;
      img.data[i + 2] = base + 4;
      img.data[i + 3] = 255;

      // Damp puddles have lower roughness so the sunset reflects realistically
      const damp = patch > 0.62 ? (patch - 0.62) * 2.2 : 0;
      const rv = Math.max(45, Math.min(240, Math.round((205 - damp * 145) + (fine - 0.5) * 30)));
      rImg.data[i] = rImg.data[i + 1] = rImg.data[i + 2] = rv;
      rImg.data[i + 3] = 255;
      height[y * size + x] = 0.5 + (fine - 0.5) * 0.35 + (coarse - 0.5) * 0.2;
    }
  }
  col.putImageData(img, 0, 0);
  rgh.putImageData(rImg, 0, 0);

  // Heavy rubber tire skid marks along runway centerline zone
  for (let s = 0; s < 55; s++) {
    const x = size * (0.28 + hash2(s, 1, 202) * 0.44);
    col.fillStyle = `rgba(12,12,14,${0.05 + hash2(s, 2, 202) * 0.16})`;
    col.fillRect(x, 0, 2 + hash2(s, 3, 202) * 5, size);
  }

  // Painted edge lines
  col.fillStyle = 'rgba(225,222,210,0.82)';
  col.fillRect(22, 0, 9, size);
  col.fillRect(size - 31, 0, 9, size);

  // Centerline dashed stripe
  col.fillStyle = 'rgba(232,228,216,0.86)';
  for (let y = 30; y < size; y += 128) {
    col.fillRect(size / 2 - 5, y, 10, 68);
  }

  return {
    map: makeTex(colC, true, 1, 26),
    normalMap: heightToNormal(height, size, 2.5),
    roughnessMap: makeTex(rghC, false, 1, 26),
  };
}

// Micro-detail normal map shared by rock/terrain shader
export function createDetailNormalMap(size = 256): THREE.CanvasTexture {
  const height = new Float32Array(size * size);
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const a = fbm(x * 0.06, y * 0.06, 4, 31);
      const b = fbm(x * 0.18 + 11.3, y * 0.18 + 4.7, 3, 67);
      height[y * size + x] = a * 0.65 + b * 0.35;
    }
  }
  const tex = heightToNormal(height, size, 3.8, true);
  tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
  return tex;
}

// Soft layered volumetric smoke/cloud puff sprite texture
export function createSmokeTexture(size = 128): THREE.CanvasTexture {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = size;
  const ctx = canvas.getContext('2d')!;
  const img = ctx.createImageData(size, size);
  const half = size * 0.5;
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const dx = (x - half) / half;
      const dy = (y - half) / half;
      const r = Math.sqrt(dx * dx + dy * dy);
      const n = fbm(x * 0.055 + 3.1, y * 0.055 + 7.2, 4, 19);
      const falloff = Math.max(0, 1 - r * (0.95 + (0.5 - n) * 0.55));
      const alpha = Math.pow(falloff, 1.7);
      const shade = Math.round(205 + n * 50);
      const i = (y * size + x) * 4;
      img.data[i] = shade;
      img.data[i + 1] = shade;
      img.data[i + 2] = Math.min(255, shade + 6);
      img.data[i + 3] = Math.round(alpha * 255);
    }
  }
  ctx.putImageData(img, 0, 0);
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

// Soft radial glow sprite texture for beacons, nav lights, sparks, shock core
export function createGlowTexture(size = 128): THREE.CanvasTexture {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = size;
  const ctx = canvas.getContext('2d')!;
  const g = ctx.createRadialGradient(size / 2, size / 2, 0, size / 2, size / 2, size / 2);
  g.addColorStop(0.0, 'rgba(255,255,255,1.0)');
  g.addColorStop(0.18, 'rgba(255,255,255,0.75)');
  g.addColorStop(0.45, 'rgba(255,255,255,0.22)');
  g.addColorStop(1.0, 'rgba(255,255,255,0.0)');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, size, size);
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}
