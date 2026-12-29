import * as THREE from 'three';
import { createGlowTexture, createSmokeTexture } from './textures';

interface TrailRibbon {
  mesh: THREE.Mesh;
  pos: Float32Array;
  alpha: Float32Array;
  pts: THREE.Vector3[];
  strengths: number[];
  maxPts: number;
  width: number;
}

interface SmokePuff {
  sprite: THREE.Sprite;
  vel: THREE.Vector3;
  age: number;
  life: number;
  startScale: number;
  endScale: number;
  baseOpacity: number;
  active: boolean;
}

interface Particle {
  x: number; y: number; z: number;
  vx: number; vy: number; vz: number;
  age: number; life: number; size: number;
  r: number; g: number; b: number;
  active: boolean;
}

export interface EffectsSystem {
  group: THREE.Group;
  reset: () => void;
  startFlightAudio: () => void;
  missileLaunch: (pos: THREE.Vector3, dir: THREE.Vector3) => void;
  missileTrail: (pos: THREE.Vector3, vel: THREE.Vector3) => void;
  missileImpact: (pos: THREE.Vector3, scale: number) => void;
  terrainImpact: (pos: THREE.Vector3, scale: number) => void;
  startMissileSound: () => () => void;
  update: (
    dt: number,
    time: number,
    jetPos: THREE.Vector3,
    jetVel: THREE.Vector3,
    jetQuat: THREE.Quaternion,
    cameraPos: THREE.Vector3,
    leftNozzle: THREE.Vector3,
    rightNozzle: THREE.Vector3,
    tipL: THREE.Vector3,
    tipR: THREE.Vector3,
    cTipL: THREE.Vector3,
    cTipR: THREE.Vector3,
    throttle: number,
    fuel: number,
    gLoad: number,
    alphaDeg: number,
    crashed: boolean,
    gearDown: boolean,
    sunColor: THREE.Color,
    seaLevel: number,
    hasWater: boolean,
  ) => void;
}

function makeRibbon(maxPts: number, width: number, color: THREE.Color): TrailRibbon {
  const pos = new Float32Array(maxPts * 2 * 3);
  const alpha = new Float32Array(maxPts * 2);
  const uv = new Float32Array(maxPts * 2 * 2);
  const idx: number[] = [];

  for (let i = 0; i < maxPts; i++) {
    const v = i / (maxPts - 1);
    uv[i * 4 + 0] = 0;
    uv[i * 4 + 1] = v;
    uv[i * 4 + 2] = 1;
    uv[i * 4 + 3] = v;
    if (i < maxPts - 1) {
      const a = i * 2;
      idx.push(a, a + 1, a + 2, a + 1, a + 3, a + 2);
    }
  }

  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  geo.setAttribute('aAlpha', new THREE.BufferAttribute(alpha, 1));
  geo.setAttribute('uv', new THREE.BufferAttribute(uv, 2));
  geo.setIndex(idx);

  const mat = new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    side: THREE.DoubleSide,
    uniforms: {
      uColor: { value: color.clone() },
    },
    vertexShader: /* glsl */ `
      attribute float aAlpha;
      varying float vAlpha;
      varying vec2 vUv;
      void main() {
        vAlpha = aAlpha;
        vUv = uv;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
      }
    `,
    fragmentShader: /* glsl */ `
      uniform vec3 uColor;
      varying float vAlpha;
      varying vec2 vUv;
      void main() {
        float across = sin(vUv.x * 3.14159);
        float a = vAlpha * across * across;
        if (a < 0.005) discard;
        gl_FragColor = vec4(uColor, a);
      }
    `,
  });

  const mesh = new THREE.Mesh(geo, mat);
  mesh.frustumCulled = false;

  return {
    mesh,
    pos,
    alpha,
    pts: Array.from({ length: maxPts }, () => new THREE.Vector3()),
    strengths: new Array<number>(maxPts).fill(0),
    maxPts,
    width,
  };
}

function updateRibbon(r: TrailRibbon, head: THREE.Vector3, strength: number, camPos: THREE.Vector3): void {
  for (let i = r.maxPts - 1; i > 0; i--) {
    r.pts[i].copy(r.pts[i - 1]);
    r.strengths[i] = r.strengths[i - 1] * 0.968;
  }
  r.pts[0].copy(head);
  r.strengths[0] = strength;

  const dir = new THREE.Vector3();
  const toCam = new THREE.Vector3();
  const side = new THREE.Vector3();

  for (let i = 0; i < r.maxPts; i++) {
    const t = i / (r.maxPts - 1);
    if (i < r.maxPts - 1) {
      dir.subVectors(r.pts[i], r.pts[i + 1]);
    } else {
      dir.subVectors(r.pts[i - 1], r.pts[i]);
    }
    if (dir.lengthSq() < 1e-6) dir.set(0, 0, -1);
    toCam.subVectors(camPos, r.pts[i]).normalize();
    side.crossVectors(dir, toCam).normalize();
    const w = r.width * (0.55 + t * 2.6);
    const p = r.pts[i];
    const base = i * 6;
    r.pos[base + 0] = p.x + side.x * w;
    r.pos[base + 1] = p.y + side.y * w;
    r.pos[base + 2] = p.z + side.z * w;
    r.pos[base + 3] = p.x - side.x * w;
    r.pos[base + 4] = p.y - side.y * w;
    r.pos[base + 5] = p.z - side.z * w;

    const fade = Math.pow(1 - t, 1.4) * (1 - Math.exp(-i * 0.45));
    const a = r.strengths[i] * fade;
    r.alpha[i * 2] = a;
    r.alpha[i * 2 + 1] = a;
  }

  (r.mesh.geometry.attributes.position as THREE.BufferAttribute).needsUpdate = true;
  (r.mesh.geometry.attributes.aAlpha as THREE.BufferAttribute).needsUpdate = true;
}

export function createEffects(): EffectsSystem {
  const group = new THREE.Group();
  const smokeTex = createSmokeTexture(128);
  const glowTex = createGlowTexture(64);

  // 1. Wingtip & Canard Vapor Trail Ribbons
  const wingRibbonL = makeRibbon(72, 0.24, new THREE.Color(0xf4f7fc));
  const wingRibbonR = makeRibbon(72, 0.24, new THREE.Color(0xf4f7fc));
  const canardRibbonL = makeRibbon(40, 0.14, new THREE.Color(0xeef3fa));
  const canardRibbonR = makeRibbon(40, 0.14, new THREE.Color(0xeef3fa));
  group.add(wingRibbonL.mesh, wingRibbonR.mesh, canardRibbonL.mesh, canardRibbonR.mesh);

  // 2. Volumetric Smoke & Contrail Puff Pool
  const MAX_SMOKE = 130;
  const smokePuffs: SmokePuff[] = [];
  for (let i = 0; i < MAX_SMOKE; i++) {
    const mat = new THREE.SpriteMaterial({
      map: smokeTex,
      transparent: true,
      depthWrite: false,
      opacity: 0,
      color: 0xd8dce0,
    });
    const sprite = new THREE.Sprite(mat);
    sprite.visible = false;
    group.add(sprite);
    smokePuffs.push({
      sprite,
      vel: new THREE.Vector3(),
      age: 0,
      life: 1,
      startScale: 1,
      endScale: 6,
      baseOpacity: 0.4,
      active: false,
    });
  }
  let smokeCursor = 0;
  let smokeTimer = 0;

  const spawnSmoke = (
    pos: THREE.Vector3,
    vel: THREE.Vector3,
    life: number,
    startScale: number,
    endScale: number,
    opacity: number,
    colorHex: number,
  ) => {
    const p = smokePuffs[smokeCursor];
    smokeCursor = (smokeCursor + 1) % MAX_SMOKE;
    p.active = true;
    p.age = 0;
    p.life = life;
    p.startScale = startScale;
    p.endScale = endScale;
    p.baseOpacity = opacity;
    p.vel.copy(vel);
    p.sprite.position.copy(pos);
    p.sprite.scale.set(startScale, startScale, 1);
    p.sprite.material.color.setHex(colorHex);
    p.sprite.material.rotation = Math.random() * Math.PI * 2;
    p.sprite.visible = true;
  };

  // 3. High-Performance Dynamic Particle System (sparks, sea spray, crash debris/fire)
  const MAX_PARTICLES = 420;
  const particles: Particle[] = Array.from({ length: MAX_PARTICLES }, () => ({
    x: 0, y: -9999, z: 0, vx: 0, vy: 0, vz: 0,
    age: 0, life: 1, size: 1, r: 1, g: 1, b: 1, active: false,
  }));
  const pPos = new Float32Array(MAX_PARTICLES * 3);
  const pCol = new Float32Array(MAX_PARTICLES * 3);
  const pSize = new Float32Array(MAX_PARTICLES);
  const pAlpha = new Float32Array(MAX_PARTICLES);
  const pGeo = new THREE.BufferGeometry();
  pGeo.setAttribute('position', new THREE.BufferAttribute(pPos, 3));
  pGeo.setAttribute('aColor', new THREE.BufferAttribute(pCol, 3));
  pGeo.setAttribute('aSize', new THREE.BufferAttribute(pSize, 1));
  pGeo.setAttribute('aAlpha', new THREE.BufferAttribute(pAlpha, 1));

  const pMat = new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    blending: THREE.AdditiveBlending,
    uniforms: {
      uMap: { value: glowTex },
    },
    vertexShader: /* glsl */ `
      attribute vec3 aColor;
      attribute float aSize;
      attribute float aAlpha;
      varying vec3 vColor;
      varying float vAlpha;
      void main() {
        vColor = aColor;
        vAlpha = aAlpha;
        vec4 mv = modelViewMatrix * vec4(position, 1.0);
        gl_PointSize = clamp(aSize * (420.0 / max(1.0, -mv.z)), 1.0, 56.0);
        gl_Position = projectionMatrix * mv;
      }
    `,
    fragmentShader: /* glsl */ `
      uniform sampler2D uMap;
      varying vec3 vColor;
      varying float vAlpha;
      void main() {
        vec4 tex = texture2D(uMap, gl_PointCoord);
        float a = tex.a * vAlpha;
        if (a < 0.01) discard;
        gl_FragColor = vec4(vColor * tex.rgb * a, a);
      }
    `,
  });
  const particlePoints = new THREE.Points(pGeo, pMat);
  particlePoints.frustumCulled = false;
  group.add(particlePoints);

  let pCursor = 0;
  const spawnParticle = (
    x: number, y: number, z: number,
    vx: number, vy: number, vz: number,
    life: number, size: number, r: number, g: number, b: number,
  ) => {
    const pt = particles[pCursor];
    pCursor = (pCursor + 1) % MAX_PARTICLES;
    pt.active = true;
    pt.x = x; pt.y = y; pt.z = z;
    pt.vx = vx; pt.vy = vy; pt.vz = vz;
    pt.age = 0; pt.life = life; pt.size = size;
    pt.r = r; pt.g = g; pt.b = b;
  };

  // 4. Airflow Speed Dust / Moisture Motes around Camera (visceral sense of Mach speed)
  const MOTE_COUNT = 160;
  const motePos = new Float32Array(MOTE_COUNT * 3);
  const moteSpread = 150;
  for (let i = 0; i < MOTE_COUNT; i++) {
    motePos[i * 3 + 0] = (Math.random() - 0.5) * moteSpread;
    motePos[i * 3 + 1] = (Math.random() - 0.5) * moteSpread;
    motePos[i * 3 + 2] = (Math.random() - 0.5) * moteSpread;
  }
  const moteGeo = new THREE.BufferGeometry();
  moteGeo.setAttribute('position', new THREE.BufferAttribute(motePos, 3));
  const moteMat = new THREE.PointsMaterial({
    color: 0xffffff,
    map: glowTex,
    size: 1.05,
    transparent: true,
    opacity: 0.28,
    depthWrite: false,
    blending: THREE.AdditiveBlending,
  });
  const motes = new THREE.Points(moteGeo, moteMat);
  motes.frustumCulled = false;
  group.add(motes);

  let crashBurstDone = false;

  const reset = () => {
    crashBurstDone = false;
    for (const r of [wingRibbonL, wingRibbonR, canardRibbonL, canardRibbonR]) {
      r.strengths.fill(0);
    }
    for (const p of smokePuffs) {
      p.active = false;
      p.sprite.visible = false;
    }
    for (const pt of particles) {
      pt.active = false;
      pt.y = -9999;
    }
  };

  const backDir = new THREE.Vector3();
  const tmpVec = new THREE.Vector3();
  const tmpVel = new THREE.Vector3();
  let audioContext: AudioContext | null = null;
  let impactNoise: AudioBuffer | null = null;
  let flightWindSource: AudioBufferSourceNode | null = null;
  let flightWindFilter: BiquadFilterNode | null = null;
  let flightWindGain: GainNode | null = null;

  const getAudioContext = (): AudioContext | null => {
    if (!window.AudioContext) return null;
    audioContext ??= new AudioContext();
    if (audioContext.state === 'suspended') void audioContext.resume();
    return audioContext;
  };

  const startFlightAudio = () => {
    const ctx = getAudioContext();
    if (!ctx || flightWindSource) return;
    const length = ctx.sampleRate * 4;
    const buffer = ctx.createBuffer(1, length, ctx.sampleRate);
    const samples = buffer.getChannelData(0);
    let last = 0;
    for (let i = 0; i < length; i++) {
      const white = Math.random() * 2 - 1;
      last = last * 0.985 + white * 0.015;
      samples[i] = last * 2.8;
    }
    flightWindSource = ctx.createBufferSource();
    flightWindFilter = ctx.createBiquadFilter();
    flightWindGain = ctx.createGain();
    flightWindSource.buffer = buffer;
    flightWindSource.loop = true;
    flightWindFilter.type = 'bandpass';
    flightWindFilter.frequency.value = 520;
    flightWindFilter.Q.value = 0.45;
    flightWindGain.gain.value = 0.0001;
    flightWindSource.connect(flightWindFilter).connect(flightWindGain).connect(ctx.destination);
    flightWindSource.start();
  };

  const missileLaunch = (pos: THREE.Vector3, dir: THREE.Vector3) => {
    backDir.copy(dir).normalize().negate();
    for (let i = 0; i < 22; i++) {
      const speed = 16 + Math.random() * 52;
      spawnParticle(
        pos.x, pos.y, pos.z,
        backDir.x * speed + (Math.random() - 0.5) * 10,
        backDir.y * speed + (Math.random() - 0.5) * 10,
        backDir.z * speed + (Math.random() - 0.5) * 10,
        0.16 + Math.random() * 0.36,
        2.2 + Math.random() * 3.2,
        2.2, 1.1 + Math.random() * 0.8, 0.42,
      );
    }
    for (let i = 0; i < 5; i++) {
      tmpVec.copy(pos).addScaledVector(backDir, i * 1.1);
      tmpVel.copy(backDir).multiplyScalar(7 + Math.random() * 10);
      spawnSmoke(tmpVec, tmpVel, 1.7 + Math.random() * 0.7, 0.7, 6.5, 0.52, i < 2 ? 0xb9bec4 : 0x777d84);
    }

    const ctx = getAudioContext();
    if (!ctx) return;
    const now = ctx.currentTime;
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();
    osc.type = 'sawtooth';
    osc.frequency.setValueAtTime(180, now);
    osc.frequency.exponentialRampToValueAtTime(62, now + 0.48);
    gain.gain.setValueAtTime(0.0001, now);
    gain.gain.exponentialRampToValueAtTime(0.075, now + 0.025);
    gain.gain.exponentialRampToValueAtTime(0.0001, now + 0.5);
    osc.connect(gain).connect(ctx.destination);
    osc.start(now);
    osc.stop(now + 0.52);
  };

  const missileTrail = (pos: THREE.Vector3, vel: THREE.Vector3) => {
    backDir.copy(vel).normalize().negate();
    tmpVec.copy(pos).addScaledVector(backDir, 2.2);
    tmpVel.copy(backDir).multiplyScalar(22);
    tmpVel.y += 1.2;
    spawnSmoke(tmpVec, tmpVel, 2.6, 1.15, 11.5, 0.28, 0xb9bdc2);
    if (Math.random() < 0.72) {
      spawnParticle(
        tmpVec.x, tmpVec.y, tmpVec.z,
        backDir.x * 32 + (Math.random() - 0.5) * 5,
        backDir.y * 32 + (Math.random() - 0.5) * 5,
        backDir.z * 32 + (Math.random() - 0.5) * 5,
        0.16 + Math.random() * 0.18,
        1.3 + Math.random() * 1.8,
        2.4, 1.15 + Math.random() * 0.6, 0.42,
      );
    }
  };

  const missileImpact = (pos: THREE.Vector3, scale: number) => {
    for (let i = 0; i < 52; i++) {
      const angle = Math.random() * Math.PI * 2;
      const elevation = Math.random() * Math.PI;
      const speed = (12 + Math.random() * 72) * scale / 52;
      spawnParticle(
        pos.x, pos.y, pos.z,
        Math.cos(angle) * Math.sin(elevation) * speed,
        Math.cos(elevation) * speed + 7,
        Math.sin(angle) * Math.sin(elevation) * speed,
        0.45 + Math.random() * 1.0,
        2.2 + Math.random() * 4.4,
        2.2, 0.7 + Math.random() * 1.0, 0.18,
      );
    }
    for (let i = 0; i < 16; i++) {
      tmpVec.set(
        pos.x + (Math.random() - 0.5) * scale * 0.3,
        pos.y + (Math.random() - 0.5) * scale * 0.2,
        pos.z + (Math.random() - 0.5) * scale * 0.3,
      );
      tmpVel.set((Math.random() - 0.5) * 9, 4 + Math.random() * 14, (Math.random() - 0.5) * 9);
      spawnSmoke(tmpVec, tmpVel, 3.4 + Math.random() * 2.4, scale * 0.06, scale * 0.46, 0.68, i < 5 ? 0x544d47 : 0x292a2d);
    }

    const ctx = getAudioContext();
    if (!ctx) return;
    if (!impactNoise) {
      impactNoise = ctx.createBuffer(1, Math.floor(ctx.sampleRate * 0.8), ctx.sampleRate);
      const samples = impactNoise.getChannelData(0);
      for (let i = 0; i < samples.length; i++) samples[i] = Math.random() * 2 - 1;
    }
    const now = ctx.currentTime;
    const noise = ctx.createBufferSource();
    const filter = ctx.createBiquadFilter();
    const gain = ctx.createGain();
    noise.buffer = impactNoise;
    filter.type = 'lowpass';
    filter.frequency.setValueAtTime(1200, now);
    filter.frequency.exponentialRampToValueAtTime(150, now + 0.65);
    gain.gain.setValueAtTime(0.16, now);
    gain.gain.exponentialRampToValueAtTime(0.0001, now + 0.75);
    noise.connect(filter).connect(gain).connect(ctx.destination);
    noise.start(now);
    noise.stop(now + 0.78);
  };

  const terrainImpact = (pos: THREE.Vector3, scale: number) => {
    for (let i = 0; i < 72; i++) {
      const angle = Math.random() * Math.PI * 2;
      const elevation = Math.random() * Math.PI * 0.72;
      const speed = (20 + Math.random() * 76) * scale;
      const earthy = Math.random();
      spawnParticle(
        pos.x, pos.y, pos.z,
        Math.cos(angle) * Math.sin(elevation) * speed,
        Math.cos(elevation) * speed + 12,
        Math.sin(angle) * Math.sin(elevation) * speed,
        0.9 + Math.random() * 1.8,
        2.8 + Math.random() * 5.2,
        earthy > 0.58 ? 1.35 : 0.88,
        earthy > 0.58 ? 0.66 : 0.43,
        earthy > 0.58 ? 0.34 : 0.24,
      );
    }

    for (let i = 0; i < 28; i++) {
      tmpVec.set(
        pos.x + (Math.random() - 0.5) * 10 * scale,
        pos.y + Math.random() * 6 * scale,
        pos.z + (Math.random() - 0.5) * 10 * scale,
      );
      tmpVel.set(
        (Math.random() - 0.5) * 18 * scale,
        7 + Math.random() * 20 * scale,
        (Math.random() - 0.5) * 18 * scale,
      );
      const dustColor = i < 7 ? 0x9b5631 : i < 17 ? 0xb47a50 : 0x66534a;
      spawnSmoke(
        tmpVec,
        tmpVel,
        4.2 + Math.random() * 3.2,
        3.5 * scale,
        (28 + Math.random() * 34) * scale,
        0.62,
        dustColor,
      );
    }
  };

  const startMissileSound = (): (() => void) => {
    const ctx = getAudioContext();
    if (!ctx) return () => undefined;
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();
    const filter = ctx.createBiquadFilter();
    osc.type = 'sawtooth';
    osc.frequency.value = 92;
    filter.type = 'lowpass';
    filter.frequency.value = 260;
    gain.gain.value = 0.018;
    osc.connect(filter).connect(gain).connect(ctx.destination);
    osc.start();
    let stopped = false;
    return () => {
      if (stopped) return;
      stopped = true;
      const now = ctx.currentTime;
      gain.gain.cancelScheduledValues(now);
      gain.gain.setTargetAtTime(0.0001, now, 0.035);
      osc.stop(now + 0.16);
    };
  };

  const update = (
    dt: number,
    _time: number,
    jetPos: THREE.Vector3,
    jetVel: THREE.Vector3,
    jetQuat: THREE.Quaternion,
    cameraPos: THREE.Vector3,
    leftNozzle: THREE.Vector3,
    rightNozzle: THREE.Vector3,
    tipL: THREE.Vector3,
    tipR: THREE.Vector3,
    cTipL: THREE.Vector3,
    cTipR: THREE.Vector3,
    throttle: number,
    fuel: number,
    gLoad: number,
    alphaDeg: number,
    crashed: boolean,
    gearDown: boolean,
    sunColor: THREE.Color,
    seaLevel: number,
    hasWater: boolean,
  ) => {
    const speed = jetVel.length();
    if (flightWindGain && flightWindFilter && audioContext) {
      const now = audioContext.currentTime;
      const speedNorm = THREE.MathUtils.clamp(speed / 360, 0, 1);
      flightWindGain.gain.setTargetAtTime(0.006 + speedNorm * speedNorm * 0.022, now, 0.12);
      flightWindFilter.frequency.setTargetAtTime(300 + speedNorm * 560, now, 0.18);
    }
    backDir.set(0, 0, 1).applyQuaternion(jetQuat);

    // Update vapor trail ribbon strength from G-load, AoA & airspeed
    const vStrength = crashed
      ? 0
      : THREE.MathUtils.clamp((speed - 65) / 110, 0, 1) *
        Math.max(
          0.16,
          THREE.MathUtils.clamp((Math.abs(gLoad) - 1.6) / 3.8, 0, 0.92),
          THREE.MathUtils.clamp((Math.abs(alphaDeg) - 5.5) / 12, 0, 0.85),
        );
    const cStrength = vStrength > 0.3 ? (vStrength - 0.3) * 0.85 : 0;

    if (speed > 20 || crashed) {
      updateRibbon(wingRibbonL, tipL, vStrength, cameraPos);
      updateRibbon(wingRibbonR, tipR, vStrength, cameraPos);
      updateRibbon(canardRibbonL, cTipL, cStrength, cameraPos);
      updateRibbon(canardRibbonR, cTipR, cStrength, cameraPos);
    }

    // One-shot crash explosion fireball & debris burst
    if (crashed && !crashBurstDone) {
      crashBurstDone = true;
      for (let i = 0; i < 95; i++) {
        const sp = 14 + Math.random() * 58;
        const th = Math.random() * Math.PI * 2;
        const ph = Math.random() * Math.PI * 0.55;
        spawnParticle(
          jetPos.x, jetPos.y + 1, jetPos.z,
          Math.cos(th) * Math.cos(ph) * sp, Math.sin(ph) * sp + 8, Math.sin(th) * Math.cos(ph) * sp,
          0.8 + Math.random() * 1.4, 3.8 + Math.random() * 5.2,
          2.6, 0.85 + Math.random() * 0.9, 0.25,
        );
      }
      for (let i = 0; i < 24; i++) {
        tmpVec.copy(jetPos).addScaledVector(new THREE.Vector3(Math.random() - 0.5, Math.random() * 0.8, Math.random() - 0.5), 6);
        tmpVel.set((Math.random() - 0.5) * 14, 10 + Math.random() * 24, (Math.random() - 0.5) * 14);
        spawnSmoke(tmpVec, tmpVel, 4.5 + Math.random() * 3.0, 5, 36, 0.72, i < 8 ? 0xff7b33 : 0x26262a);
      }
    }

    // Continuous volumetric exhaust smoke / contrail puffs
    smokeTimer += dt;
    const ab = throttle > 0.9 && fuel > 0;
    const smokeInterval = ab ? 0.032 : 0.065;
    if (!crashed && fuel > 0 && throttle > 0.15 && smokeTimer >= smokeInterval) {
      smokeTimer = 0;
      const highAlt = jetPos.y > 1400;
      const col = ab ? 0xd9d2cc : highAlt ? 0xf2f4f8 : 0xbec5cc;
      for (const nz of [leftNozzle, rightNozzle]) {
        tmpVel.copy(backDir).multiplyScalar(18 + throttle * 16);
        tmpVel.x += (Math.random() - 0.5) * 3.5;
        tmpVel.y += (Math.random() - 0.5) * 3.5 + 1.2;
        tmpVel.z += (Math.random() - 0.5) * 3.5;
        spawnSmoke(
          nz,
          tmpVel,
          highAlt ? 3.2 : 1.8,
          ab ? 1.5 : 1.0,
          ab ? 11.5 : highAlt ? 14.0 : 7.5,
          highAlt ? 0.36 : ab ? 0.24 : 0.14,
          col,
        );
      }
    }

    // Touchdown tire smoke when rolling fast on runway
    if (!crashed && gearDown && jetPos.y <= 2.35 && speed > 28 && Math.random() < dt * 22) {
      tmpVec.set(jetPos.x + (Math.random() > 0.5 ? 2 : -2), 0.7, jetPos.z + 1.6);
      tmpVel.set((Math.random() - 0.5) * 4, 2 + Math.random() * 4, (Math.random() - 0.5) * 4);
      spawnSmoke(tmpVec, tmpVel, 1.4, 1.2, 8.5, 0.42, 0xe8e8ea);
    }

    // Afterburner sparks & embers
    if (!crashed && ab && Math.random() < dt * 75) {
      const nz = Math.random() > 0.5 ? leftNozzle : rightNozzle;
      spawnParticle(
        nz.x + (Math.random() - 0.5) * 0.4,
        nz.y + (Math.random() - 0.5) * 0.4,
        nz.z + (Math.random() - 0.5) * 0.4,
        backDir.x * 55 + (Math.random() - 0.5) * 8,
        backDir.y * 55 + (Math.random() - 0.5) * 8,
        backDir.z * 55 + (Math.random() - 0.5) * 8,
        0.18 + Math.random() * 0.25,
        0.85 + Math.random() * 0.9,
        2.5, 1.35 + Math.random() * 0.6, 0.45,
      );
    }

    // Sea spray rooster tail when skimming low over the ocean
    const altWater = jetPos.y - seaLevel;
    if (hasWater && !crashed && altWater > 1 && altWater < 65 && speed > 55 && Math.random() < dt * 65 * (1 - altWater / 65)) {
      const side = (Math.random() - 0.5) * 18;
      spawnParticle(
        jetPos.x + side,
        seaLevel + 0.8,
        jetPos.z + (Math.random() - 0.5) * 14,
        (Math.random() - 0.5) * 12,
        6 + Math.random() * 20 * (1 - altWater / 65),
        (Math.random() - 0.5) * 12,
        0.9 + Math.random() * 0.8,
        3.2 + Math.random() * 3.8,
        0.92, 0.96, 1.0,
      );
    }

    // Step smoke puffs
    for (const p of smokePuffs) {
      if (!p.active) continue;
      p.age += dt;
      if (p.age >= p.life) {
        p.active = false;
        p.sprite.visible = false;
        continue;
      }
      const t = p.age / p.life;
      p.sprite.position.addScaledVector(p.vel, dt);
      p.vel.multiplyScalar(1 - dt * 1.4);
      const sc = THREE.MathUtils.lerp(p.startScale, p.endScale, Math.pow(t, 0.72));
      p.sprite.scale.set(sc, sc, 1);
      p.sprite.material.opacity = p.baseOpacity * Math.sin(Math.min(1, t * 5) * Math.PI * 0.5) * Math.pow(1 - t, 1.5);
      p.sprite.material.color.lerp(sunColor, dt * 0.15);
    }

    // Step GPU particles
    for (let i = 0; i < MAX_PARTICLES; i++) {
      const pt = particles[i];
      if (!pt.active) {
        pAlpha[i] = 0;
        continue;
      }
      pt.age += dt;
      if (pt.age >= pt.life) {
        pt.active = false;
        pAlpha[i] = 0;
        continue;
      }
      pt.x += pt.vx * dt;
      pt.y += pt.vy * dt;
      pt.z += pt.vz * dt;
      pt.vy -= 4.5 * dt;
      const t = pt.age / pt.life;
      pPos[i * 3 + 0] = pt.x;
      pPos[i * 3 + 1] = pt.y;
      pPos[i * 3 + 2] = pt.z;
      pCol[i * 3 + 0] = pt.r;
      pCol[i * 3 + 1] = pt.g;
      pCol[i * 3 + 2] = pt.b;
      pSize[i] = pt.size * (1 + t * 0.8);
      pAlpha[i] = Math.pow(1 - t, 1.4);
    }
    (pGeo.attributes.position as THREE.BufferAttribute).needsUpdate = true;
    (pGeo.attributes.aColor as THREE.BufferAttribute).needsUpdate = true;
    (pGeo.attributes.aSize as THREE.BufferAttribute).needsUpdate = true;
    (pGeo.attributes.aAlpha as THREE.BufferAttribute).needsUpdate = true;

    // Wrap ambient airflow motes box around camera
    const half = moteSpread * 0.5;
    for (let i = 0; i < MOTE_COUNT; i++) {
      const b = i * 3;
      let dx = motePos[b + 0] - cameraPos.x;
      let dy = motePos[b + 1] - cameraPos.y;
      let dz = motePos[b + 2] - cameraPos.z;
      if (dx < -half) dx += moteSpread; else if (dx > half) dx -= moteSpread;
      if (dy < -half) dy += moteSpread; else if (dy > half) dy -= moteSpread;
      if (dz < -half) dz += moteSpread; else if (dz > half) dz -= moteSpread;
      motePos[b + 0] = cameraPos.x + dx;
      motePos[b + 1] = cameraPos.y + dy;
      motePos[b + 2] = cameraPos.z + dz;
    }
    (moteGeo.attributes.position as THREE.BufferAttribute).needsUpdate = true;
    moteMat.opacity = THREE.MathUtils.clamp((speed - 35) / 260, 0.04, 0.34);
  };

  return { group, reset, startFlightAudio, missileLaunch, missileTrail, missileImpact, terrainImpact, startMissileSound, update };
}
