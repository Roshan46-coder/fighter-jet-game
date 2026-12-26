import * as THREE from 'three';
import { createState, step, DT, KT, State, Input } from './aero';
import { createTerrain, SEA_LEVEL } from './terrain';
import { createWater } from './water';
import { createSky } from './sky';
import { createEurofighterJet } from './jet';
import { createEffects } from './effects';
import { createPostPipeline } from './post';

// Lighting presets cycled with KeyL
const LIGHTING = [
  {
    name: 'GOLDEN HOUR',
    sunDir: new THREE.Vector3(-0.78, 0.145, -0.61).normalize(),
    fog: new THREE.Color(0xdca072),
    sky: new THREE.Color(0x2a5388),
    sunColor: new THREE.Color(0xffbd75),
    sunInt: 2.9,
    hemiInt: 1.05,
    exposure: 1.04,
  },
  {
    name: 'HIGH NOON',
    sunDir: new THREE.Vector3(-0.35, 0.82, -0.45).normalize(),
    fog: new THREE.Color(0x9fb8d4),
    sky: new THREE.Color(0x2e64b0),
    sunColor: new THREE.Color(0xfff5e4),
    sunInt: 2.7,
    hemiInt: 1.25,
    exposure: 0.92,
  },
  {
    name: 'TWILIGHT',
    sunDir: new THREE.Vector3(-0.85, 0.045, -0.52).normalize(),
    fog: new THREE.Color(0x6e5c78),
    sky: new THREE.Color(0x132040),
    sunColor: new THREE.Color(0xff7e4a),
    sunInt: 1.9,
    hemiInt: 0.72,
    exposure: 1.18,
  },
];

const CAMERA_MODES = ['CHASE', 'CLOSE', 'ORBIT', 'COCKPIT', 'FLYBY'] as const;

const renderer = new THREE.WebGLRenderer({ antialias: true, powerPreference: 'high-performance' });
renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
renderer.setSize(innerWidth, innerHeight);
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.04;
renderer.outputColorSpace = THREE.SRGBColorSpace;
document.body.prepend(renderer.domElement);

const scene = new THREE.Scene();
const camera = new THREE.PerspectiveCamera(64, innerWidth / innerHeight, 0.4, 38000);

// Lights
const sunLight = new THREE.DirectionalLight(0xffbd75, 2.9);
const hemiLight = new THREE.HemisphereLight(0x88b4ff, 0x443528, 1.05);
scene.add(sunLight, hemiLight);

// Environment reflections (PMREM baked from sky dome gradient for realistic PBR metallic sheen)
const pmrem = new THREE.PMREMGenerator(renderer);
let envRT: THREE.WebGLRenderTarget | null = null;
function bakeEnvironment(fogCol: THREE.Color, skyCol: THREE.Color, sunCol: THREE.Color, sunDir: THREE.Vector3) {
  const envScene = new THREE.Scene();
  const mat = new THREE.ShaderMaterial({
    side: THREE.BackSide,
    uniforms: { uFog: { value: fogCol }, uSky: { value: skyCol }, uSun: { value: sunCol }, uDir: { value: sunDir } },
    vertexShader: `varying vec3 vD; void main(){ vD = normalize(position); gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.0); }`,
    fragmentShader: `
      uniform vec3 uFog, uSky, uSun, uDir; varying vec3 vD;
      void main() {
        vec3 d = normalize(vD);
        vec3 c = d.y > 0.0 ? mix(uFog, uSky, pow(d.y, 0.55)) : mix(uFog * 0.6, vec3(0.08,0.12,0.16), clamp(-d.y*3.0,0.0,1.0));
        c += uSun * (pow(max(dot(d, uDir), 0.0), 12.0) * 1.2 + smoothstep(0.996, 0.999, dot(d, uDir)) * 4.0);
        gl_FragColor = vec4(c, 1.0);
      }
    `,
  });
  envScene.add(new THREE.Mesh(new THREE.SphereGeometry(100, 16, 12), mat));
  const nextRT = pmrem.fromScene(envScene, 0.03);
  if (envRT) envRT.dispose();
  envRT = nextRT;
  scene.environment = envRT.texture;
  mat.dispose();
}

// Build procedural world & fighter jet systems
const sky = createSky();
scene.add(sky.dome, sky.cloudLayer);

const terrain = createTerrain();
scene.add(terrain.group);

const water = createWater(terrain.heightTexture);
scene.add(water.mesh);

const jet = createEurofighterJet();
scene.add(jet.group);

const effects = createEffects();
scene.add(effects.group);

const post = createPostPipeline(renderer, scene, camera);

let lightIdx = 0;
function applyLighting() {
  const L = LIGHTING[lightIdx];
  sunLight.position.copy(L.sunDir).multiplyScalar(12000);
  sunLight.color.copy(L.sunColor);
  sunLight.intensity = L.sunInt;
  hemiLight.intensity = L.hemiInt;
  scene.fog = new THREE.FogExp2(L.fog.getHex(), 0.00009);
  scene.background = L.fog.clone();
  renderer.toneMappingExposure = L.exposure;
  bakeEnvironment(L.fog, L.sky, L.sunColor, L.sunDir);
}
applyLighting();

addEventListener('resize', () => {
  camera.aspect = innerWidth / innerHeight;
  camera.updateProjectionMatrix();
  renderer.setSize(innerWidth, innerHeight);
  post.setSize(innerWidth, innerHeight);
});

// Controls & camera interaction
const keys = new Set<string>();
let camMode = 0;
let orbitYaw = 0.55;
let orbitPitch = 0.2;
let orbitDist = 24;
let dragging = false;
let lastMouseX = 0;
let lastMouseY = 0;
let showHelp = true;
const flybyOrigin = new THREE.Vector3();

renderer.domElement.addEventListener('pointerdown', (e) => {
  dragging = true;
  lastMouseX = e.clientX;
  lastMouseY = e.clientY;
});
addEventListener('pointerup', () => (dragging = false));
addEventListener('pointermove', (e) => {
  if (!dragging) return;
  const dx = e.clientX - lastMouseX;
  const dy = e.clientY - lastMouseY;
  lastMouseX = e.clientX;
  lastMouseY = e.clientY;
  orbitYaw -= dx * 0.007;
  orbitPitch = THREE.MathUtils.clamp(orbitPitch + dy * 0.006, -1.25, 1.35);
  if (camMode !== 2) camMode = 2; // switch to Orbit automatically when dragging
});
renderer.domElement.addEventListener('wheel', (e) => {
  orbitDist = THREE.MathUtils.clamp(orbitDist + e.deltaY * 0.025, 9, 85);
}, { passive: true });

let state: State = createState(1000, 180);
const prevPos = state.pos.clone();
const prevQuat = state.quat.clone();

function respawn(air: boolean) {
  state = createState(air ? 1000 : 2, air ? 185 : 0);
  if (air) {
    state.pos.set(0, 760, 600); // Scenic coastal approach toward runway peninsula & ocean bay
  }
  prevPos.copy(state.pos);
  prevQuat.copy(state.quat);
  effects.reset();
  if (camMode === 4) {
    flybyOrigin.copy(state.pos).add(new THREE.Vector3(75, -18, -360));
  }
}

addEventListener('keydown', (e) => {
  if (['Space', 'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight'].includes(e.code)) e.preventDefault();
  keys.add(e.code);
  if (e.repeat) return;
  if (e.code === 'KeyR') respawn(false);
  if (e.code === 'KeyT') respawn(true);
  if (e.code === 'KeyG' && state.pos.y > 3) state.gear = !state.gear;
  if (e.code === 'KeyC') {
    camMode = (camMode + 1) % CAMERA_MODES.length;
    if (camMode === 4) {
      const fwd = new THREE.Vector3(0, 0, -1).applyQuaternion(state.quat);
      const side = new THREE.Vector3(1, 0, 0).applyQuaternion(state.quat);
      flybyOrigin.copy(state.pos).addScaledVector(fwd, 380).addScaledVector(side, 55).add(new THREE.Vector3(0, -12, 0));
    }
  }
  if (e.code === 'KeyL') {
    lightIdx = (lightIdx + 1) % LIGHTING.length;
    applyLighting();
  }
  if (e.code === 'KeyH') showHelp = !showHelp;
});
addEventListener('keyup', (e) => keys.delete(e.code));
addEventListener('blur', () => keys.clear());

const axis = (pos: string, neg: string) => Number(keys.has(pos)) - Number(keys.has(neg));
const input: Input = { pitch: 0, roll: 0, yaw: 0, override: false };
const hud = document.getElementById('hud') as HTMLDivElement;

const camPosSmooth = new THREE.Vector3(0, 770, 635);
const camLookSmooth = new THREE.Vector3(0, 760, 560);
const jetPosInterp = new THREE.Vector3();
const jetQuatInterp = new THREE.Quaternion();
const fwdVec = new THREE.Vector3();
const upVec = new THREE.Vector3();
const desiredCamPos = new THREE.Vector3();
const desiredLook = new THREE.Vector3();
const nzL = new THREE.Vector3();
const nzR = new THREE.Vector3();
const wTipL = new THREE.Vector3();
const wTipR = new THREE.Vector3();
const cTipL = new THREE.Vector3();
const cTipR = new THREE.Vector3();

let last = performance.now();
let acc = 0;
let elapsed = 0;

respawn(true);
// Start camera cleanly right behind the jet
camPosSmooth.set(state.pos.x + 12, state.pos.y + 6.5, state.pos.z + 25);
camLookSmooth.copy(state.pos);

renderer.setAnimationLoop((now: number) => {
  const frame = Math.min(0.08, Math.max(0.001, (now - last) / 1000));
  last = now;
  acc += frame;
  elapsed += frame;

  input.pitch = axis('KeyS', 'KeyW') || axis('ArrowDown', 'ArrowUp');
  input.roll = axis('KeyD', 'KeyA') || axis('ArrowRight', 'ArrowLeft');
  input.yaw = axis('KeyE', 'KeyQ');
  input.override = keys.has('KeyO');

  while (acc >= DT) {
    const down = keys.has('ControlLeft') || keys.has('KeyZ');
    state.throttle = THREE.MathUtils.clamp(
      state.throttle + (Number(keys.has('ShiftLeft')) - Number(down)) * 0.55 * DT,
      0,
      1,
    );
    prevPos.copy(state.pos);
    prevQuat.copy(state.quat);
    step(state, input);

    // Also detect ocean or mountain terrain collision cleanly without altering aero.ts
    const groundY = Math.max(SEA_LEVEL, terrain.sampleHeight(state.pos.x, state.pos.z));
    if (!state.crashed && state.pos.y < groundY + 1.8 && Math.abs(state.pos.x) > 120) {
      state.crashed = true;
      state.pos.y = groundY + 1.8;
    }
    acc -= DT;
  }

  const alpha = acc / DT;
  jetPosInterp.lerpVectors(prevPos, state.pos, alpha);
  jetQuatInterp.slerpQuaternions(prevQuat, state.quat, alpha);

  jet.group.position.copy(jetPosInterp);
  jet.group.quaternion.copy(jetQuatInterp);
  jet.update(
    elapsed,
    state.throttle,
    state.fuel,
    state.alpha,
    state.g,
    input.pitch,
    input.roll,
    input.yaw,
    state.gear,
    state.mach,
  );
  jet.group.updateMatrixWorld(true);

  const L = LIGHTING[lightIdx];
  const speed = state.vel.length();
  const ab = state.throttle > 0.9 && state.fuel > 0;
  const speedNorm = THREE.MathUtils.clamp(speed / 360, 0, 1);

  // Camera modes
  fwdVec.set(0, 0, -1).applyQuaternion(jetQuatInterp);
  upVec.set(0, 1, 0).applyQuaternion(jetQuatInterp);
  const modeName = CAMERA_MODES[camMode];

  if (modeName === 'CHASE' || modeName === 'CLOSE') {
    const dist = modeName === 'CHASE' ? 23.5 + speedNorm * 6.5 : 13.5;
    const height = modeName === 'CHASE' ? 5.6 : 2.9;
    desiredCamPos
      .copy(jetPosInterp)
      .addScaledVector(fwdVec, -dist)
      .addScaledVector(upVec, height)
      .add(new THREE.Vector3(0, 0.8, 0));
    desiredLook.copy(jetPosInterp).addScaledVector(fwdVec, 24);
    const lerp = 1 - Math.exp(-frame * 7.5);
    camPosSmooth.lerp(desiredCamPos, lerp);
    camLookSmooth.lerp(desiredLook, 1 - Math.exp(-frame * 11.0));
    // Subtle buffet shake under afterburner or high-G pull
    const shake = (ab ? 0.09 : 0.015) + Math.max(0, Math.abs(state.g) - 4.5) * 0.035;
    camera.position.copy(camPosSmooth).add(
      new THREE.Vector3((Math.random() - 0.5) * shake, (Math.random() - 0.5) * shake, (Math.random() - 0.5) * shake),
    );
    camera.up.lerp(upVec.clone().lerp(new THREE.Vector3(0, 1, 0), 0.72), 1 - Math.exp(-frame * 4.5)).normalize();
    camera.lookAt(camLookSmooth);
    const targetFov = (modeName === 'CHASE' ? 62 : 56) + speedNorm * 14 + (ab ? 4 : 0);
    camera.fov = THREE.MathUtils.lerp(camera.fov, targetFov, 1 - Math.exp(-frame * 4.0));
    camera.updateProjectionMatrix();
  } else if (modeName === 'ORBIT') {
    if (!dragging) orbitYaw += frame * 0.0;
    const ox = Math.sin(orbitYaw) * Math.cos(orbitPitch) * orbitDist;
    const oy = Math.sin(orbitPitch) * orbitDist;
    const oz = Math.cos(orbitYaw) * Math.cos(orbitPitch) * orbitDist;
    camera.position.set(jetPosInterp.x + ox, jetPosInterp.y + oy, jetPosInterp.z + oz);
    camera.up.set(0, 1, 0);
    camera.lookAt(jetPosInterp);
    camera.fov = THREE.MathUtils.lerp(camera.fov, 50, 1 - Math.exp(-frame * 5));
    camera.updateProjectionMatrix();
  } else if (modeName === 'COCKPIT') {
    desiredCamPos
      .copy(jetPosInterp)
      .addScaledVector(fwdVec, 3.65)
      .addScaledVector(upVec, 1.18);
    camera.position.copy(desiredCamPos);
    camera.up.copy(upVec);
    desiredLook.copy(desiredCamPos).addScaledVector(fwdVec, 200);
    camera.lookAt(desiredLook);
    camera.fov = THREE.MathUtils.lerp(camera.fov, 72, 1 - Math.exp(-frame * 5));
    camera.updateProjectionMatrix();
  } else {
    // FLYBY
    if (flybyOrigin.distanceTo(jetPosInterp) > 1200) {
      flybyOrigin.copy(jetPosInterp).addScaledVector(fwdVec, 420).add(new THREE.Vector3(65, -10, 0));
    }
    camera.position.copy(flybyOrigin);
    camera.up.set(0, 1, 0);
    camera.lookAt(jetPosInterp);
    const d = Math.max(20, flybyOrigin.distanceTo(jetPosInterp));
    camera.fov = THREE.MathUtils.clamp(38 + (180 / d) * 20, 32, 65);
    camera.updateProjectionMatrix();
  }

  // Keep camera above terrain & water
  const camFloor = Math.max(SEA_LEVEL + 2.5, terrain.sampleHeight(camera.position.x, camera.position.z) + 2.5);
  if (camera.position.y < camFloor) camera.position.y = camFloor;

  // Update world, ocean, sky & particle/vapor/smoke effects
  sky.update(elapsed, L.sunDir, L.fog, L.sky, camera.position);
  terrain.update(elapsed, L.sunDir, L.fog);
  water.update(elapsed, L.sunDir, L.fog, L.sky, jetPosInterp, speed);

  jet.leftNozzleWorld(nzL);
  jet.rightNozzleWorld(nzR);
  jet.wingtipLWorld(wTipL);
  jet.wingtipRWorld(wTipR);
  jet.canardLWorld(cTipL);
  jet.canardRWorld(cTipR);

  effects.update(
    frame,
    elapsed,
    jetPosInterp,
    state.vel,
    jetQuatInterp,
    camera.position,
    nzL,
    nzR,
    wTipL,
    wTipR,
    cTipL,
    cTipR,
    state.throttle,
    state.fuel,
    state.g,
    state.alpha,
    state.crashed,
    state.gear,
    L.sunColor,
  );

  // Post-processing: Bloom + Volumetric God-Rays + Motion Blur + Color Grading
  post.update(elapsed, camera, L.sunDir, L.sunColor, speedNorm, state.rates.length(), state.g, state.mach);
  post.composer.render();

  const lines = [
    `SPD  ${(speed * KT).toFixed(0).padStart(3, ' ')} kt   M ${state.mach.toFixed(2)}`,
    `ALT  ${state.pos.y.toFixed(0).padStart(4, ' ')} m    HDG ${(((-Math.atan2(fwdVec.x, -fwdVec.z) * 180) / Math.PI + 360) % 360).toFixed(0).padStart(3, '0')}°`,
    `AOA  ${state.alpha.toFixed(1).padStart(4, ' ')}°   G ${state.g.toFixed(1)}`,
    `THR  ${(state.throttle * 100).toFixed(0).padStart(3, ' ')}%${ab ? ' AB' : '   '}  FUEL ${state.fuel.toFixed(0)} kg`,
    `GEAR ${state.gear ? 'DOWN' : 'UP  '}   CAM ${modeName}   SKY ${L.name}`,
  ];
  if (state.crashed) {
    lines.push('', 'IMPACT — [R] Runway  [T] Airborne');
  } else if (showHelp) {
    lines.push(
      '',
      'W/S pitch · A/D roll · Q/E yaw · Shift/Z throttle · G gear · O override',
      'C camera · Drag/Scroll orbit · L lighting · R/T respawn · H toggle help',
    );
  }
  hud.textContent = lines.join('\n');
});
