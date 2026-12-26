import * as THREE from 'three';
import { createDetailNormalMap, createGlowTexture, createRunwayPBR } from './textures';

export const SEA_LEVEL = -12;
export const TERRAIN_SIZE = 24000;
export const TERRAIN_RES = 257; // 257x257 grid -> crisp ridges & fast erosion

export interface TerrainData {
  group: THREE.Group;
  heightMap: Float32Array;
  heightTexture: THREE.DataTexture;
  runwayLights: THREE.Mesh[];
  rabbitLights: THREE.Mesh[];
  radarDish: THREE.Group;
  towerBeacon: THREE.Mesh;
  towerBeaconGlow: THREE.Sprite;
  sampleHeight: (x: number, z: number) => number;
  update: (time: number, sunDir: THREE.Vector3, fogColor: THREE.Color) => void;
}

// Seeded PRNG (mulberry32) so terrain & erosion are reproducible and crisp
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
    freq *= 2.07;
    amp *= 0.48;
  }
  return sum;
}

function smoothstep(edge0: number, edge1: number, x: number): number {
  const t = Math.min(1, Math.max(0, (x - edge0) / (edge1 - edge0)));
  return t * t * (3 - 2 * t);
}

// Runway lies centered at x=0, z in [-2800, 200] at y=0
function airfieldBlend(wx: number, wz: number): number {
  const dx = Math.abs(wx);
  const dz = wz < -2800 ? -2800 - wz : wz > 200 ? wz - 200 : 0;
  const distX = smoothstep(95, 420, dx);
  const distZ = smoothstep(160, 620, dz);
  return Math.max(distX, distZ);
}

// Particle-based hydraulic erosion (Beyer-style droplet erosion)
function applyHydraulicErosion(h: Float32Array, flow: Float32Array, n: number, droplets: number): void {
  const rng = mulberry32(421337);
  const inertia = 0.08;
  const sedimentCapacityFactor = 4.2;
  const minSedimentCapacity = 0.01;
  const erodeSpeed = 0.34;
  const depositSpeed = 0.28;
  const evaporateSpeed = 0.015;
  const gravity = 4.0;
  const maxLifetime = 42;

  for (let d = 0; d < droplets; d++) {
    let posX = 1 + rng() * (n - 3);
    let posY = 1 + rng() * (n - 3);
    let dirX = 0;
    let dirY = 0;
    let speed = 1;
    let water = 1;
    let sediment = 0;

    for (let step = 0; step < maxLifetime; step++) {
      const nodeX = Math.floor(posX);
      const nodeY = Math.floor(posY);
      const cellOffsetX = posX - nodeX;
      const cellOffsetY = posY - nodeY;
      const idx = nodeY * n + nodeX;

      const hNW = h[idx];
      const hNE = h[idx + 1];
      const hSW = h[idx + n];
      const hSE = h[idx + n + 1];

      const gradX = (hNE - hNW) * (1 - cellOffsetY) + (hSE - hSW) * cellOffsetY;
      const gradY = (hSW - hNW) * (1 - cellOffsetX) + (hSE - hNE) * cellOffsetX;
      const heightOld =
        hNW * (1 - cellOffsetX) * (1 - cellOffsetY) +
        hNE * cellOffsetX * (1 - cellOffsetY) +
        hSW * (1 - cellOffsetX) * cellOffsetY +
        hSE * cellOffsetX * cellOffsetY;

      // Skip deep submerged areas and flat runway core
      if (heightOld < SEA_LEVEL - 40) break;

      dirX = dirX * inertia - gradX * (1 - inertia);
      dirY = dirY * inertia - gradY * (1 - inertia);
      const len = Math.sqrt(dirX * dirX + dirY * dirY);
      if (len < 1e-5) break;
      dirX /= len;
      dirY /= len;

      posX += dirX;
      posY += dirY;

      if (posX < 1 || posX >= n - 2 || posY < 1 || posY >= n - 2) break;

      const nx = Math.floor(posX);
      const ny = Math.floor(posY);
      const ox = posX - nx;
      const oy = posY - ny;
      const nidx = ny * n + nx;
      const heightNew =
        h[nidx] * (1 - ox) * (1 - oy) +
        h[nidx + 1] * ox * (1 - oy) +
        h[nidx + n] * (1 - ox) * oy +
        h[nidx + n + 1] * ox * oy;

      const deltaH = heightNew - heightOld;
      const capacity = Math.max(-deltaH * speed * water * sedimentCapacityFactor, minSedimentCapacity);

      flow[idx] += water * 0.08;

      if (sediment > capacity || deltaH > 0) {
        const amountToDeposit =
          deltaH > 0 ? Math.min(deltaH, sediment) : (sediment - capacity) * depositSpeed;
        sediment -= amountToDeposit;
        h[idx] += amountToDeposit * (1 - cellOffsetX) * (1 - cellOffsetY);
        h[idx + 1] += amountToDeposit * cellOffsetX * (1 - cellOffsetY);
        h[idx + n] += amountToDeposit * (1 - cellOffsetX) * cellOffsetY;
        h[idx + n + 1] += amountToDeposit * cellOffsetX * cellOffsetY;
      } else {
        const amountToErode = Math.min((capacity - sediment) * erodeSpeed, -deltaH);
        // 3x3 weighted brush prevents needle spikes
        const r = amountToErode * 0.55;
        h[idx] -= r * (1 - cellOffsetX) * (1 - cellOffsetY);
        h[idx + 1] -= r * cellOffsetX * (1 - cellOffsetY);
        h[idx + n] -= r * (1 - cellOffsetX) * cellOffsetY;
        h[idx + n + 1] -= r * cellOffsetX * cellOffsetY;
        if (nodeX > 1 && nodeY > 1 && nodeX < n - 2 && nodeY < n - 2) {
          const ring = (amountToErode - r) * 0.25;
          h[idx - 1] -= ring;
          h[idx + 2] -= ring;
          h[idx - n] -= ring;
          h[idx + 2 * n] -= ring;
        }
        sediment += amountToErode;
      }

      speed = Math.sqrt(Math.max(0.01, speed * speed - deltaH * gravity));
      water *= 1 - evaporateSpeed;
    }
  }
}

// Thermal erosion slumps steep slopes above talus threshold to form realistic scree aprons
function applyThermalErosion(h: Float32Array, n: number, iterations: number, talus: number): void {
  const c = 0.35;
  for (let it = 0; it < iterations; it++) {
    for (let y = 1; y < n - 1; y++) {
      for (let x = 1; x < n - 1; x++) {
        const idx = y * n + x;
        const curr = h[idx];
        let maxDiff = 0;
        let maxIdx = -1;
        const neighbors = [idx - 1, idx + 1, idx - n, idx + n];
        for (let k = 0; k < 4; k++) {
          const ni = neighbors[k];
          const diff = curr - h[ni];
          if (diff > maxDiff) {
            maxDiff = diff;
            maxIdx = ni;
          }
        }
        if (maxIdx !== -1 && maxDiff > talus) {
          const delta = c * (maxDiff - talus);
          h[idx] -= delta;
          h[maxIdx] += delta;
        }
      }
    }
  }
}

function buildTerrainHeightmap(): { height: Float32Array; erosionFlow: Float32Array } {
  const n = TERRAIN_RES;
  const height = new Float32Array(n * n);
  const flow = new Float32Array(n * n);
  const half = TERRAIN_SIZE * 0.5;

  // Base archipelago: dramatic coastal ridges flanking a scenic bay north of runway
  for (let gz = 0; gz < n; gz++) {
    for (let gx = 0; gx < n; gx++) {
      const wx = (gx / (n - 1) - 0.5) * TERRAIN_SIZE;
      const wz = (gz / (n - 1) - 0.5) * TERRAIN_SIZE;
      const dist = Math.sqrt(wx * wx + (wz + 1200) * (wz + 1200)) / half;

      // Primary ridged mountains + secondary foothills
      const ridge = ridgedFbm(wx * 0.00024 + 4.3, wz * 0.00024 + 1.9, 6);
      const detail = ridgedFbm(wx * 0.00075 - 2.1, wz * 0.00075 + 6.4, 4);
      const mask = Math.max(0, 1 - smoothstep(0.55, 1.02, dist));

      // Create dramatic twin coastal mountain chains & open sea bay ahead of runway (z < -3000)
      const bayChannel =
        smoothstep(900, 3400, Math.abs(wx - Math.sin(wz * 0.0003) * 1400)) * 0.72 +
        smoothstep(-1600, -4200, wz) * 0.25;
      const peakWeight = smoothstep(0.12, 0.55, Math.abs(wx) / 6500);
      const islands =
        Math.exp(-((wx + 3200) ** 2 + (wz + 6400) ** 2) / (2600 ** 2)) * 980 +
        Math.exp(-((wx - 4400) ** 2 + (wz + 7200) ** 2) / (2900 ** 2)) * 1240 +
        Math.exp(-((wx - 5200) ** 2 + (wz - 800) ** 2) / (3200 ** 2)) * 1120 +
        Math.exp(-((wx + 4800) ** 2 + (wz + 400) ** 2) / (3400 ** 2)) * 1380 +
        Math.exp(-((wx - 1200) ** 2 + (wz - 5200) ** 2) / (3600 ** 2)) * 1050;

      let h = -85 + (ridge * 1280 + detail * 190) * mask * (0.28 + peakWeight * 0.95 + (1 - bayChannel) * 0.22);
      h += islands * (0.45 + ridge * 0.95);

      // Open sea north-west toward the low sun so sunset reflects off vast ocean waves
      const sunBay = Math.exp(-((wx + 600) ** 2 + (wz + 5200) ** 2) / (3100 ** 2));
      h -= sunBay * 185;

      // Carve coastline down gently near airfield peninsula
      const af = airfieldBlend(wx, wz);
      h = h * af + 0.0 * (1 - af);

      // Slight sea dropoff around outer edge so horizon is ocean
      const edgeDrop = smoothstep(0.82, 1.0, Math.max(Math.abs(wx), Math.abs(wz)) / half);
      h = h * (1 - edgeDrop) + -90 * edgeDrop;

      height[gz * n + gx] = h;
    }
  }

  // Real hydraulic + thermal erosion passes!
  applyHydraulicErosion(height, flow, n, 48000);
  applyThermalErosion(height, n, 6, 16);

  // Re-stamp flat runway airfield plateau after erosion so landing physics stays 100% exact
  for (let gz = 0; gz < n; gz++) {
    for (let gx = 0; gx < n; gx++) {
      const wx = (gx / (n - 1) - 0.5) * TERRAIN_SIZE;
      const wz = (gz / (n - 1) - 0.5) * TERRAIN_SIZE;
      const af = airfieldBlend(wx, wz);
      if (af < 1) {
        height[gz * n + gx] = height[gz * n + gx] * af;
        flow[gz * n + gx] *= af;
      }
    }
  }

  return { height, erosionFlow: flow };
}

function buildAirfieldProps(group: THREE.Group): {
  runwayLights: THREE.Mesh[];
  rabbitLights: THREE.Mesh[];
  radarDish: THREE.Group;
  towerBeacon: THREE.Mesh;
  towerBeaconGlow: THREE.Sprite;
} {
  const glowTex = createGlowTexture(128);
  const runwayPBR = createRunwayPBR();
  const runwayMat = new THREE.MeshStandardMaterial({
    map: runwayPBR.map,
    normalMap: runwayPBR.normalMap,
    normalScale: new THREE.Vector2(0.7, 0.7),
    roughnessMap: runwayPBR.roughnessMap,
    roughness: 1.0,
    metalness: 0.08,
  });

  // Main asphalt runway strip (slightly above y=0 to avoid z-fighting)
  const runway = new THREE.Mesh(new THREE.PlaneGeometry(52, 3000), runwayMat);
  runway.rotation.x = -Math.PI / 2;
  runway.position.set(0, 0.14, -1300);
  runway.receiveShadow = true;
  group.add(runway);

  // Taxiway apron parallel to runway
  const apronMat = new THREE.MeshStandardMaterial({ color: 0x3a3d42, roughness: 0.85, metalness: 0.05 });
  const taxiway = new THREE.Mesh(new THREE.PlaneGeometry(24, 2400), apronMat);
  taxiway.rotation.x = -Math.PI / 2;
  taxiway.position.set(78, 0.11, -1300);
  group.add(taxiway);

  for (const zc of [-2200, -1300, -350]) {
    const conn = new THREE.Mesh(new THREE.PlaneGeometry(60, 22), apronMat);
    conn.rotation.x = -Math.PI / 2;
    conn.position.set(45, 0.12, zc);
    group.add(conn);
  }

  // Painted threshold piano keys at both ends
  const stripeMat = new THREE.MeshStandardMaterial({ color: 0xe6e4dc, roughness: 0.55 });
  for (const zEnd of [140, -2740]) {
    for (let i = -3; i <= 3; i++) {
      if (i === 0) continue;
      const bar = new THREE.Mesh(new THREE.PlaneGeometry(2.8, 36), stripeMat);
      bar.rotation.x = -Math.PI / 2;
      bar.position.set(i * 6.2, 0.18, zEnd);
      group.add(bar);
    }
  }

  // Emissive runway edge lights, threshold bars, PAPI glide-slope, and ALS rabbit strobes
  const runwayLights: THREE.Mesh[] = [];
  const rabbitLights: THREE.Mesh[] = [];
  const bulbGeo = new THREE.SphereGeometry(0.65, 8, 6);
  const edgeMat = new THREE.MeshStandardMaterial({
    color: 0xfff0cc,
    emissive: 0xffd27a,
    emissiveIntensity: 3.4,
    toneMapped: false,
  });
  const greenMat = new THREE.MeshStandardMaterial({
    color: 0x55ff88,
    emissive: 0x22ff66,
    emissiveIntensity: 3.8,
    toneMapped: false,
  });
  const redMat = new THREE.MeshStandardMaterial({
    color: 0xff4433,
    emissive: 0xff2211,
    emissiveIntensity: 3.8,
    toneMapped: false,
  });

  const makeGlow = (color: number, x: number, y: number, z: number, scale: number) => {
    const s = new THREE.Sprite(
      new THREE.SpriteMaterial({
        map: glowTex,
        color,
        blending: THREE.AdditiveBlending,
        transparent: true,
        depthWrite: false,
        opacity: 0.72,
      }),
    );
    s.position.set(x, y, z);
    s.scale.set(scale, scale, 1);
    group.add(s);
    return s;
  };

  for (let z = 190; z >= -2790; z -= 120) {
    for (const side of [-28.5, 28.5]) {
      const m = new THREE.Mesh(bulbGeo, edgeMat);
      m.position.set(side, 0.85, z);
      group.add(m);
      runwayLights.push(m);
      makeGlow(0xffd288, side, 0.9, z, 6.5);
    }
  }
  for (let x = -22; x <= 22; x += 7.3) {
    const gStart = new THREE.Mesh(bulbGeo, greenMat);
    gStart.position.set(x, 0.85, 198);
    group.add(gStart);
    makeGlow(0x33ff77, x, 0.9, 198, 6);

    const rEnd = new THREE.Mesh(bulbGeo, redMat);
    rEnd.position.set(x, 0.85, -2798);
    group.add(rEnd);
    makeGlow(0xff3322, x, 0.9, -2798, 6);
  }
  // PAPI 4-light glide slope indicator left of threshold
  for (let i = 0; i < 4; i++) {
    const isRed = i < 2;
    const papi = new THREE.Mesh(bulbGeo, isRed ? redMat : edgeMat);
    papi.position.set(-40 - i * 4.5, 1.0, -90);
    group.add(papi);
    makeGlow(isRed ? 0xff2211 : 0xfff5dd, -40 - i * 4.5, 1.0, -90, 8.5);
  }
  // Approach "rabbit" sequential strobe lights leading out from south end
  for (let i = 0; i < 10; i++) {
    const z = 280 + i * 75;
    const st = new THREE.Mesh(
      new THREE.SphereGeometry(0.95, 8, 6),
      new THREE.MeshBasicMaterial({ color: 0xeef8ff, toneMapped: false }),
    );
    st.position.set(0, 1.2 + i * 0.15, z);
    group.add(st);
    rabbitLights.push(st);
  }

  // Hangars & military base architecture along east apron
  const concreteMat = new THREE.MeshStandardMaterial({ color: 0x6f7378, roughness: 0.88, metalness: 0.08 });
  const roofMat = new THREE.MeshStandardMaterial({ color: 0x3f4752, roughness: 0.52, metalness: 0.45 });
  const winMat = new THREE.MeshStandardMaterial({
    color: 0x99ccff,
    emissive: 0xffc878,
    emissiveIntensity: 0.85,
    roughness: 0.12,
    metalness: 0.85,
  });

  for (const hz of [-650, -950, -1650]) {
    const hangar = new THREE.Mesh(new THREE.BoxGeometry(38, 12, 54), concreteMat);
    hangar.position.set(126, 6, hz);
    hangar.castShadow = true;
    hangar.receiveShadow = true;
    group.add(hangar);

    const arch = new THREE.Mesh(
      new THREE.CylinderGeometry(19.5, 19.5, 54.4, 16, 1, false, 0, Math.PI),
      roofMat,
    );
    arch.rotation.z = Math.PI / 2;
    arch.rotation.y = Math.PI / 2;
    arch.scale.set(1, 0.35, 1);
    arch.position.set(126, 12, hz);
    group.add(arch);
  }

  // Control Tower
  const towerShaft = new THREE.Mesh(new THREE.BoxGeometry(10, 38, 10), concreteMat);
  towerShaft.position.set(120, 19, -1250);
  group.add(towerShaft);
  const towerCab = new THREE.Mesh(new THREE.CylinderGeometry(10, 7.5, 7, 8), winMat);
  towerCab.position.set(120, 40.5, -1250);
  group.add(towerCab);
  const towerRoof = new THREE.Mesh(new THREE.CylinderGeometry(10.8, 10.8, 1.8, 8), roofMat);
  towerRoof.position.set(120, 44.5, -1250);
  group.add(towerRoof);
  const mast = new THREE.Mesh(new THREE.CylinderGeometry(0.35, 0.55, 12, 6), roofMat);
  mast.position.set(120, 50.5, -1250);
  group.add(mast);

  const towerBeacon = new THREE.Mesh(
    new THREE.SphereGeometry(1.1, 10, 8),
    new THREE.MeshBasicMaterial({ color: 0xff2818, toneMapped: false }),
  );
  towerBeacon.position.set(120, 57, -1250);
  group.add(towerBeacon);
  const towerBeaconGlow = makeGlow(0xff2818, 120, 57, -1250, 26);

  // Rotating coastal radar dish
  const radarBase = new THREE.Mesh(new THREE.CylinderGeometry(4, 5.5, 12, 8), concreteMat);
  radarBase.position.set(-105, 6, -1420);
  group.add(radarBase);
  const radarDish = new THREE.Group();
  radarDish.position.set(-105, 14, -1420);
  const reflector = new THREE.Mesh(
    new THREE.BoxGeometry(16, 4.2, 1.0),
    new THREE.MeshStandardMaterial({ color: 0xd8dce0, roughness: 0.4, metalness: 0.5 }),
  );
  reflector.rotation.x = -0.15;
  radarDish.add(reflector);
  group.add(radarDish);

  // Fuel storage tanks
  const tankMat = new THREE.MeshStandardMaterial({ color: 0xbec3c7, roughness: 0.42, metalness: 0.55 });
  for (let i = 0; i < 3; i++) {
    const tank = new THREE.Mesh(new THREE.CylinderGeometry(9, 9, 10, 16), tankMat);
    tank.position.set(140, 5, -2050 - i * 24);
    group.add(tank);
  }

  return { runwayLights, rabbitLights, radarDish, towerBeacon, towerBeaconGlow };
}

export function createTerrain(): TerrainData {
  const group = new THREE.Group();
  const { height, erosionFlow } = buildTerrainHeightmap();

  const n = TERRAIN_RES;
  const geo = new THREE.PlaneGeometry(TERRAIN_SIZE, TERRAIN_SIZE, n - 1, n - 1);
  geo.rotateX(-Math.PI / 2);

  const pos = geo.attributes.position as THREE.BufferAttribute;
  const flowAttr = new Float32Array(n * n);
  for (let i = 0; i < n * n; i++) {
    pos.setY(i, height[i]);
    flowAttr[i] = Math.min(1.0, erosionFlow[i] * 0.42);
  }
  geo.setAttribute('aFlow', new THREE.BufferAttribute(flowAttr, 1));
  geo.computeVertexNormals();

  // Pack heightmap into RGBA Float/UnsignedByte DataTexture for shoreline water depth shading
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
  heightTexture.wrapS = heightTexture.wrapT = THREE.ClampToEdgeWrapping;
  heightTexture.needsUpdate = true;

  const detailNormal = createDetailNormalMap(256);

  // Custom procedural PBR terrain shader: rock strata, eroded sediment gullies, alpine grass,
  // coastal wet sand, snow-capped peaks, micro-normal perturbation, and atmospheric fog!
  const terrainMat = new THREE.ShaderMaterial({
    uniforms: {
      uSunDir: { value: new THREE.Vector3(-0.9, 0.16, -0.4).normalize() },
      uSunColor: { value: new THREE.Color(0xffbf7a) },
      uSkyColor: { value: new THREE.Color(0x6d8fc2) },
      uGroundBounce: { value: new THREE.Color(0x3a3228) },
      uFogColor: { value: new THREE.Color(0xdca072) },
      uFogDensity: { value: 0.000095 },
      uSeaLevel: { value: SEA_LEVEL },
      uDetailNormal: { value: detailNormal },
    },
    vertexShader: /* glsl */ `
      attribute float aFlow;
      varying vec3 vWorldPos;
      varying vec3 vNormal;
      varying float vFlow;
      void main() {
        vec4 wp = modelMatrix * vec4(position, 1.0);
        vWorldPos = wp.xyz;
        vNormal = normalize(mat3(modelMatrix) * normal);
        vFlow = aFlow;
        gl_Position = projectionMatrix * viewMatrix * wp;
      }
    `,
    fragmentShader: /* glsl */ `
      uniform vec3 uSunDir;
      uniform vec3 uSunColor;
      uniform vec3 uSkyColor;
      uniform vec3 uGroundBounce;
      uniform vec3 uFogColor;
      uniform float uFogDensity;
      uniform float uSeaLevel;
      uniform sampler2D uDetailNormal;

      varying vec3 vWorldPos;
      varying vec3 vNormal;
      varying float vFlow;

      void main() {
        vec3 N = normalize(vNormal);
        vec3 V = normalize(cameraPosition - vWorldPos);
        float dist = length(cameraPosition - vWorldPos);
        float h = vWorldPos.y;
        float slope = 1.0 - clamp(N.y, 0.0, 1.0);

        // Multi-scale world-projected detail normal (triplanar-lite)
        vec2 uv1 = vWorldPos.xz * 0.011;
        vec2 uv2 = vWorldPos.xz * 0.048;
        vec3 dn1 = texture2D(uDetailNormal, uv1).rgb * 2.0 - 1.0;
        vec3 dn2 = texture2D(uDetailNormal, uv2).rgb * 2.0 - 1.0;
        float detailFade = 1.0 - smoothstep(1200.0, 9500.0, dist);
        vec3 perturb = normalize(vec3(dn1.x * 0.45 + dn2.x * 0.25, 0.0, dn1.y * 0.45 + dn2.y * 0.25));
        N = normalize(N + perturb * (0.28 + slope * 0.42) * detailFade);

        // Procedural biome albedo
        float strata = sin(h * 0.14 + dn1.x * 3.5) * 0.5 + 0.5;
        vec3 wetSand = vec3(0.32, 0.27, 0.21);
        vec3 drySand = vec3(0.49, 0.43, 0.33);
        vec3 grass = mix(vec3(0.21, 0.27, 0.14), vec3(0.31, 0.33, 0.18), dn1.y * 0.5 + 0.5);
        vec3 tundra = vec3(0.34, 0.31, 0.23);
        vec3 rock = mix(vec3(0.24, 0.23, 0.22), vec3(0.37, 0.33, 0.29), strata);
        vec3 scree = vec3(0.36, 0.31, 0.26);
        vec3 snow = vec3(0.84, 0.87, 0.92);

        // Blend shoreline -> grass -> rock -> alpine snow
        vec3 albedo = mix(wetSand, drySand, smoothstep(uSeaLevel - 1.0, uSeaLevel + 6.0, h));
        float grassMask = smoothstep(uSeaLevel + 4.0, uSeaLevel + 24.0, h) * (1.0 - smoothstep(320.0, 620.0, h));
        albedo = mix(albedo, grass, grassMask);
        albedo = mix(albedo, tundra, smoothstep(260.0, 520.0, h));

        // Eroded hydraulic gullies expose lighter gravel/scree & damp rock
        float gullyMask = smoothstep(0.12, 0.58, vFlow) * smoothstep(uSeaLevel + 5.0, uSeaLevel + 40.0, h);
        albedo = mix(albedo, scree, gullyMask * 0.72);

        // Steep cliff faces expose striated rock
        float rockMask = smoothstep(0.18, 0.44, slope);
        albedo = mix(albedo, rock, rockMask);

        // Snow line on high peaks where slope allows accumulation
        float snowNoise = dn1.x * 65.0;
        float snowMask = smoothstep(560.0 + snowNoise, 780.0 + snowNoise, h) * (1.0 - smoothstep(0.38, 0.62, slope));
        albedo = mix(albedo, snow, snowMask);

        // Subtle darkening in wet shoreline zone
        float wet = 1.0 - smoothstep(uSeaLevel - 0.5, uSeaLevel + 4.5, h);
        albedo *= mix(1.0, 0.62, wet);

        // PBR-like Cook-Torrance diffuse + crisp GGX highlight for wet sand & snow
        float roughness = mix(0.92, 0.22, wet * 0.85 + snowMask * 0.35);
        float NdotL = max(dot(N, uSunDir), 0.0);
        float NdotV = max(dot(N, V), 0.001);
        vec3 H = normalize(uSunDir + V);
        float NdotH = max(dot(N, H), 0.0);

        float a2 = roughness * roughness * roughness * roughness;
        float denom = (NdotH * NdotH * (a2 - 1.0) + 1.0);
        float D = a2 / max(3.14159 * denom * denom, 0.0001);
        float F = 0.04 + 0.96 * pow(1.0 - max(dot(H, V), 0.0), 5.0);
        float spec = D * F * NdotL * 0.35 / max(4.0 * NdotV * NdotL, 0.08);

        // Hemisphere ambient + subtle crevice AO from erosion flow
        float ao = 1.0 - clamp(vFlow * 0.22 + slope * 0.18, 0.0, 0.38);
        vec3 ambient = mix(uGroundBounce, uSkyColor, N.y * 0.5 + 0.5) * ao * 0.48;
        vec3 color = albedo * (ambient + uSunColor * NdotL * 1.35) + uSunColor * spec;

        // Warm aerial perspective / height-attenuated exponential fog
        float fogAmt = 1.0 - exp(-pow(dist * uFogDensity * mix(1.15, 0.55, clamp(h / 900.0, 0.0, 1.0)), 1.55));
        float sunGlow = pow(max(dot(-V, uSunDir), 0.0), 6.0);
        vec3 fogCol = mix(uFogColor, uSunColor * 1.1, sunGlow * 0.42);
        color = mix(color, fogCol, clamp(fogAmt, 0.0, 1.0));

        gl_FragColor = vec4(color, 1.0);
      }
    `,
  });

  const mesh = new THREE.Mesh(geo, terrainMat);
  mesh.receiveShadow = true;
  group.add(mesh);

  const airfield = buildAirfieldProps(group);

  const sampleHeight = (wx: number, wz: number): number => {
    const u = ((wx / TERRAIN_SIZE) + 0.5) * (n - 1);
    const v = ((wz / TERRAIN_SIZE) + 0.5) * (n - 1);
    if (u < 0 || u >= n - 1 || v < 0 || v >= n - 1) return -80;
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

  const update = (time: number, sunDir: THREE.Vector3, fogColor: THREE.Color) => {
    terrainMat.uniforms.uSunDir.value.copy(sunDir);
    terrainMat.uniforms.uFogColor.value.copy(fogColor);
    const warm = Math.max(0.15, Math.min(1.0, sunDir.y * 3.0 + 0.35));
    terrainMat.uniforms.uSunColor.value.setRGB(1.0, 0.62 + warm * 0.33, 0.38 + warm * 0.55);

    // Rotate radar dish continuously
    airfield.radarDish.rotation.y = time * 1.15;

    // Anti-collision tower beacon pulse
    const pulse = Math.pow(Math.max(0, Math.sin(time * 3.4)), 6.0);
    airfield.towerBeaconGlow.material.opacity = 0.25 + pulse * 0.85;
    const sc = 18 + pulse * 26;
    airfield.towerBeaconGlow.scale.set(sc, sc, 1);

    // Sequential approach "rabbit" strobe chase toward runway
    const idx = Math.floor((time * 12) % airfield.rabbitLights.length);
    const active = airfield.rabbitLights.length - 1 - idx;
    for (let i = 0; i < airfield.rabbitLights.length; i++) {
      airfield.rabbitLights[i].visible = i === active;
    }
  };

  return {
    group,
    heightMap: height,
    heightTexture,
    ...airfield,
    sampleHeight,
    update,
  };
}
