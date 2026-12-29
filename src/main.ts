import * as THREE from 'three';
import { createState, step, DT, KT, DEG, TUNE, State, Input } from './aero';
import { HOME_BASE, MISSIONS, type MissionDef } from './missions';
import { createTerrain, type TerrainData } from './terrain';
import { createWater, type WaterSystem } from './water';
import { createSky } from './sky';
import { createCanyonFighterJet } from './jet';
import { createEffects } from './effects';
import { createPostPipeline } from './post';
import { createCombat, type CombatSystem } from './combat';
import { TacticalMapRenderer } from './tacticalMap';

const CAMERA_MODES = ['CHASE', 'CLOSE', 'ORBIT', 'COCKPIT', 'FLYBY'] as const;

const renderer = new THREE.WebGLRenderer({ antialias: false, powerPreference: 'high-performance' });
renderer.domElement.id = 'gl';
renderer.domElement.tabIndex = 0;
const coarsePointer = matchMedia('(pointer: coarse)').matches;
renderer.setPixelRatio(Math.min(devicePixelRatio, coarsePointer ? 1.25 : 1.75));
renderer.setSize(innerWidth, innerHeight);
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.outputColorSpace = THREE.SRGBColorSpace;
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFShadowMap;
document.body.prepend(renderer.domElement);

const scene = new THREE.Scene();
const camera = new THREE.PerspectiveCamera(64, innerWidth / innerHeight, 0.4, 38000);

const sunLight = new THREE.DirectionalLight(0xffbd75, 2.8);
sunLight.castShadow = true;
sunLight.shadow.mapSize.set(4096, 4096);
sunLight.shadow.camera.left = -5000;
sunLight.shadow.camera.right = 5000;
sunLight.shadow.camera.top = 5000;
sunLight.shadow.camera.bottom = -5000;
sunLight.shadow.camera.near = 0.1;
sunLight.shadow.camera.far = 22000;
sunLight.shadow.camera.updateProjectionMatrix();
sunLight.shadow.bias = -0.00008;
sunLight.shadow.normalBias = 1.5;
const hemiLight = new THREE.HemisphereLight(0x88b4ff, 0x443528, 1.05);
scene.add(sunLight, sunLight.target, hemiLight);

function configureShadowMeshes(root: THREE.Object3D) {
  root.traverse((object) => {
    if (!(object instanceof THREE.Mesh)) return;
    const materials = Array.isArray(object.material) ? object.material : [object.material];
    object.castShadow = materials.some(
      (material) =>
        (material instanceof THREE.MeshStandardMaterial || material instanceof THREE.MeshPhysicalMaterial) &&
        !material.transparent &&
        material.opacity >= 1,
    );
    object.receiveShadow =
      object.material instanceof THREE.ShaderMaterial ||
      materials.some(
        (material) =>
          material instanceof THREE.MeshStandardMaterial || material instanceof THREE.MeshPhysicalMaterial,
      );
  });
}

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
        vec3 c = d.y > 0.0 ? mix(uFog, uSky, pow(d.y, 0.55)) : mix(uFog * 0.6, vec3(0.05,0.08,0.12), clamp(-d.y*3.0,0.0,1.0));
        c += uSun * (pow(max(dot(d, uDir), 0.0), 12.0) * 1.1 + smoothstep(0.996, 0.999, dot(d, uDir)) * 3.5);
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

const sky = createSky();
scene.add(sky.dome, sky.cloudLayer);

const jet = createCanyonFighterJet();
configureShadowMeshes(jet.group);
scene.add(jet.group);

const effects = createEffects();
scene.add(effects.group);

const post = createPostPipeline(renderer, scene, camera);

// UI elements
const hud = document.getElementById('hud') as HTMLDivElement;
const objBox = document.getElementById('objbox') as HTMLDivElement;
const warnEl = document.getElementById('warn') as HTMLDivElement;
const briefEl = document.getElementById('brief') as HTMLDivElement;
const radarTag = document.getElementById('radarTag') as HTMLSpanElement;
const radarCanvas = document.getElementById('radar') as HTMLCanvasElement;
const btnMissile = document.getElementById('btnMissile') as HTMLButtonElement;
const reticleEl = document.getElementById('reticle') as HTMLDivElement;
const retHp = reticleEl.querySelector('.hp > div') as HTMLDivElement;
const retLbl = reticleEl.querySelector('.lbl') as HTMLDivElement;
const outcomeEl = document.getElementById('outcome') as HTMLDivElement;
const outcomeTitle = outcomeEl.querySelector('h2') as HTMLHeadingElement;
const outcomeBody = outcomeEl.querySelector('p') as HTMLParagraphElement;
const btnRetry = document.getElementById('btnRetry') as HTMLButtonElement;
const btnNext = document.getElementById('btnNext') as HTMLButtonElement;

const tacticalMap = new TacticalMapRenderer(radarCanvas);

let missionIdx = 0;
let activeMission: MissionDef = MISSIONS[0];
let missionCaptured = false;
let missionReturned = false;
let terrain: TerrainData | null = null;
let water: WaterSystem | null = null;
let combat: CombatSystem | null = null;
let state: State = createState(260, 200);
const prevPos = state.pos.clone();
const prevQuat = state.quat.clone();
const camPosSmooth = new THREE.Vector3();
const camLookSmooth = new THREE.Vector3();
const flybyOrigin = new THREE.Vector3();
let cameraShake = 0;

function isOnHomeRunway(x: number, z: number): boolean {
  const heading = HOME_BASE.headingDeg * DEG;
  const dx = x - HOME_BASE.x;
  const dz = z - HOME_BASE.z;
  const along = -dx * Math.sin(heading) - dz * Math.cos(heading);
  const across = dx * Math.cos(heading) - dz * Math.sin(heading);
  return Math.abs(along) <= HOME_BASE.runwayLength * 0.55 && Math.abs(across) <= HOME_BASE.runwayWidth * 0.65;
}

function loadMission(idx: number) {
  missionIdx = ((idx % MISSIONS.length) + MISSIONS.length) % MISSIONS.length;
  activeMission = MISSIONS[missionIdx];
  camMode = 0;
  // Dispose old theater objects cleanly
  if (terrain) {
    scene.remove(terrain.group);
    terrain.dispose();
  }
  if (water) {
    scene.remove(water.mesh);
    water.dispose();
  }
  if (combat) {
    scene.remove(combat.group);
    combat.dispose();
  }

  const th = activeMission.theme;
  const fogCol = new THREE.Color(th.fogColor);
  const skyCol = new THREE.Color(th.skyColor);
  const sunCol = new THREE.Color(th.sunColor);

  sunLight.position.copy(th.sunDir).multiplyScalar(12000);
  sunLight.color.copy(sunCol);
  sunLight.intensity = th.sunInt;
  hemiLight.intensity = th.hemiInt;
  scene.fog = new THREE.FogExp2(fogCol.getHex(), th.fogDensity);
  scene.background = fogCol.clone();
  renderer.toneMappingExposure = th.exposure;
  bakeEnvironment(fogCol, skyCol, sunCol, th.sunDir);

  terrain = createTerrain(activeMission);
  configureShadowMeshes(terrain.group);
  scene.add(terrain.group);

  water = createWater(terrain.heightTexture, activeMission);
  scene.add(water.mesh);

  combat = createCombat(activeMission, terrain.sampleHeight, effects);
  configureShadowMeshes(combat.group);
  scene.add(combat.group);

  tacticalMap.bakeBase(activeMission, terrain.heightMap, terrain.footprints);
  radarTag.textContent = `${activeMission.theater} · ${activeMission.missionName.toUpperCase()}`;
  briefEl.innerHTML = '<b>W/S</b> PITCH · <b>A/D</b> ROLL · <b>Q/E</b> YAW · <b>X</b> MISSILE · <b>C</b> CAMERA · <b>R</b> REPLAY';
  outcomeEl.style.display = 'none';
  btnNext.disabled = true;
  btnRetry.textContent = 'RELAUNCH [R]';
  missionCaptured = false;
  missionReturned = false;

  const spawn = activeMission.spawn;
  const spawnY = Math.max(spawn.y, terrain.sampleHeight(spawn.x, spawn.z) + 150);
  jet.rearmMissiles();
  state = createState(spawnY, spawn.speed);
  state.pos.set(spawn.x, spawnY, spawn.z);
  state.gear = spawn.gear;
  state.landed = false;
  state.quat.setFromEuler(new THREE.Euler(0, spawn.headingDeg * DEG, 0, 'YXZ'));
  state.vel.set(0, 0, -spawn.speed).applyQuaternion(state.quat);
  prevPos.copy(state.pos);
  prevQuat.copy(state.quat);
  effects.reset();

  const fwd = new THREE.Vector3(0, 0, -1).applyQuaternion(state.quat);
  camPosSmooth.copy(state.pos).addScaledVector(fwd, -26).add(new THREE.Vector3(0, 7, 0));
  camLookSmooth.copy(state.pos).addScaledVector(fwd, 30);
}

btnRetry.addEventListener('click', () => loadMission(missionIdx));
btnMissile.addEventListener('click', () => launchMissile());
btnNext.addEventListener('click', () => {
  if (missionReturned) loadMission(missionIdx + 1);
});

addEventListener('resize', () => {
  camera.aspect = innerWidth / innerHeight;
  camera.updateProjectionMatrix();
  const phoneLike = innerWidth < 640 || matchMedia('(pointer: coarse)').matches;
  renderer.setPixelRatio(Math.min(devicePixelRatio, phoneLike ? 1.25 : 1.75));
  renderer.setSize(innerWidth, innerHeight);
  post.setSize(innerWidth, innerHeight);
});

const keys = new Set<string>();
let camMode = 0;
let orbitYaw = 0.55;
let orbitPitch = 0.2;
let orbitDist = 24;
let dragging = false;
let lastMouseX = 0;
let lastMouseY = 0;

function launchMissile() {
  if (!combat || state.crashed || !combat.canFireMissile()) return;
  const missile = jet.takeMissileStore();
  if (!missile) return;
  fwdVec.set(0, 0, -1).applyQuaternion(jetQuatInterp);
  if (!combat.fireMissile(missile, fwdVec, state.vel)) return;
  effects.missileLaunch(missile.position, fwdVec);
  cameraShake = Math.max(cameraShake, 0.16);
}

renderer.domElement.addEventListener('pointerdown', (e) => {
  renderer.domElement.focus();
  effects.startFlightAudio();
  dragging = true;
  lastMouseX = e.clientX;
  lastMouseY = e.clientY;
});
addEventListener('pointerup', () => (dragging = false));
addEventListener('pointermove', (e) => {
  if (!dragging) return;
  orbitYaw -= (e.clientX - lastMouseX) * 0.007;
  orbitPitch = THREE.MathUtils.clamp(orbitPitch + (e.clientY - lastMouseY) * 0.006, -1.25, 1.35);
  lastMouseX = e.clientX;
  lastMouseY = e.clientY;
  if (camMode !== 2) camMode = 2;
});
renderer.domElement.addEventListener('wheel', (e) => {
  orbitDist = THREE.MathUtils.clamp(orbitDist + e.deltaY * 0.025, 9, 85);
}, { passive: true });

addEventListener('keydown', (e) => {
  if (['Space', 'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'Tab'].includes(e.code)) e.preventDefault();
  effects.startFlightAudio();
  keys.add(e.code);
  if (e.repeat) return;
  if ((e.code === 'ShiftLeft' || e.code === 'ShiftRight') && state.landed) {
    state.throttle = Math.max(state.throttle, 0.9);
  }
  if (e.code === 'KeyR') loadMission(missionIdx);
  if (e.code === 'KeyG' && state.pos.y > 3) state.gear = !state.gear;
  if (e.code === 'KeyF' && combat && !state.crashed) {
    const tail = new THREE.Vector3(0, -0.5, 4).applyQuaternion(state.quat).add(state.pos);
    combat.deployFlare(tail, state.vel);
  }
  if (e.code === 'KeyX' || e.code === 'Enter') launchMissile();
  if (e.code === 'KeyC') {
    camMode = (camMode + 1) % CAMERA_MODES.length;
    if (camMode === 4) {
      const fwd = new THREE.Vector3(0, 0, -1).applyQuaternion(state.quat);
      const side = new THREE.Vector3(1, 0, 0).applyQuaternion(state.quat);
      flybyOrigin.copy(state.pos).addScaledVector(fwd, 380).addScaledVector(side, 55).add(new THREE.Vector3(0, -12, 0));
    }
  }
});
addEventListener('keyup', (e) => keys.delete(e.code));
addEventListener('blur', () => keys.clear());

const axis = (pos: string, neg: string) => Number(keys.has(pos)) - Number(keys.has(neg));
const input: Input = { pitch: 0, roll: 0, yaw: 0, override: false };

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
let qualitySampleTime = 0;
let qualityFrameCount = 0;

// Start in the canyon flight scene.
loadMission(0);

renderer.setAnimationLoop((now: number) => {
  const frame = Math.min(0.08, Math.max(0.001, (now - last) / 1000));
  last = now;
  acc += frame;
  elapsed += frame;
  qualitySampleTime += frame;
  qualityFrameCount++;
  if (qualitySampleTime >= 2.5) {
    const fps = qualityFrameCount / qualitySampleTime;
    qualitySampleTime = 0;
    qualityFrameCount = 0;
    if (fps < 45) {
      const nextRatio = Math.max(1, renderer.getPixelRatio() - 0.25);
      if (nextRatio < renderer.getPixelRatio()) {
        renderer.setPixelRatio(nextRatio);
        renderer.setSize(innerWidth, innerHeight, false);
        post.setSize(innerWidth, innerHeight);
        if (nextRatio <= 1.25) {
          sunLight.shadow.mapSize.set(1024, 1024);
          sunLight.shadow.map?.dispose();
          sunLight.shadow.map = null;
          sunLight.shadow.updateMatrices(sunLight);
        }
      }
    }
  }

  input.pitch = axis('KeyS', 'KeyW') || axis('ArrowDown', 'ArrowUp');
  input.roll = axis('KeyD', 'KeyA') || axis('ArrowRight', 'ArrowLeft');
  input.yaw = axis('KeyE', 'KeyQ');
  input.override = keys.has('KeyO');

  while (acc >= DT) {
    const down = keys.has('ControlLeft') || keys.has('KeyZ');
    state.throttle = THREE.MathUtils.clamp(
      state.throttle +
        (Number(keys.has('ShiftLeft') || keys.has('ShiftRight')) -
          Number(down || keys.has('ControlRight'))) *
          0.55 *
          DT,
      0,
      1,
    );
    if (state.landed && state.throttle > 0.2) state.landed = false;
    prevPos.copy(state.pos);
    prevQuat.copy(state.quat);
    step(state, input);

    if (terrain) {
      const groundY = Math.max(activeMission.seaLevel, terrain.sampleHeight(state.pos.x, state.pos.z));
      if (!state.crashed && state.pos.y < groundY + 1.8) {
        const speed = state.vel.length();
        const runwayForward = new THREE.Vector3(0, 0, -1).applyAxisAngle(
          new THREE.Vector3(0, 1, 0),
          HOME_BASE.headingDeg * DEG,
        );
        const aircraftForward = new THREE.Vector3(0, 0, -1).applyQuaternion(state.quat);
        const safeLanding =
          isOnHomeRunway(state.pos.x, state.pos.z) &&
          state.gear &&
          speed < 125 &&
          state.vel.y > -18 &&
          aircraftForward.dot(runwayForward) > 0.94;
        if (safeLanding) {
          state.pos.y = groundY + 1.8;
          state.vel.y = Math.max(0, state.vel.y);
          const horizontalSpeed = Math.hypot(state.vel.x, state.vel.z);
          const deceleration = state.throttle > 0.12 ? 0.4 : 7;
          if (horizontalSpeed > 0) {
            const nextSpeed = Math.max(0, horizontalSpeed - deceleration * DT);
            state.vel.x *= nextSpeed / horizontalSpeed;
            state.vel.z *= nextSpeed / horizontalSpeed;
          }
          if (horizontalSpeed < 1.6 && state.throttle < 0.12) {
            state.vel.set(0, 0, 0);
            state.landed = true;
            state.throttle = 0;
            state.thrust = 0;
            state.mach = 0;
            state.fuel = TUNE.fuel;
            combat?.rearm();
            jet.rearmMissiles();
            if (missionCaptured) missionReturned = true;
          }
        } else {
          state.crashed = true;
          state.pos.y = groundY + 1.8;
        }
      }
    }
    acc -= DT;
  }

  const alpha = acc / DT;
  jetPosInterp.lerpVectors(prevPos, state.pos, alpha);
  jetQuatInterp.slerpQuaternions(prevQuat, state.quat, alpha);

  // Continuous cannon fire while Space held
  if (keys.has('Space') && combat && !state.crashed) {
    const fwd = new THREE.Vector3(0, 0, -1).applyQuaternion(jetQuatInterp);
    const muzzle = jetPosInterp.clone().addScaledVector(fwd, 9.2);
    combat.fireGun(muzzle, fwd);
  }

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

  const th = activeMission.theme;
  sunLight.target.position.copy(jetPosInterp);
  sunLight.position.copy(jetPosInterp).addScaledVector(th.sunDir, 12000);
  sunLight.target.updateMatrixWorld();
  sunLight.updateMatrixWorld();
  const fogCol = new THREE.Color(th.fogColor);
  const skyCol = new THREE.Color(th.skyColor);
  const sunCol = new THREE.Color(th.sunColor);
  const speed = state.vel.length();
  const ab = state.throttle > 0.9 && state.fuel > 0;
  const speedNorm = THREE.MathUtils.clamp(speed / 360, 0, 1);

  fwdVec.set(0, 0, -1).applyQuaternion(jetQuatInterp);
  upVec.set(0, 1, 0).applyQuaternion(jetQuatInterp);
  const modeName = CAMERA_MODES[camMode];

  if (modeName === 'CHASE' || modeName === 'CLOSE') {
    const dist = modeName === 'CHASE' ? 10.5 + speedNorm * 1.2 : 7.5;
    const height = modeName === 'CHASE' ? 3.2 : 1.8;
    desiredCamPos
      .copy(jetPosInterp)
      .addScaledVector(fwdVec, -dist)
      .addScaledVector(upVec, height)
      .add(new THREE.Vector3(0, 0.8, 0));
    desiredLook.copy(jetPosInterp).addScaledVector(fwdVec, modeName === 'CHASE' ? 7 : 5);
    camPosSmooth.lerp(desiredCamPos, 1 - Math.exp(-frame * 7.5));
    camLookSmooth.lerp(desiredLook, 1 - Math.exp(-frame * 11.0));
    const shake = (ab ? 0.08 : 0.015) + Math.max(0, Math.abs(state.g) - 4.5) * 0.03;
    const rollHeld = THREE.MathUtils.clamp(input.roll * 0.012, -0.012, 0.012);
    const windNoise = Math.sin(elapsed * 1.7) * 0.02 + Math.sin(elapsed * 2.9 + 1.1) * 0.012;
    camera.position.copy(camPosSmooth).add(
      new THREE.Vector3((Math.random() - 0.5) * shake, (Math.random() - 0.5) * shake, (Math.random() - 0.5) * shake),
    );
    camera.up.lerp(upVec.clone().lerp(new THREE.Vector3(0, 1, 0), 0.72), 1 - Math.exp(-frame * 4.5)).normalize();
    camera.lookAt(camLookSmooth);
    camera.fov = THREE.MathUtils.lerp(camera.fov, (modeName === 'CHASE' ? 48 : 42) + speedNorm * 7, 1 - Math.exp(-frame * 4));
    camera.updateProjectionMatrix();
    camera.rotateZ(THREE.MathUtils.clamp(-state.rates.z * 0.003 + rollHeld + windNoise * speedNorm, -0.018, 0.018));
  } else if (modeName === 'ORBIT') {
    camera.position.set(
      jetPosInterp.x + Math.sin(orbitYaw) * Math.cos(orbitPitch) * orbitDist,
      jetPosInterp.y + Math.sin(orbitPitch) * orbitDist,
      jetPosInterp.z + Math.cos(orbitYaw) * Math.cos(orbitPitch) * orbitDist,
    );
    camera.up.set(0, 1, 0);
    camera.lookAt(jetPosInterp);
    camera.fov = 50;
    camera.updateProjectionMatrix();
  } else if (modeName === 'COCKPIT') {
    desiredCamPos.copy(jetPosInterp).addScaledVector(fwdVec, 3.65).addScaledVector(upVec, 1.18);
    camera.position.copy(desiredCamPos);
    camera.up.copy(upVec);
    camera.lookAt(desiredLook.copy(desiredCamPos).addScaledVector(fwdVec, 200));
    camera.fov = 72;
    camera.updateProjectionMatrix();
  } else {
    if (flybyOrigin.distanceTo(jetPosInterp) > 1200) {
      flybyOrigin.copy(jetPosInterp).addScaledVector(fwdVec, 420).add(new THREE.Vector3(65, -10, 0));
    }
    camera.position.copy(flybyOrigin);
    camera.up.set(0, 1, 0);
    camera.lookAt(jetPosInterp);
    camera.fov = THREE.MathUtils.clamp(38 + (180 / Math.max(20, flybyOrigin.distanceTo(jetPosInterp))) * 20, 32, 65);
    camera.updateProjectionMatrix();
  }

  if (terrain) {
    const camFloor = Math.max(activeMission.seaLevel + 3, terrain.sampleHeight(camera.position.x, camera.position.z) + 3);
    if (camera.position.y < camFloor) camera.position.y = camFloor;
    terrain.update(elapsed, th.sunDir, fogCol);
  }
  sky.update(elapsed, th.sunDir, fogCol, skyCol, camera.position);
  if (water) water.update(elapsed, th.sunDir, fogCol, skyCol, jetPosInterp, speed);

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
    sunCol,
    activeMission.seaLevel,
    activeMission.hasWater,
  );

  // Combat, AI enemy jets, SAM/AAA/Radar/Destroyer & live tactical map
  if (combat && terrain) {
    const snap = combat.update(
      frame,
      elapsed,
      jetPosInterp,
      state.vel,
      jetQuatInterp,
      camera,
      terrain.sampleHeight,
      state.crashed,
    );
    cameraShake = Math.max(cameraShake, snap.cameraShake);
    btnMissile.disabled = !snap.missileReady || state.crashed;
    btnMissile.classList.toggle('ready', snap.missileReady && !state.crashed);
    btnMissile.textContent = snap.missiles <= 0
      ? 'MSL EMPTY'
      : snap.missileReady
        ? `FIRE ${snap.lockedTargetId ?? 'TARGET'} [X]`
        : !snap.lockedTargetId
          ? 'NO TARGET LOCK'
          : `COOLDOWN ${snap.missileCooldown.toFixed(1)}s`;
    const hdgRad = Math.atan2(fwdVec.x, -fwdVec.z);
    tacticalMap.render(
      elapsed,
      activeMission,
      jetPosInterp.x,
      jetPosInterp.z,
      hdgRad,
      combat.defenses,
      combat.enemies,
      combat.wingmen,
      combat.getProjectiles(),
      snap,
    );

    // Update target lock reticle
    if (snap.lockedTargetScreen) {
      const ls = snap.lockedTargetScreen;
      reticleEl.style.display = 'block';
      reticleEl.style.left = `${ls.x}px`;
      reticleEl.style.top = `${ls.y}px`;
      retHp.style.width = `${Math.round(ls.hpPct * 100)}%`;
      retLbl.textContent = `${ls.label} ${(ls.dist / 1000).toFixed(2)}km`;
    } else {
      reticleEl.style.display = 'none';
    }

    // Update RWR / masking banner
    if (snap.outcome === 'DESTROYED') {
      warnEl.className = '';
      warnEl.textContent = '';
    } else if (snap.baseCaptured) {
      warnEl.className = 'mask';
      warnEl.textContent = missionReturned
        ? 'BASE SECURED — SORTIE COMPLETE'
        : 'ENEMY BASE SECURED — RETURN TO HOME BASE';
    } else if (snap.samIncoming) {
      warnEl.className = 'sam';
      warnEl.textContent = 'MISSILE INBOUND — DEPLOY FLARES [F]';
    } else if (snap.lockWarning) {
      warnEl.className = 'lock';
      warnEl.textContent = `RADAR LOCK WARNING — ${activeMission.maskHint}`;
    } else if (snap.masked) {
      warnEl.className = 'mask';
      warnEl.textContent = `MASKED — ${activeMission.maskHint}`;
    } else {
      warnEl.className = '';
      warnEl.textContent = '';
    }

    // Objective panel
    objBox.style.borderColor = th.uiAccent;
    objBox.innerHTML =
      `<div class="title" style="color:${th.uiAccent}"><span>${activeMission.missionName.toUpperCase()}</span><span>${activeMission.threatLevel}</span></div>` +
      activeMission.objectives
        .map((txt, i) => `<div class="item ${snap.objectivesDone[i] ? 'done' : ''}">${snap.objectivesDone[i] ? '✔' : '○'} ${txt}</div>`)
        .join('');

    // Outcome overlay
    missionCaptured = snap.baseCaptured;
    if (snap.outcome === 'DESTROYED') {
      outcomeEl.style.display = 'block';
      outcomeTitle.textContent = 'AIRCRAFT LOST';
      outcomeTitle.style.color = '#ff4b3a';
      outcomeBody.textContent = 'Press R to restart the canyon flight.';
    } else if (snap.baseCaptured) {
      outcomeEl.style.display = missionReturned ? 'block' : 'none';
      outcomeTitle.textContent = 'ENEMY BASE CAPTURED';
      outcomeTitle.style.color = '#5aff9d';
      outcomeBody.textContent = missionReturned
        ? 'Landed and rearmed at home base. Launch the next mission when ready.'
        : 'Return to the blue-lit home runway, lower your gear, and slow down to land.';
      btnNext.disabled = !missionReturned;
      btnNext.textContent = missionReturned ? 'NEXT MISSION' : 'LAND TO CONTINUE';
    } else if (snap.outcome !== 'PLAYING') {
      outcomeEl.style.display = 'block';
      if (snap.outcome === 'VICTORY') {
        outcomeTitle.textContent = 'MISSION ACCOMPLISHED';
        outcomeTitle.style.color = '#5aff9d';
        outcomeBody.textContent = `All hostile targets intercepted in ${activeMission.mapName}.`;
      } else {
        outcomeTitle.textContent = 'AIRCRAFT LOST';
        outcomeTitle.style.color = '#ff4b3a';
        outcomeBody.textContent = `Press R to retry ${activeMission.missionName}.`;
      }
    }

    // Telemetry HUD
    const hdgDeg = ((hdgRad * 180) / Math.PI + 360) % 360;
    hud.textContent = [
      `SPD ${(speed * KT).toFixed(0)} KT  ·  ALT ${state.pos.y.toFixed(0)} M`,
      `HDG ${hdgDeg.toFixed(0).padStart(3, '0')}°  ·  ${modeName}`,
      `MISSILES ${snap.missiles}  ·  ${snap.missileReady ? 'READY' : 'LOCK'}  ·  WINGMAN ${snap.wingmenAlive}`,
    ].join('\n');
  }

  if (cameraShake > 0) {
    camera.position.x += Math.sin(elapsed * 63) * cameraShake;
    camera.position.y += Math.sin(elapsed * 79 + 1.4) * cameraShake * 0.62;
    cameraShake = Math.max(0, cameraShake - frame * 2.4);
  }
  post.update(elapsed, camera, th.sunDir, sunCol, speedNorm, state.rates.length(), state.g, state.mach);
  post.composer.render();
});
