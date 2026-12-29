import * as THREE from 'three';
import { createDetailNormalMap, createGlowTexture, createRunwayPBR } from './textures';
import { HOME_BASE, type MapId, type MissionDef } from './missions';

export const TERRAIN_SIZE = 14000;
export const TERRAIN_RES = 225;

export interface FootprintRect {
  x: number;
  z: number;
  w: number;
  d: number;
  h: number;
  color: string;
}

export interface TerrainData {
  group: THREE.Group;
  heightMap: Float32Array;
  heightTexture: THREE.DataTexture;
  footprints: FootprintRect[]; // city buildings or carrier/island silhouettes for tactical map
  radarDish: THREE.Object3D | null;
  towerBeaconGlow: THREE.Sprite | null;
  sampleHeight: (x: number, z: number) => number;
  update: (time: number, sunDir: THREE.Vector3, fogColor: THREE.Color) => void;
  dispose: () => void;
}

function mulberry32(seed: number): () => number {
  let a = seed >>> 0;
  return () => {
    a |= 0;
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function hash2(x: number, y: number): number {
  const n = Math.sin(x * 127.1 + y * 311.7) * 43758.5453123;
  return n - Math.floor(n);
}

function vnoise(x: number, y: number): number {
  const xi = Math.floor(x);
  const yi = Math.floor(y);
  const xf = x - xi;
  const yf = y - yi;
  const u = xf * xf * (3 - 2 * xf);
  const v = yf * yf * (3 - 2 * yf);
  const a = hash2(xi, yi);
  const b = hash2(xi + 1, yi);
  const c = hash2(xi, yi + 1);
  const d = hash2(xi + 1, yi + 1);
  return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v;
}

function ridgedFbm(x: number, y: number, octaves: number): number {
  let sum = 0;
  let amp = 0.5;
  let freq = 1;
  let weight = 1;
  for (let i = 0; i < octaves; i++) {
    let n = vnoise(x * freq, y * freq);
    n = 1.0 - Math.abs(n * 2.0 - 1.0);
    n = n * n * weight;
    weight = Math.min(1, Math.max(0.2, n * 1.8));
    sum += n * amp;
    freq *= 2.06;
    amp *= 0.48;
  }
  return sum;
}

function fbm(x: number, y: number, octaves: number): number {
  let s = 0;
  let a = 0.5;
  let f = 1;
  for (let i = 0; i < octaves; i++) {
    s += vnoise(x * f, y * f) * a;
    f *= 2.04;
    a *= 0.5;
  }
  return s;
}

function smoothstep(edge0: number, edge1: number, x: number): number {
  const t = Math.min(1, Math.max(0, (x - edge0) / (edge1 - edge0)));
  return t * t * (3 - 2 * t);
}

// Fast particle hydraulic erosion for authentic gullies & alluvial fans
function applyHydraulicErosion(h: Float32Array, flow: Float32Array, n: number, droplets: number, seed: number): void {
  const rng = mulberry32(seed);
  for (let d = 0; d < droplets; d++) {
    let px = 1 + rng() * (n - 3);
    let py = 1 + rng() * (n - 3);
    let dx = 0;
    let dy = 0;
    let speed = 1;
    let water = 1;
    let sed = 0;

    for (let step = 0; step < 34; step++) {
      const ix = Math.floor(px);
      const iy = Math.floor(py);
      const fx = px - ix;
      const fy = py - iy;
      const idx = iy * n + ix;
      const h00 = h[idx];
      const h10 = h[idx + 1];
      const h01 = h[idx + n];
      const h11 = h[idx + n + 1];

      const gx = (h10 - h00) * (1 - fy) + (h11 - h01) * fy;
      const gy = (h01 - h00) * (1 - fx) + (h11 - h10) * fx;
      const hOld = h00 * (1 - fx) * (1 - fy) + h10 * fx * (1 - fy) + h01 * (1 - fx) * fy + h11 * fx * fy;

      dx = dx * 0.08 - gx * 0.92;
      dy = dy * 0.08 - gy * 0.92;
      const len = Math.hypot(dx, dy);
      if (len < 1e-5) break;
      dx /= len;
      dy /= len;
      px += dx;
      py += dy;
      if (px < 1 || px >= n - 2 || py < 1 || py >= n - 2) break;

      const nix = Math.floor(px);
      const niy = Math.floor(py);
      const nfx = px - nix;
      const nfy = py - niy;
      const ni = niy * n + nix;
      const hNew =
        h[ni] * (1 - nfx) * (1 - nfy) +
        h[ni + 1] * nfx * (1 - nfy) +
        h[ni + n] * (1 - nfx) * nfy +
        h[ni + n + 1] * nfx * nfy;
      const dh = hNew - hOld;
      const cap = Math.max(-dh * speed * water * 4.0, 0.01);
      flow[idx] += water * 0.07;

      if (sed > cap || dh > 0) {
        const dep = dh > 0 ? Math.min(dh, sed) : (sed - cap) * 0.28;
        sed -= dep;
        h[idx] += dep * (1 - fx) * (1 - fy);
        h[idx + 1] += dep * fx * (1 - fy);
        h[idx + n] += dep * (1 - fx) * fy;
        h[idx + n + 1] += dep * fx * fy;
      } else {
        const ero = Math.min((cap - sed) * 0.34, -dh);
        h[idx] -= ero * (1 - fx) * (1 - fy);
        h[idx + 1] -= ero * fx * (1 - fy);
        h[idx + n] -= ero * (1 - fx) * fy;
        h[idx + n + 1] -= ero * fx * fy;
        sed += ero;
      }
      speed = Math.sqrt(Math.max(0.01, speed * speed - dh * 4.0));
      water *= 0.985;
    }
  }
}

function applyThermalErosion(h: Float32Array, n: number, iterations: number, talus: number): void {
  for (let it = 0; it < iterations; it++) {
    for (let y = 1; y < n - 1; y++) {
      for (let x = 1; x < n - 1; x++) {
        const i = y * n + x;
        const curr = h[i];
        let maxD = 0;
        let mi = -1;
        for (const ni of [i - 1, i + 1, i - n, i + n]) {
          const d = curr - h[ni];
          if (d > maxD) {
            maxD = d;
            mi = ni;
          }
        }
        if (mi !== -1 && maxD > talus) {
          const delta = 0.32 * (maxD - talus);
          h[i] -= delta;
          h[mi] += delta;
        }
      }
    }
  }
}

// Centerline x-position of the winding Iron Ridge Canyon ravine
export function canyonCenterX(z: number): number {
  return Math.sin(z * 0.0011) * 420 + Math.cos(z * 0.00055) * 210;
}

function generateHeightmap(mapId: MapId): { height: Float32Array; flow: Float32Array } {
  const n = TERRAIN_RES;
  const height = new Float32Array(n * n);
  const flow = new Float32Array(n * n);

  for (let gz = 0; gz < n; gz++) {
    for (let gx = 0; gx < n; gx++) {
      const wx = (gx / (n - 1) - 0.5) * TERRAIN_SIZE;
      const wz = (gz / (n - 1) - 0.5) * TERRAIN_SIZE;
      let h = 0;

      if (mapId === 'canyon') {
        const cx = canyonCenterX(wz);
        const distFromCanyon = Math.abs(wx - cx);
        const wall = smoothstep(320, 850, distFromCanyon);
        const ridge = ridgedFbm(wx * 0.00048 + 3.2, wz * 0.00048 + 1.4, 5);
        const strata = ridgedFbm(wx * 0.0012 - 1.1, wz * 0.0012 + 4.8, 3);
        h = 35 + wall * (420 + ridge * 680 + strata * 160);
        // Keep the valley floor dry and cut a narrow channel below the river surface.
        const river = 1 - smoothstep(100, 300, distFromCanyon);
        h -= river * 130;
      } else if (mapId === 'azure') {
        // Fortified rocky islands matching Operation Azure tactical map
        const islands: Array<[number, number, number, number]> = [
          [-2450, 100, 920, 165], // HQ-9 West fortified island
          [-1150, -2150, 560, 110], // NW radar islet
          [2550, -2100, 1050, 190], // Fortified Island 02 (NE)
          [2450, 1750, 1020, 175], // South SAM/Runway Island
          [-3250, 1850, 520, 95], // Far SW rock islet
          [650, -3400, 500, 88], // North islet
        ];
        h = -46;
        const nval = fbm(wx * 0.0008 + 5.1, wz * 0.0008 + 2.3, 4);
        for (const [ix, iz, rad, peak] of islands) {
          const d = Math.hypot(wx - ix, wz - iz) / rad;
          if (d < 1.35) {
            const shape = Math.pow(Math.max(0, 1 - d / 1.18), 1.45);
            const islandH = -46 + shape * (peak + 65 + nval * 95);
            h = Math.max(h, islandH);
          }
        }
        // Flatten SAM pads gently near island centers
        if (h > 38) h = 38 + (h - 38) * 0.35;
      } else if (mapId === 'dune') {
        // Arid desert floor + pale salt flats + flat-topped sandstone mesas (western mesa shields player!)
        const base = fbm(wx * 0.00042 + 1.4, wz * 0.00042 + 8.3, 4) * 55;
        const ridge = ridgedFbm(wx * 0.00036 - 3.0, wz * 0.00036 + 2.2, 5);
        h = 6 + base * 0.5 + ridge * 42;

        // Steep flat-topped mesas (mesa mask + clamp plateau!)
        const mesas: Array<[number, number, number, number, number]> = [
          [-2150, 1150, 980, 620, 295], // Western Radar-Shield Mesa
          [-1650, 650, 480, 420, 145], // Radar-W ridge
          [-350, -1550, 540, 460, 185], // Radar-E mesa
          [1100, -2450, 1450, 720, 320], // Northern canyon ridge
          [2950, 1550, 950, 1100, 240], // East backdrop cliff
          [-3450, -850, 1100, 1200, 285], // Far west range
        ];
        for (const [mx, mz, rx, rz, mh] of mesas) {
          const d = Math.hypot((wx - mx) / rx, (wz - mz) / rz);
          const m = 1 - smoothstep(0.68, 1.15, d + (ridge - 0.45) * 0.28);
          h = Math.max(h, mh * m + 12);
        }

        // Flatten Airbase Kadish runway complex at (1450, 900)
        const adx = Math.abs(wx - 1450);
        const adz = Math.abs(wz - 900);
        const baseMask = Math.max(smoothstep(320, 680, adx), smoothstep(950, 1450, adz));
        h = h * baseMask + 18 * (1 - baseMask);
      } else {
        // Midnight Skyline: flat coastal peninsula west/central + open harbor bay on east/SE
        const coastLine = 1650 + Math.sin(wz * 0.0008) * 520 + (wz > 900 ? -(wz - 900) * 0.85 : 0);
        const land = 1 - smoothstep(coastLine - 160, coastLine + 160, wx);
        const hills = ridgedFbm(wx * 0.00038 + 2.2, wz * 0.00038 - 4.1, 4);
        const farWest = smoothstep(-2800, -5200, wx);
        h = -28 + land * (33 + farWest * hills * 260);
      }

      height[gz * n + gx] = h;
    }
  }

  if (mapId === 'canyon') {
    applyHydraulicErosion(height, flow, n, 26000, 7711);
    applyThermalErosion(height, n, 4, 14);
  } else if (mapId === 'dune') {
    applyHydraulicErosion(height, flow, n, 18000, 9913);
    applyThermalErosion(height, n, 5, 11);
  } else if (mapId === 'azure') {
    applyHydraulicErosion(height, flow, n, 9000, 3317);
  }

  return { height, flow };
}

function flattenHomeBase(height: Float32Array): void {
  const n = TERRAIN_RES;
  for (let gz = 0; gz < n; gz++) {
    const wz = (gz / (n - 1) - 0.5) * TERRAIN_SIZE;
    for (let gx = 0; gx < n; gx++) {
      const wx = (gx / (n - 1) - 0.5) * TERRAIN_SIZE;
      const edge = Math.max(
        Math.abs(wx - HOME_BASE.x) / (HOME_BASE.runwayWidth * 4),
        Math.abs(wz - HOME_BASE.z) / (HOME_BASE.runwayLength * 0.9),
      );
      const blend = 1 - smoothstep(0.72, 1.3, edge);
      if (blend > 0) {
        const i = gz * n + gx;
        height[i] = THREE.MathUtils.lerp(height[i], HOME_BASE.elevation, blend);
      }
    }
  }
}

function buildHomeBase(group: THREE.Group, footprints: FootprintRect[]): void {
  const runwayPBR = createRunwayPBR();
  const runwayMat = new THREE.MeshStandardMaterial({
    map: runwayPBR.map,
    normalMap: runwayPBR.normalMap,
    roughnessMap: runwayPBR.roughnessMap,
    roughness: 0.92,
    metalness: 0.04,
  });
  const base = new THREE.Group();
  base.position.set(HOME_BASE.x, HOME_BASE.elevation + 0.3, HOME_BASE.z);
  base.rotation.y = HOME_BASE.headingDeg * Math.PI / 180;

  const shoulder = new THREE.Mesh(
    new THREE.BoxGeometry(HOME_BASE.runwayWidth + 26, 0.5, HOME_BASE.runwayLength + 36),
    new THREE.MeshStandardMaterial({ color: 0x30363c, roughness: 0.95 }),
  );
  shoulder.position.y = -0.3;
  const runway = new THREE.Mesh(
    new THREE.PlaneGeometry(HOME_BASE.runwayWidth, HOME_BASE.runwayLength),
    runwayMat,
  );
  runway.rotation.x = -Math.PI / 2;
  base.add(shoulder, runway);

  const hangarMat = new THREE.MeshStandardMaterial({ color: 0x68737c, roughness: 0.82, metalness: 0.18 });
  const roofMat = new THREE.MeshStandardMaterial({ color: 0x3e4c59, roughness: 0.75 });
  for (const side of [-1, 1]) {
    const hangar = new THREE.Mesh(new THREE.BoxGeometry(72, 24, 84), hangarMat);
    hangar.position.set(side * 115, 12, -180);
    const roof = new THREE.Mesh(new THREE.BoxGeometry(78, 4, 90), roofMat);
    roof.position.set(side * 115, 26, -180);
    base.add(hangar, roof);
  }

  const tower = new THREE.Mesh(new THREE.BoxGeometry(16, 38, 16), hangarMat);
  tower.position.set(-112, 19, 110);
  const towerCab = new THREE.Mesh(
    new THREE.BoxGeometry(22, 10, 22),
    new THREE.MeshStandardMaterial({ color: 0x1e3547, emissive: 0x145276, emissiveIntensity: 0.8 }),
  );
  towerCab.position.set(-112, 43, 110);
  base.add(tower, towerCab);

  const lightMat = new THREE.MeshBasicMaterial({ color: 0x76dfff, toneMapped: false });
  for (const side of [-1, 1]) {
    for (let z = -600; z <= 600; z += 120) {
      const light = new THREE.Mesh(new THREE.SphereGeometry(2.2, 8, 6), lightMat);
      light.position.set(side * (HOME_BASE.runwayWidth * 0.58), 1.6, z);
      base.add(light);
    }
  }

  group.add(base);
  footprints.push({
    x: HOME_BASE.x,
    z: HOME_BASE.z,
    w: 230,
    d: HOME_BASE.runwayLength,
    h: 48,
    color: '#58cfff',
  });
}

function buildEnemyBase(
  group: THREE.Group,
  mission: MissionDef,
  sampleHeight: (x: number, z: number) => number,
  footprints: FootprintRect[],
): void {
  const { x, z } = mission.enemyBase;
  const y = Math.max(mission.seaLevel + 2, sampleHeight(x, z));
  const base = new THREE.Group();
  base.position.set(x, y, z);
  const concrete = new THREE.MeshStandardMaterial({ color: 0x504d49, roughness: 0.94 });
  const hangarMat = new THREE.MeshStandardMaterial({ color: 0x77716b, roughness: 0.82 });
  const roofMat = new THREE.MeshStandardMaterial({ color: 0x352f2d, roughness: 0.72 });
  const runway = new THREE.Mesh(new THREE.BoxGeometry(60, 1, 680), concrete);
  runway.position.y = 0.5;
  base.add(runway);

  for (const side of [-1, 1]) {
    const hangar = new THREE.Mesh(new THREE.BoxGeometry(58, 18, 54), hangarMat);
    hangar.position.set(side * 68, 9, -80);
    const roof = new THREE.Mesh(new THREE.BoxGeometry(64, 4, 60), roofMat);
    roof.position.set(side * 68, 20, -80);
    base.add(hangar, roof);
  }
  const tower = new THREE.Mesh(new THREE.BoxGeometry(14, 28, 14), hangarMat);
  tower.position.set(105, 14, 190);
  const beacon = new THREE.Mesh(
    new THREE.SphereGeometry(5, 10, 8),
    new THREE.MeshBasicMaterial({ color: 0xff4433, toneMapped: false }),
  );
  beacon.position.set(105, 31, 190);
  base.add(tower, beacon);
  group.add(base);
  footprints.push({ x, z, w: 220, d: 720, h: 32, color: '#ff594a' });
}

// Build detailed Aircraft Carrier Strike Group (CSG-7) for Operation Azure
function buildCarrierGroup(group: THREE.Group, footprints: FootprintRect[]): void {
  const hullMat = new THREE.MeshStandardMaterial({ color: 0x454e59, roughness: 0.65, metalness: 0.45 });
  const deckMat = new THREE.MeshStandardMaterial({ color: 0x2b3038, roughness: 0.8, metalness: 0.2 });
  const lineMat = new THREE.MeshBasicMaterial({ color: 0xeee8d5 });
  const wakeMat = new THREE.MeshBasicMaterial({ color: 0xb8e6ff, transparent: true, opacity: 0.32, depthWrite: false });
  const glowTex = createGlowTexture(64);

  const cx = -1650;
  const cz = 3250;
  const carrier = new THREE.Group();
  carrier.position.set(cx, 0, cz);
  carrier.rotation.y = 0.38; // angled heading northeast toward archipelago

  const hull = new THREE.Mesh(new THREE.BoxGeometry(44, 18, 290), hullMat);
  hull.position.y = 8;
  carrier.add(hull);

  const deck = new THREE.Mesh(new THREE.BoxGeometry(68, 2.5, 310), deckMat);
  deck.position.set(-4, 18.2, 0);
  carrier.add(deck);

  const stripe = new THREE.Mesh(new THREE.PlaneGeometry(2.4, 240), lineMat);
  stripe.rotation.x = -Math.PI / 2;
  stripe.position.set(-4, 19.6, 0);
  carrier.add(stripe);

  // Island superstructure
  const island = new THREE.Mesh(new THREE.BoxGeometry(11, 24, 34), hullMat);
  island.position.set(22, 30, 38);
  carrier.add(island);

  // Carrier deck edge emissive lights
  for (let z = -140; z <= 140; z += 40) {
    const sp = new THREE.Sprite(
      new THREE.SpriteMaterial({ map: glowTex, color: 0xffd27a, blending: THREE.AdditiveBlending, transparent: true, depthWrite: false }),
    );
    sp.position.set(-34, 20.5, z);
    sp.scale.set(9, 9, 1);
    carrier.add(sp);
  }

  // Wake ribbon behind carrier
  const wake = new THREE.Mesh(new THREE.PlaneGeometry(38, 320), wakeMat);
  wake.rotation.x = -Math.PI / 2;
  wake.position.set(0, 0.7, 300);
  carrier.add(wake);

  group.add(carrier);
  footprints.push({ x: cx, z: cz, w: 72, d: 310, h: 42, color: '#3ef5ff' });

  // 3 escort destroyers flanking CSG-7
  for (const [ox, oz] of [[-240, -140], [260, -110], [180, 220]]) {
    const esc = new THREE.Group();
    esc.position.set(cx + ox, 0, cz + oz);
    esc.rotation.y = 0.38;
    const eh = new THREE.Mesh(new THREE.BoxGeometry(15, 9, 118), hullMat);
    eh.position.y = 4;
    const eb = new THREE.Mesh(new THREE.BoxGeometry(10, 12, 22), hullMat);
    eb.position.set(0, 12, -8);
    const ew = new THREE.Mesh(new THREE.PlaneGeometry(14, 150), wakeMat);
    ew.rotation.x = -Math.PI / 2;
    ew.position.set(0, 0.6, 125);
    esc.add(eh, eb, ew);
    group.add(esc);
  }
}

// Build fortified desert airbase runway & hangars for Crimson Dune
function buildDesertAirbase(group: THREE.Group): { radarDish: THREE.Object3D; towerBeaconGlow: THREE.Sprite } {
  const runwayPBR = createRunwayPBR();
  const rMat = new THREE.MeshStandardMaterial({
    map: runwayPBR.map,
    normalMap: runwayPBR.normalMap,
    roughnessMap: runwayPBR.roughnessMap,
    roughness: 1.0,
    metalness: 0.08,
  });
  const base = new THREE.Group();
  base.position.set(1450, 18.25, 900);

  const rw = new THREE.Mesh(new THREE.PlaneGeometry(54, 1900), rMat);
  rw.rotation.x = -Math.PI / 2;
  base.add(rw);

  const bMat = new THREE.MeshStandardMaterial({ color: 0x7a6552, roughness: 0.9 });
  const roofMat = new THREE.MeshStandardMaterial({ color: 0x4f443b, roughness: 0.7 });
  for (const hz of [-420, -140, 180, 460]) {
    const hangar = new THREE.Mesh(new THREE.BoxGeometry(42, 13, 56), bMat);
    hangar.position.set(108, 6.5, hz);
    const arch = new THREE.Mesh(new THREE.CylinderGeometry(21, 21, 56.5, 14, 1, false, 0, Math.PI), roofMat);
    arch.rotation.set(0, Math.PI / 2, Math.PI / 2);
    arch.scale.set(1, 0.35, 1);
    arch.position.set(108, 13, hz);
    base.add(hangar, arch);
  }

  const tower = new THREE.Mesh(new THREE.BoxGeometry(10, 34, 10), bMat);
  tower.position.set(-88, 17, -60);
  const cab = new THREE.Mesh(
    new THREE.CylinderGeometry(9, 7, 7, 8),
    new THREE.MeshStandardMaterial({ color: 0x333a42, emissive: 0xff9f45, emissiveIntensity: 0.9 }),
  );
  cab.position.set(-88, 37, -60);
  const radarDish = new THREE.Mesh(new THREE.BoxGeometry(14, 3.8, 1.0), roofMat);
  radarDish.position.set(-88, 43.5, -60);
  const glow = new THREE.Sprite(
    new THREE.SpriteMaterial({ map: createGlowTexture(64), color: 0xff3322, blending: THREE.AdditiveBlending, transparent: true, depthWrite: false }),
  );
  glow.position.set(-88, 47, -60);
  glow.scale.set(24, 24, 1);
  base.add(tower, cab, radarDish, glow);

  group.add(base);
  return { radarDish, towerBeaconGlow: glow };
}

// Build glowing neon coastal skyscraper metropolis for Midnight Skyline
function buildNeonCity(group: THREE.Group, footprints: FootprintRect[], sampleH: (x: number, z: number) => number): void {
  const rng = mulberry32(207709);
  const bodyGeo = new THREE.BoxGeometry(1, 1, 1);
  const bodyMat = new THREE.MeshStandardMaterial({
    color: 0x10141f,
    roughness: 0.38,
    metalness: 0.72,
  });

  // Collect skyscraper placement (keep winding corridor clear for Stealth jet chase!)
  const placed: Array<{ x: number; z: number; w: number; d: number; h: number; neonCol: number }> = [];
  const palette = [0x00f0ff, 0xa84dff, 0xff38a8, 0x38ffaa, 0x4b92ff];

  for (let gx = -2450; gx <= 1550; gx += 185) {
    for (let gz = -2850; gz <= 2150; gz += 185) {
      const groundY = sampleH(gx, gz);
      if (groundY < 2) continue;

      // Keep main diagonal downtown pursuit avenue open so player can weave through!
      const corridorX = -750 + ((1500 - gz) / 4200) * 1950 + Math.sin(gz * 0.0014) * 260;
      if (Math.abs(gx - corridorX) < 155) continue;

      // Center downtown peaks taller near (0, -600)
      const distCore = Math.hypot(gx + 150, gz + 600);
      const tallBias = Math.max(0.25, 1.0 - distCore / 2800);
      const w = 68 + rng() * 58;
      const d = 68 + rng() * 58;
      const h = (55 + rng() * 195) * (0.55 + tallBias * 0.95);
      const neonCol = palette[Math.floor(rng() * palette.length)];
      placed.push({ x: gx + (rng() - 0.5) * 32, z: gz + (rng() - 0.5) * 32, w, d, h, neonCol });
      footprints.push({
        x: gx,
        z: gz,
        w,
        d,
        h,
        color: neonCol === 0xa84dff || neonCol === 0xff38a8 ? 'rgba(180,95,255,0.65)' : 'rgba(40,235,255,0.55)',
      });
    }
  }

  // Instanced dark reflective skyscraper cores
  const inst = new THREE.InstancedMesh(bodyGeo, bodyMat, placed.length);
  const dummy = new THREE.Object3D();
  placed.forEach((b, i) => {
    dummy.position.set(b.x, b.h * 0.5, b.z);
    dummy.scale.set(b.w, b.h, b.d);
    dummy.updateMatrix();
    inst.setMatrixAt(i, dummy.matrix);
  });
  group.add(inst);

  // Glowing neon window strips / rooftop crown outlines (instanced additive bars for crisp night bloom!)
  const stripGeo = new THREE.BoxGeometry(1, 1, 1);
  const stripMat = new THREE.MeshBasicMaterial({ color: 0xffffff, toneMapped: false });
  const stripCount = placed.length * 2;
  const strips = new THREE.InstancedMesh(stripGeo, stripMat, stripCount);
  const col = new THREE.Color();
  placed.forEach((b, i) => {
    // Rooftop neon crown frame
    dummy.position.set(b.x, b.h + 1.2, b.z);
    dummy.scale.set(b.w * 1.02, 2.4, b.d * 1.02);
    dummy.updateMatrix();
    strips.setMatrixAt(i * 2, dummy.matrix);
    col.setHex(b.neonCol).multiplyScalar(1.35);
    strips.setColorAt(i * 2, col);

    // Mid-height glowing neon signage band
    dummy.position.set(b.x, b.h * (0.45 + (i % 3) * 0.14), b.z);
    dummy.scale.set(b.w * 1.025, 4.5, b.d * 1.025);
    dummy.updateMatrix();
    strips.setMatrixAt(i * 2 + 1, dummy.matrix);
    col.setHex(b.neonCol).multiplyScalar(0.65);
    strips.setColorAt(i * 2 + 1, col);
  });
  if (strips.instanceColor) strips.instanceColor.needsUpdate = true;
  group.add(strips);

  // Illuminated harbor avenue street grid along waterfront
  const roadMat = new THREE.MeshBasicMaterial({ color: 0x1ae6ff, transparent: true, opacity: 0.24, depthWrite: false });
  for (let z = -2700; z <= 2100; z += 370) {
    const line = new THREE.Mesh(new THREE.PlaneGeometry(4100, 6), roadMat);
    line.rotation.x = -Math.PI / 2;
    line.position.set(-450, 6.2, z);
    group.add(line);
  }
  const roadMat2 = new THREE.MeshBasicMaterial({ color: 0xb055ff, transparent: true, opacity: 0.22, depthWrite: false });
  for (let x = -2300; x <= 1400; x += 370) {
    const line = new THREE.Mesh(new THREE.PlaneGeometry(6, 4800), roadMat2);
    line.rotation.x = -Math.PI / 2;
    line.position.set(x, 6.4, -300);
    group.add(line);
  }
}

export function createTerrain(mission: MissionDef): TerrainData {
  const group = new THREE.Group();
  const { height, flow } = generateHeightmap(mission.id);
  if (mission.id !== 'canyon') flattenHomeBase(height);
  const n = TERRAIN_RES;
  const footprints: FootprintRect[] = [];

  const geo = new THREE.PlaneGeometry(TERRAIN_SIZE, TERRAIN_SIZE, n - 1, n - 1);
  geo.rotateX(-Math.PI / 2);
  const pos = geo.attributes.position as THREE.BufferAttribute;
  const flowAttr = new Float32Array(n * n);
  for (let i = 0; i < n * n; i++) {
    pos.setY(i, height[i]);
    flowAttr[i] = Math.min(1, flow[i] * 0.45);
  }
  geo.setAttribute('aFlow', new THREE.BufferAttribute(flowAttr, 1));
  geo.computeVertexNormals();

  // Float heightmap DataTexture for water shoreline absorption & foam
  const texData = new Float32Array(n * n * 4);
  for (let i = 0; i < n * n; i++) {
    texData[i * 4] = height[i];
    texData[i * 4 + 1] = flowAttr[i];
    texData[i * 4 + 2] = 0;
    texData[i * 4 + 3] = 1;
  }
  const heightTexture = new THREE.DataTexture(texData, n, n, THREE.RGBAFormat, THREE.FloatType);
  heightTexture.minFilter = THREE.LinearFilter;
  heightTexture.magFilter = THREE.LinearFilter;
  heightTexture.needsUpdate = true;

  const detailNormal = createDetailNormalMap(256);
  const biomeCode =
    mission.id === 'canyon' ? 0 : mission.id === 'azure' ? 1 : mission.id === 'dune' ? 2 : 3;

  const terrainMat = new THREE.ShaderMaterial({
    lights: true,
    uniforms: THREE.UniformsUtils.merge([
      THREE.UniformsLib.lights,
      {
        uBiome: { value: biomeCode },
        uSunDir: { value: mission.theme.sunDir.clone() },
        uSunColor: { value: new THREE.Color(mission.theme.sunColor) },
        uSkyColor: { value: new THREE.Color(mission.theme.skyColor) },
        uFogColor: { value: new THREE.Color(mission.theme.fogColor) },
        uFogDensity: { value: mission.theme.fogDensity },
        uSeaLevel: { value: mission.seaLevel },
        uDetailNormal: { value: detailNormal },
      },
    ]),
    vertexShader: /* glsl */ `
      #define HAS_NORMAL
      #include <common>
      #include <shadowmap_pars_vertex>
      attribute float aFlow;
      varying vec3 vWorldPos;
      varying vec3 vNormal;
      varying float vFlow;
      void main() {
        vec4 wp = modelMatrix * vec4(position, 1.0);
        vec4 worldPosition = wp;
        vec4 mvPosition = viewMatrix * wp;
        vec3 transformedNormal = normalize(mat3(modelMatrix) * normal);
        vWorldPos = wp.xyz;
        vNormal = transformedNormal;
        vFlow = aFlow;
        gl_Position = projectionMatrix * mvPosition;
        #include <shadowmap_vertex>
      }
    `,
    fragmentShader: /* glsl */ `
      #include <common>
      #include <lights_pars_begin>
      #include <shadowmap_pars_fragment>
      #include <shadowmask_pars_fragment>
      uniform float uBiome;
      uniform vec3 uSunDir;
      uniform vec3 uSunColor;
      uniform vec3 uSkyColor;
      uniform vec3 uFogColor;
      uniform float uFogDensity;
      uniform float uSeaLevel;
      uniform sampler2D uDetailNormal;
      varying vec3 vWorldPos;
      varying vec3 vNormal;
      varying float vFlow;

      float hash21(vec2 p) {
        p = fract(p * vec2(123.34, 456.21));
        p += dot(p, p + 45.32);
        return fract(p.x * p.y);
      }

      float noise2(vec2 p) {
        vec2 i = floor(p);
        vec2 f = fract(p);
        f = f * f * (3.0 - 2.0 * f);
        float a = hash21(i);
        float b = hash21(i + vec2(1.0, 0.0));
        float c = hash21(i + vec2(0.0, 1.0));
        float d = hash21(i + vec2(1.0, 1.0));
        return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
      }

      void main() {
        vec3 N = normalize(vNormal);
        vec3 V = normalize(cameraPosition - vWorldPos);
        float dist = length(cameraPosition - vWorldPos);
        float h = vWorldPos.y;
        float slope = 1.0 - clamp(N.y, 0.0, 1.0);

        vec3 dn1 = texture2D(uDetailNormal, vWorldPos.xz * 0.011).rgb * 2.0 - 1.0;
        vec3 dn2 = texture2D(uDetailNormal, vWorldPos.xz * 0.044).rgb * 2.0 - 1.0;
        float fade = 1.0 - smoothstep(1000.0, 8500.0, dist);
        vec3 detailBump = vec3(dn1.x * 0.2 + dn2.x * 0.08, 0.0, dn1.y * 0.2 + dn2.y * 0.08);
        N = normalize(N + detailBump * (0.22 + slope * 0.3) * fade);

        float strata = sin(h * 0.16 + dn1.x * 3.0) * 0.5 + 0.5;
        vec3 albedo = vec3(0.3);
        float terrainRoughness = 0.84;

        if (uBiome < 0.5) {
          // Iron Ridge Canyon: weathered, layered sandstone with triplanar mineral grain.
          vec3 floorCol = vec3(0.40, 0.27, 0.19);
          vec3 rockDark = vec3(0.25, 0.12, 0.09);
          vec3 rockWarm = vec3(0.55, 0.22, 0.13);
          vec3 ridgeCap = vec3(0.62, 0.40, 0.27);
          albedo = mix(floorCol, mix(rockDark, rockWarm, strata), smoothstep(-35.0, 260.0, h));
          albedo = mix(albedo, rockWarm * 1.15, smoothstep(0.12, 0.55, vFlow) * 0.55);
          albedo = mix(albedo, ridgeCap, smoothstep(680.0, 960.0, h) * (1.0 - slope * 0.5));
          vec3 tri = pow(abs(N), vec3(4.0));
          tri /= max(tri.x + tri.y + tri.z, 0.001);
          float grainX = noise2(vWorldPos.zy * 0.025) * 0.72 + noise2(vWorldPos.zy * 0.16) * 0.28;
          float grainY = noise2(vWorldPos.xz * 0.025) * 0.72 + noise2(vWorldPos.xz * 0.16) * 0.28;
          float grainZ = noise2(vWorldPos.xy * 0.025) * 0.72 + noise2(vWorldPos.xy * 0.16) * 0.28;
          float mineralGrain = dot(vec3(grainX, grainY, grainZ), tri);
          float layerWarp = noise2(vWorldPos.xz * 0.0025 + dn1.xy * 1.4);
          float layerSignal = sin(h * 0.095 + (layerWarp - 0.5) * 5.0) * 0.5 + 0.5;
          float layerBand = smoothstep(0.57, 0.88, layerSignal) * smoothstep(70.0, 270.0, h);
          vec3 layerColor = mix(rockDark * 1.25, ridgeCap, smoothstep(0.28, 0.72, mineralGrain));
          albedo *= 0.68 + mineralGrain * 0.62 + (grainY - 0.5) * 0.12;
          albedo = mix(albedo, layerColor, layerBand * 0.25);
          terrainRoughness = 0.72 + mineralGrain * 0.22;
        } else if (uBiome < 1.5) {
          // Operation Azure: wet sand, tropical volcanic moss & slate cliffs
          vec3 sand = vec3(0.56, 0.50, 0.36);
          vec3 moss = mix(vec3(0.18, 0.29, 0.14), vec3(0.27, 0.35, 0.17), dn1.y * 0.5 + 0.5);
          vec3 cliff = vec3(0.28, 0.27, 0.26);
          albedo = mix(sand, moss, smoothstep(uSeaLevel + 2.0, uSeaLevel + 22.0, h));
          albedo = mix(albedo, cliff, smoothstep(0.22, 0.48, slope));
        } else if (uBiome < 2.5) {
          // Crimson Dune: pale salt flats, warm burnt sienna dunes, red sandstone mesas
          vec3 salt = vec3(0.68, 0.57, 0.44);
          vec3 dune = mix(vec3(0.56, 0.33, 0.20), vec3(0.66, 0.42, 0.25), dn1.x * 0.5 + 0.5);
          vec3 mesaRock = mix(vec3(0.42, 0.20, 0.13), vec3(0.60, 0.31, 0.19), strata);
          albedo = mix(salt, dune, smoothstep(16.0, 42.0, h));
          albedo = mix(albedo, mesaRock, smoothstep(0.16, 0.42, slope) + smoothstep(120.0, 220.0, h) * 0.5);
          albedo = mix(albedo, vec3(0.70, 0.48, 0.32), smoothstep(0.12, 0.55, vFlow) * 0.42);
        } else {
          // Midnight Skyline: dark charcoal urban asphalt + distant slate hills
          albedo = mix(vec3(0.06, 0.075, 0.11), vec3(0.11, 0.125, 0.16), dn1.x * 0.5 + 0.5);
          albedo = mix(albedo, vec3(0.14, 0.16, 0.22), smoothstep(40.0, 180.0, h));
        }

        float NdotL = max(dot(N, uSunDir), 0.0);
        float shadowMask = getShadowMask();
        float ao = 1.0 - clamp(vFlow * 0.24 + slope * 0.2, 0.0, 0.42);
        vec3 ambientColor = uBiome < 0.5 ? mix(uSkyColor, uSunColor, 0.4) : uSkyColor;
        float ambientStrength = uBiome < 0.5 ? 0.68 : uBiome > 2.5 ? 0.55 : 0.42;
        vec3 ambient = ambientColor * ao * ambientStrength;
        vec3 color = albedo * (ambient + uSunColor * NdotL * shadowMask * 1.35);
        vec3 H = normalize(uSunDir + V);
        float specular = pow(max(dot(N, H), 0.0), mix(10.0, 52.0, 1.0 - terrainRoughness));
        color += uSunColor * specular * mix(0.012, 0.055, 1.0 - terrainRoughness) * NdotL * shadowMask;

        float fogAmt = 1.0 - exp(-pow(dist * uFogDensity, 1.5));
        float sunGlow = pow(max(dot(-V, uSunDir), 0.0), 6.0);
        vec3 fogCol = mix(uFogColor, uSunColor, sunGlow * (uBiome > 2.5 ? 0.12 : 0.38));
        color = mix(color, fogCol, clamp(fogAmt, 0.0, 1.0));
        gl_FragColor = vec4(color, 1.0);
      }
    `,
  });

  const mesh = new THREE.Mesh(geo, terrainMat);
  mesh.receiveShadow = true;
  group.add(mesh);

  const sampleHeight = (wx: number, wz: number): number => {
    const u = (wx / TERRAIN_SIZE + 0.5) * (n - 1);
    const v = (wz / TERRAIN_SIZE + 0.5) * (n - 1);
    if (u < 0 || u >= n - 1 || v < 0 || v >= n - 1) return mission.seaLevel - 20;
    const x0 = Math.floor(u);
    const z0 = Math.floor(v);
    const fx = u - x0;
    const fz = v - z0;
    const i = z0 * n + x0;
    return (
      height[i] * (1 - fx) * (1 - fz) +
      height[i + 1] * fx * (1 - fz) +
      height[i + n] * (1 - fx) * fz +
      height[i + n + 1] * fx * fz
    );
  };

  if (mission.id === 'canyon') {
    const rng = mulberry32(3817);
    const transform = new THREE.Object3D();
    const tint = new THREE.Color();
    const rockCount = 360;
    const rocks = new THREE.InstancedMesh(
      new THREE.DodecahedronGeometry(1, 0),
      new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: 0.96 }),
      rockCount,
    );
    rocks.castShadow = false;
    rocks.receiveShadow = false;

    for (let i = 0; i < rockCount; i++) {
      const z = (rng() - 0.5) * TERRAIN_SIZE * 0.94;
      const side = rng() < 0.5 ? -1 : 1;
      const x = canyonCenterX(z) + side * (215 + rng() * 430);
      const h = sampleHeight(x, z);
      const size = 5 + rng() * 12;

      transform.position.set(x, h + size * 0.28, z);
      transform.rotation.set(rng() * 0.4, rng() * Math.PI, rng() * 0.3);
      transform.scale.set(size * (0.65 + rng() * 0.65), size * (0.25 + rng() * 0.32), size * (0.55 + rng() * 0.75));
      if (h <= mission.seaLevel + 2) transform.scale.setScalar(0);
      transform.updateMatrix();
      rocks.setMatrixAt(i, transform.matrix);

      const shade = 0.72 + rng() * 0.52;
      tint.setRGB(0.62 * shade, 0.34 * shade, 0.24 * shade);
      rocks.setColorAt(i, tint);
    }
    rocks.instanceMatrix.needsUpdate = true;
    if (rocks.instanceColor) rocks.instanceColor.needsUpdate = true;
    rocks.computeBoundingSphere();
    group.add(rocks);

    const shrubCount = 120;
    const shrubs = new THREE.InstancedMesh(
      new THREE.IcosahedronGeometry(1, 0),
      new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: 1 }),
      shrubCount,
    );
    shrubs.castShadow = false;
    shrubs.receiveShadow = false;
    for (let i = 0; i < shrubCount; i++) {
      const z = (rng() - 0.5) * TERRAIN_SIZE * 0.92;
      const side = rng() < 0.5 ? -1 : 1;
      const x = canyonCenterX(z) + side * (225 + rng() * 100);
      const h = sampleHeight(x, z);
      const size = 2.5 + rng() * 3.5;

      transform.position.set(x, h + size * 0.42, z);
      transform.rotation.set(rng() * 0.35, rng() * Math.PI, rng() * 0.35);
      transform.scale.set(size * (0.8 + rng() * 0.6), size * (0.5 + rng() * 0.35), size * (0.8 + rng() * 0.6));
      if (h <= mission.seaLevel + 2) transform.scale.setScalar(0);
      transform.updateMatrix();
      shrubs.setMatrixAt(i, transform.matrix);

      const shade = 0.75 + rng() * 0.45;
      tint.setRGB(0.38 * shade, 0.36 * shade, 0.2 * shade);
      shrubs.setColorAt(i, tint);
    }
    shrubs.instanceMatrix.needsUpdate = true;
    if (shrubs.instanceColor) shrubs.instanceColor.needsUpdate = true;
    shrubs.computeBoundingSphere();
    group.add(shrubs);
  }

  if (mission.id !== 'canyon') buildHomeBase(group, footprints);
  if (mission.id === 'dune') {
    footprints.push({ x: mission.enemyBase.x, z: mission.enemyBase.z, w: 100, d: 1900, h: 35, color: '#ff594a' });
  } else if (mission.id !== 'canyon') {
    buildEnemyBase(group, mission, sampleHeight, footprints);
  }

  let radarDish: THREE.Object3D | null = null;
  let towerBeaconGlow: THREE.Sprite | null = null;

  if (mission.id === 'azure') {
    buildCarrierGroup(group, footprints);
  } else if (mission.id === 'dune') {
    const ab = buildDesertAirbase(group);
    radarDish = ab.radarDish;
    towerBeaconGlow = ab.towerBeaconGlow;
  } else if (mission.id === 'skyline') {
    buildNeonCity(group, footprints, sampleHeight);
  }

  const update = (time: number, sunDir: THREE.Vector3, fogColor: THREE.Color) => {
    terrainMat.uniforms.uSunDir.value.copy(sunDir);
    terrainMat.uniforms.uFogColor.value.copy(fogColor);
    if (radarDish) radarDish.rotation.y = time * 1.2;
    if (towerBeaconGlow) {
      const p = Math.pow(Math.max(0, Math.sin(time * 3.5)), 6);
      towerBeaconGlow.material.opacity = 0.25 + p * 0.85;
      towerBeaconGlow.scale.set(16 + p * 22, 16 + p * 22, 1);
    }
  };

  const dispose = () => {
    geo.dispose();
    terrainMat.dispose();
    heightTexture.dispose();
    detailNormal.dispose();
  };

  return { group, heightMap: height, heightTexture, footprints, radarDish, towerBeaconGlow, sampleHeight, update, dispose };
}
