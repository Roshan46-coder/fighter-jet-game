import * as THREE from 'three';
import { HOME_BASE, type DefenseKind, type MissionDef } from './missions';
import { createEnemyJet, createWingmanJet } from './jet';
import { createGlowTexture } from './textures';
import type { EffectsSystem } from './effects';

export interface LiveDefense {
  id: string;
  label: string;
  kind: DefenseKind;
  mesh: THREE.Group;
  ring: THREE.Mesh;
  pos: THREE.Vector3;
  baseZ: number;
  range: number;
  fireInterval: number;
  cooldown: number;
  hp: number;
  alive: boolean;
  patrolZ: number;
  patrolSpeed: number;
  inRange: boolean;
  locking: boolean;
}

export interface LiveEnemy {
  id: string;
  callsign: string;
  mesh: THREE.Group;
  pos: THREE.Vector3;
  vel: THREE.Vector3;
  quat: THREE.Quaternion;
  hp: number;
  maxHp: number;
  speed: number;
  wpIndex: number;
  waypoints: Array<[number, number, number]>;
  alive: boolean;
  attackCooldown: number;
  trail: Array<[number, number]>;
}

export interface LiveWingman {
  id: string;
  mesh: THREE.Group;
  pos: THREE.Vector3;
  vel: THREE.Vector3;
  cooldown: number;
}

interface Projectile {
  mesh: THREE.Object3D;
  pos: THREE.Vector3;
  vel: THREE.Vector3;
  friendly: boolean;
  isMissile: boolean;
  target: THREE.Vector3 | null;
  targetEnemy: LiveEnemy | null;
  targetDefense: LiveDefense | null;
  age: number;
  life: number;
  damage: number;
  alive: boolean;
  playerMissile?: boolean;
  launchDir?: THREE.Vector3;
  releaseAge?: number;
  trailTimer?: number;
  flameOuter?: THREE.Mesh;
  flameCore?: THREE.Mesh;
  exhaustGlow?: THREE.Sprite;
  exhaustLight?: THREE.PointLight;
  stopSound?: () => void;
}

interface Flare {
  sprite: THREE.Sprite;
  pos: THREE.Vector3;
  vel: THREE.Vector3;
  age: number;
  life: number;
  alive: boolean;
}

interface Explosion {
  flash: THREE.Mesh | null;
  flashMaterial: THREE.MeshBasicMaterial | null;
  fireball: THREE.Mesh;
  fireballMaterial: THREE.MeshBasicMaterial;
  smoke: THREE.Mesh | null;
  smokeMaterial: THREE.MeshBasicMaterial | null;
  light: THREE.PointLight | null;
  age: number;
  life: number;
  maxScale: number;
}

export interface CombatSnapshot {
  enemiesAlive: number;
  enemiesTotal: number;
  defensesDestroyed: number;
  defensesTotal: number;
  lockWarning: boolean;
  samIncoming: boolean;
  masked: boolean;
  playerHp: number;
  ammo: number;
  missiles: number;
  missileCooldown: number;
  missileReady: boolean;
  flares: number;
  lockedTargetId: string | null;
  lockedTargetScreen: { x: number; y: number; dist: number; hpPct: number; label: string; isEnemy: boolean } | null;
  objectivesDone: [boolean, boolean, boolean];
  outcome: 'PLAYING' | 'VICTORY' | 'DESTROYED';
  baseCaptureProgress: number;
  baseCaptured: boolean;
  wingmenAlive: number;
  cameraShake: number;
  playerTrail: Array<[number, number]>;
}

export interface CombatSystem {
  group: THREE.Group;
  defenses: LiveDefense[];
  enemies: LiveEnemy[];
  wingmen: LiveWingman[];
  flaresActive: number;
  canFireMissile: () => boolean;
  fireGun: (muzzlePos: THREE.Vector3, dir: THREE.Vector3) => void;
  fireMissile: (missile: THREE.Group, dir: THREE.Vector3, playerVel: THREE.Vector3) => boolean;
  deployFlare: (pos: THREE.Vector3, vel: THREE.Vector3) => void;
  rearm: () => void;
  update: (
    dt: number,
    time: number,
    playerPos: THREE.Vector3,
    playerVel: THREE.Vector3,
    playerQuat: THREE.Quaternion,
    camera: THREE.PerspectiveCamera,
    sampleHeight: (x: number, z: number) => number,
    crashed: boolean,
  ) => CombatSnapshot;
  getProjectiles: () => Array<{ x: number; z: number; friendly: boolean; isMissile: boolean }>;
  dispose: () => void;
}

function buildDefenseMesh(kind: DefenseKind, glowTex: THREE.Texture): THREE.Group {
  const g = new THREE.Group();
  const baseMat = new THREE.MeshStandardMaterial({ color: 0x3b4048, roughness: 0.72, metalness: 0.45 });
  const redMat = new THREE.MeshStandardMaterial({
    color: 0xff3b2f,
    emissive: 0xff2818,
    emissiveIntensity: 1.4,
    toneMapped: false,
  });

  if (kind === 'sam') {
    const pad = new THREE.Mesh(new THREE.CylinderGeometry(20, 24, 5, 10), baseMat);
    pad.position.y = 2.5;
    const launcher = new THREE.Mesh(new THREE.BoxGeometry(11, 8, 16), baseMat);
    launcher.position.set(0, 8, 0);
    launcher.rotation.x = -0.55;
    const beacon = new THREE.Sprite(
      new THREE.SpriteMaterial({ map: glowTex, color: 0xff3322, blending: THREE.AdditiveBlending, transparent: true, depthWrite: false }),
    );
    beacon.position.y = 26;
    beacon.scale.set(28, 28, 1);
    g.add(pad, launcher, beacon);
  } else if (kind === 'aaa' || kind === 'ciws') {
    const pad = new THREE.Mesh(new THREE.CylinderGeometry(14, 17, 6, 8), baseMat);
    pad.position.y = 3;
    const turret = new THREE.Mesh(new THREE.SphereGeometry(8, 10, 8), baseMat);
    turret.position.y = 9;
    const barrel = new THREE.Mesh(new THREE.CylinderGeometry(0.9, 1.3, 18, 6), redMat);
    barrel.position.set(0, 14, -5);
    barrel.rotation.x = 0.75;
    const beacon = new THREE.Sprite(
      new THREE.SpriteMaterial({ map: glowTex, color: 0xff8822, blending: THREE.AdditiveBlending, transparent: true, depthWrite: false }),
    );
    beacon.position.y = 24;
    beacon.scale.set(22, 22, 1);
    g.add(pad, turret, barrel, beacon);
  } else if (kind === 'radar') {
    const plinth = new THREE.Mesh(new THREE.CylinderGeometry(18, 22, 8, 12), baseMat);
    plinth.position.y = 4;
    const dome = new THREE.Mesh(
      new THREE.SphereGeometry(18, 16, 12),
      new THREE.MeshStandardMaterial({ color: 0xdfe4e8, roughness: 0.45, emissive: 0xff7b28, emissiveIntensity: 0.2 }),
    );
    dome.position.y = 18;
    const beacon = new THREE.Sprite(
      new THREE.SpriteMaterial({ map: glowTex, color: 0xffa633, blending: THREE.AdditiveBlending, transparent: true, depthWrite: false }),
    );
    beacon.position.y = 42;
    beacon.scale.set(30, 30, 1);
    g.add(plinth, dome, beacon);
  } else {
    // Hostile patrolling Radar Destroyer
    const hull = new THREE.Mesh(new THREE.BoxGeometry(20, 12, 138), baseMat);
    hull.position.y = 6;
    const bridge = new THREE.Mesh(new THREE.BoxGeometry(14, 18, 28), baseMat);
    bridge.position.set(0, 19, -8);
    const mast = new THREE.Mesh(new THREE.CylinderGeometry(1.2, 2, 22, 8), redMat);
    mast.position.set(0, 34, -8);
    const wake = new THREE.Mesh(
      new THREE.PlaneGeometry(18, 175),
      new THREE.MeshBasicMaterial({ color: 0xaaddff, transparent: true, opacity: 0.35, depthWrite: false }),
    );
    wake.rotation.x = -Math.PI / 2;
    wake.position.set(0, 0.7, 145);
    const beacon = new THREE.Sprite(
      new THREE.SpriteMaterial({ map: glowTex, color: 0xff2828, blending: THREE.AdditiveBlending, transparent: true, depthWrite: false }),
    );
    beacon.position.set(0, 48, -8);
    beacon.scale.set(36, 36, 1);
    g.add(hull, bridge, mast, wake, beacon);
  }

  return g;
}

export function createCombat(
  mission: MissionDef,
  sampleHeight: (x: number, z: number) => number,
  effects: EffectsSystem,
): CombatSystem {
  const group = new THREE.Group();
  const glowTex = createGlowTexture(64);

  // Build ground defenses + glowing 3D radar/SAM range rings
  const defenses: LiveDefense[] = mission.defenses.map((d) => {
    const mesh = buildDefenseMesh(d.kind, glowTex);
    const y = d.yOffset !== undefined ? d.yOffset : Math.max(mission.seaLevel, sampleHeight(d.x, d.z));
    mesh.position.set(d.x, y, d.z);
    group.add(mesh);

    const ringGeo = new THREE.RingGeometry(d.range * 0.985, d.range, 64);
    ringGeo.rotateX(-Math.PI / 2);
    const ringMat = new THREE.MeshBasicMaterial({
      color: d.kind === 'radar' ? 0xffa033 : 0xff3326,
      transparent: true,
      opacity: 0.32,
      side: THREE.DoubleSide,
      depthWrite: false,
    });
    const ring = new THREE.Mesh(ringGeo, ringMat);
    ring.position.set(d.x, Math.max(mission.seaLevel + 8, y + 4), d.z);
    group.add(ring);

    return {
      id: d.id,
      label: d.label,
      kind: d.kind,
      mesh,
      ring,
      pos: new THREE.Vector3(d.x, y + 12, d.z),
      baseZ: d.z,
      range: d.range,
      fireInterval: d.fireInterval,
      cooldown: 1.5 + Math.random() * 1.5,
      hp: d.kind === 'destroyer' ? 140 : 65,
      alive: true,
      patrolZ: d.patrolZ ?? 0,
      patrolSpeed: d.patrolSpeed ?? 0,
      inRange: false,
      locking: false,
    };
  });

  // Fighters patrol the enemy base and engage attackers.
  const patrolCenterY = Math.max(
    mission.seaLevel + 230,
    sampleHeight(mission.enemyBase.x, mission.enemyBase.z) + 320,
  );
  const enemies: LiveEnemy[] = mission.enemies.map((e, i) => {
    const radius = 480 + i * 220;
    const phase = i * Math.PI;
    const waypoints: Array<[number, number, number]> = [];
    for (let point = 0; point < 4; point++) {
      const angle = phase + point * Math.PI / 2;
      const x = mission.enemyBase.x + Math.cos(angle) * radius;
      const z = mission.enemyBase.z + Math.sin(angle) * radius;
      const y = mission.id === 'canyon'
        ? Math.max(mission.seaLevel + 75, sampleHeight(x, z) + 125)
        : patrolCenterY + Math.sin(angle * 2) * 65;
      waypoints.push([
        x,
        y,
        z,
      ]);
    }
    const mesh = createEnemyJet(e.model);
    const [sx, sy, sz] = waypoints[0];
    mesh.position.set(sx, sy, sz);
    group.add(mesh);
    return {
      id: e.id,
      callsign: e.callsign,
      mesh,
      pos: new THREE.Vector3(sx, sy, sz),
      vel: new THREE.Vector3(0, 0, -e.speed),
      quat: new THREE.Quaternion(),
      hp: e.hp,
      maxHp: e.hp,
      speed: e.speed,
      wpIndex: 1,
      waypoints,
      alive: true,
      attackCooldown: 2 + Math.random() * 4,
      trail: [],
    };
  });

  const wingmen: LiveWingman[] = [-1].map((side, i) => {
    const mesh = createWingmanJet();
    group.add(mesh);
    return {
      id: `WING-${i + 1}`,
      mesh,
      pos: new THREE.Vector3(),
      vel: new THREE.Vector3(),
      cooldown: 0.8 + i * 0.45,
    };
  });

  const projectiles: Projectile[] = [];
  const flares: Flare[] = [];
  const explosions: Explosion[] = [];
  const playerTrail: Array<[number, number]> = [];
  let trailTimer = 0;

  let playerHp = 100;
  let ammo = 480;
  let missiles = 6;
  let flareCount = 12;
  let flareCooldown = 0;
  let gunCooldown = 0;
  let missileCooldown = 0;
  let maskedSeconds = 0;
  let baseCaptureProgress = 0;
  let baseCaptured = false;

  const rearm = () => {
    playerHp = 100;
    ammo = 480;
    missiles = 6;
    missileCooldown = 0;
    flareCount = 12;
  };

  const spawnExplosion = (pos: THREE.Vector3, maxScale: number, color = 0xff7722) => {
    const geometry = new THREE.SphereGeometry(1, 16, 12);
    const cinematic = maxScale >= 40;
    const flashMaterial = cinematic ? new THREE.MeshBasicMaterial({
      color: 0xffe6a3,
      transparent: true,
      opacity: 0.95,
      blending: THREE.AdditiveBlending,
      depthWrite: false,
      toneMapped: false,
    }) : null;
    const fireballMaterial = new THREE.MeshBasicMaterial({
      color,
      transparent: true,
      opacity: 0.86,
      blending: THREE.AdditiveBlending,
      depthWrite: false,
      toneMapped: false,
    });
    const smokeMaterial = cinematic ? new THREE.MeshBasicMaterial({
      color: 0x34363a,
      transparent: true,
      opacity: 0.35,
      depthWrite: false,
      toneMapped: false,
    }) : null;
    const flash = flashMaterial ? new THREE.Mesh(geometry, flashMaterial) : null;
    const fireball = new THREE.Mesh(geometry, fireballMaterial);
    const smoke = smokeMaterial ? new THREE.Mesh(geometry, smokeMaterial) : null;
    const light = cinematic ? new THREE.PointLight(0xffa04b, 18, maxScale * 5, 2) : null;
    fireball.position.copy(pos);
    group.add(fireball);
    if (flash) {
      flash.position.copy(pos);
      group.add(flash);
    }
    if (smoke) {
      smoke.position.copy(pos);
      group.add(smoke);
    }
    if (light) {
      light.position.copy(pos);
      group.add(light);
    }
    explosions.push({
      flash,
      flashMaterial,
      fireball,
      fireballMaterial,
      smoke,
      smokeMaterial,
      light,
      age: 0,
      life: cinematic ? 1.65 : 0.85,
      maxScale,
    });
  };

  const retireProjectile = (projectile: Projectile) => {
    projectile.alive = false;
    projectile.stopSound?.();
    group.remove(projectile.mesh);
  };

  const tracerGeo = new THREE.CylinderGeometry(0.45, 0.45, 16, 6);
  tracerGeo.rotateX(Math.PI / 2);
  const missileGeo = new THREE.CylinderGeometry(0.65, 0.9, 10, 8);
  missileGeo.rotateX(Math.PI / 2);
  const outerFlameGeo = new THREE.ConeGeometry(0.14, 1.55, 10);
  outerFlameGeo.rotateX(Math.PI / 2);
  const coreFlameGeo = new THREE.ConeGeometry(0.075, 1.1, 10);
  coreFlameGeo.rotateX(Math.PI / 2);
  const outerFlameMat = new THREE.MeshBasicMaterial({
    color: 0xff5b16,
    transparent: true,
    opacity: 0.82,
    blending: THREE.AdditiveBlending,
    depthWrite: false,
    toneMapped: false,
  });
  const coreFlameMat = new THREE.MeshBasicMaterial({
    color: 0xfff3cf,
    transparent: true,
    opacity: 0.94,
    blending: THREE.AdditiveBlending,
    depthWrite: false,
    toneMapped: false,
  });

  const fireGun = (muzzlePos: THREE.Vector3, dir: THREE.Vector3) => {
    if (ammo <= 0 || gunCooldown > 0) return;
    ammo--;
    gunCooldown = 0.08;
    const mat = new THREE.MeshBasicMaterial({ color: 0xffe066, toneMapped: false });
    const mesh = new THREE.Mesh(tracerGeo, mat);
    mesh.position.copy(muzzlePos);
    mesh.lookAt(muzzlePos.clone().add(dir));
    group.add(mesh);
    projectiles.push({
      mesh,
      pos: muzzlePos.clone(),
      vel: dir.clone().normalize().multiplyScalar(820),
      friendly: true,
      isMissile: false,
      target: null,
      targetEnemy: null,
      targetDefense: null,
      age: 0,
      life: 1.6,
      damage: 16,
      alive: true,
    });
  };

  let bestEnemy: LiveEnemy | null = null;
  let bestDefense: LiveDefense | null = null;

  const canFireMissile = () =>
    missiles > 0 && missileCooldown <= 0 && Boolean(bestEnemy?.alive || bestDefense?.alive);

  const fireMissile = (mesh: THREE.Group, dir: THREE.Vector3, playerVel: THREE.Vector3): boolean => {
    if (!canFireMissile()) return false;
    missiles--;
    missileCooldown = 1.15;
    const launchPos = mesh.position.clone();
    const flameOuter = new THREE.Mesh(outerFlameGeo, outerFlameMat);
    flameOuter.position.z = 1.85;
    flameOuter.visible = false;
    const flameCore = new THREE.Mesh(coreFlameGeo, coreFlameMat);
    flameCore.position.z = 1.72;
    flameCore.visible = false;
    const exhaustGlow = new THREE.Sprite(
      new THREE.SpriteMaterial({
        map: glowTex,
        color: 0xff8a38,
        blending: THREE.AdditiveBlending,
        transparent: true,
        opacity: 0.9,
        depthWrite: false,
        toneMapped: false,
      }),
    );
    exhaustGlow.position.z = 1.88;
    exhaustGlow.scale.set(1.35, 1.35, 1);
    exhaustGlow.visible = false;
    const exhaustLight = new THREE.PointLight(0xff7426, 0, 42, 2);
    exhaustLight.position.z = 1.68;
    mesh.add(flameOuter, flameCore, exhaustGlow, exhaustLight);
    group.add(mesh);
    projectiles.push({
      mesh,
      pos: launchPos.clone(),
      vel: playerVel.clone().addScaledVector(dir.clone().normalize(), 3),
      friendly: true,
      isMissile: true,
      target: null,
      targetEnemy: bestEnemy,
      targetDefense: bestEnemy ? null : bestDefense,
      age: 0,
      life: 9.0,
      damage: 105,
      alive: true,
      playerMissile: true,
      launchDir: dir.clone().normalize(),
      releaseAge: 0,
      trailTimer: 0,
      flameOuter,
      flameCore,
      exhaustGlow,
      exhaustLight,
      stopSound: effects.startMissileSound(),
    });
    return true;
  };

  const deployFlare = (pos: THREE.Vector3, vel: THREE.Vector3) => {
    if (flareCount <= 0 || flareCooldown > 0) return;
    flareCount--;
    flareCooldown = 0.55;
    for (let i = 0; i < 3; i++) {
      const sprite = new THREE.Sprite(
        new THREE.SpriteMaterial({
          map: glowTex,
          color: 0xfff0aa,
          blending: THREE.AdditiveBlending,
          transparent: true,
          depthWrite: false,
        }),
      );
      sprite.scale.set(16, 16, 1);
      sprite.position.copy(pos);
      group.add(sprite);
      flares.push({
        sprite,
        pos: pos.clone(),
        vel: vel.clone().multiplyScalar(0.35).add(new THREE.Vector3((Math.random() - 0.5) * 45, -18 - Math.random() * 14, (Math.random() - 0.5) * 45)),
        age: 0,
        life: 3.4,
        alive: true,
      });
    }
  };

  // Terrain/masking rule per mission (staying low in canyon/sea or behind desert mesa/skyscrapers)
  const isMasked = (playerPos: THREE.Vector3, def: LiveDefense): boolean => {
    if (mission.id === 'canyon' && playerPos.y < 400) return true;
    if (mission.id === 'azure' && playerPos.y < 160) return true;
    if (mission.id === 'dune' && playerPos.x < -1500 && playerPos.y < 290) return true;
    // Also check midpoint terrain line-of-sight blocking
    const mx = (playerPos.x + def.pos.x) * 0.5;
    const mz = (playerPos.z + def.pos.z) * 0.5;
    const midRay = (playerPos.y + def.pos.y) * 0.5;
    return sampleHeight(mx, mz) > midRay + 18;
  };

  const fwd = new THREE.Vector3();
  const toTarget = new THREE.Vector3();
  const ndc = new THREE.Vector3();
  const desiredDir = new THREE.Vector3();
  const lookMat = new THREE.Matrix4();
  const tmpUp = new THREE.Vector3(0, 1, 0);

  const update = (
    dt: number,
    time: number,
    playerPos: THREE.Vector3,
    playerVel: THREE.Vector3,
    playerQuat: THREE.Quaternion,
    camera: THREE.PerspectiveCamera,
    sampleH: (x: number, z: number) => number,
    crashed: boolean,
  ): CombatSnapshot => {
    gunCooldown = Math.max(0, gunCooldown - dt);
    missileCooldown = Math.max(0, missileCooldown - dt);
    flareCooldown = Math.max(0, flareCooldown - dt);

    // Record player flight track for tactical radar map
    trailTimer += dt;
    if (trailTimer > 0.35) {
      trailTimer = 0;
      playerTrail.push([playerPos.x, playerPos.z]);
      if (playerTrail.length > 70) playerTrail.shift();
    }

    // Determine best forward lock-on target (prioritize hostile jets, then defenses)
    fwd.set(0, 0, -1).applyQuaternion(playerQuat);
    bestEnemy = null;
    let bestScore = -1;
    for (const e of enemies) {
      if (!e.alive) continue;
      toTarget.subVectors(e.pos, playerPos);
      const d = toTarget.length();
      if (d > 4800) continue;
      const dot = toTarget.divideScalar(Math.max(1, d)).dot(fwd);
      if (dot > 0.72) {
        const sc = dot * 100 - d * 0.012;
        if (sc > bestScore) {
          bestScore = sc;
          bestEnemy = e;
        }
      }
    }
    bestDefense = null;
    if (!bestEnemy) {
      let bestDScore = -1;
      for (const df of defenses) {
        if (!df.alive) continue;
        toTarget.subVectors(df.pos, playerPos);
        const d = toTarget.length();
        if (d > 3800) continue;
        const dot = toTarget.divideScalar(Math.max(1, d)).dot(fwd);
        if (dot > 0.78) {
          const sc = dot * 100 - d * 0.015;
          if (sc > bestDScore) {
            bestDScore = sc;
            bestDefense = df;
          }
        }
      }
    }

    // Keep enemy fighters on a looping patrol around their base.
    let enemiesAlive = 0;
    for (const e of enemies) {
      if (!e.alive) continue;
      enemiesAlive++;
      const [wx, wy, wz] = e.waypoints[e.wpIndex];
      toTarget.set(wx - e.pos.x, wy - e.pos.y, wz - e.pos.z);
      const d = toTarget.length();
      if (d < 220) e.wpIndex = (e.wpIndex + 1) % e.waypoints.length;
      desiredDir.copy(toTarget).normalize();
      e.vel.lerp(desiredDir.multiplyScalar(e.speed), Math.min(1, dt * 1.45));
      e.pos.addScaledVector(e.vel, dt);

      const floorY = Math.max(mission.seaLevel + 45, sampleH(e.pos.x, e.pos.z) + 55);
      if (e.pos.y < floorY) e.pos.y = floorY;

      e.mesh.position.copy(e.pos);
      lookMat.lookAt(e.pos, e.pos.clone().add(e.vel), tmpUp);
      e.quat.setFromRotationMatrix(lookMat);
      e.mesh.quaternion.slerp(e.quat, Math.min(1, dt * 5));

      if (trailTimer === 0) {
        e.trail.push([e.pos.x, e.pos.z]);
        if (e.trail.length > 48) e.trail.shift();
      }

      e.attackCooldown -= dt;
      const playerDistance = e.pos.distanceTo(playerPos);
      if (!crashed && e.attackCooldown <= 0 && playerDistance > 300 && playerDistance < 1650) {
        const launchPos = e.pos.clone().add(new THREE.Vector3(0, 0, -6).applyQuaternion(e.quat));
        const aim = playerPos.clone().sub(launchPos).normalize();
        const mesh = new THREE.Mesh(
          missileGeo,
          new THREE.MeshBasicMaterial({ color: 0xff3d48, toneMapped: false }),
        );
        mesh.position.copy(launchPos);
        mesh.lookAt(launchPos.clone().add(aim));
        group.add(mesh);
        projectiles.push({
          mesh,
          pos: launchPos,
          vel: aim.multiplyScalar(245),
          friendly: false,
          isMissile: true,
          target: playerPos,
          targetEnemy: null,
          targetDefense: null,
          age: 0,
          life: 7,
          damage: 22,
          alive: true,
        });
        e.attackCooldown = 8 + Math.random() * 3;
      }
    }

    // Keep two friendly jets in formation and let them engage nearby hostiles.
    const homeDistance = Math.hypot(playerPos.x - HOME_BASE.x, playerPos.z - HOME_BASE.z);
    wingmen.forEach((wingman, i) => {
      const offset = new THREE.Vector3((i === 0 ? -1 : 1) * 42, 8, -45).applyQuaternion(playerQuat);
      const formationPos = playerPos.clone().add(offset);
      wingman.pos.lerp(formationPos, Math.min(1, dt * 1.8));
      wingman.vel.copy(playerVel);
      wingman.mesh.position.copy(wingman.pos);
      if (playerVel.lengthSq() > 1) {
        lookMat.lookAt(wingman.pos, wingman.pos.clone().add(playerVel), tmpUp);
        wingman.mesh.quaternion.setFromRotationMatrix(lookMat);
      }

      wingman.cooldown = Math.max(0, wingman.cooldown - dt);
      if (baseCaptured || homeDistance < 220 || wingman.cooldown > 0) return;

      let target: LiveEnemy | LiveDefense | null = null;
      let targetDistance = 1800;
      for (const enemy of enemies) {
        if (!enemy.alive) continue;
        const distance = enemy.pos.distanceTo(wingman.pos);
        if (distance < targetDistance) {
          target = enemy;
          targetDistance = distance;
        }
      }
      for (const defense of defenses) {
        if (!defense.alive) continue;
        const distance = defense.pos.distanceTo(wingman.pos);
        if (distance < targetDistance) {
          target = defense;
          targetDistance = distance;
        }
      }
      if (!target) return;

      const origin = wingman.pos.clone().add(new THREE.Vector3(0, 0, -8).applyQuaternion(wingman.mesh.quaternion));
      const leadTime = targetDistance / 820;
      const aimPoint = target.pos.clone();
      if ('vel' in target) aimPoint.addScaledVector(target.vel, leadTime);
      const aim = aimPoint.sub(origin).normalize();
      const tracer = new THREE.Mesh(
        tracerGeo,
        new THREE.MeshBasicMaterial({ color: 0x62dfff, toneMapped: false }),
      );
      tracer.position.copy(origin);
      tracer.lookAt(origin.clone().add(aim));
      group.add(tracer);
      projectiles.push({
        mesh: tracer,
        pos: origin,
        vel: aim.multiplyScalar(820),
        friendly: true,
        isMissile: false,
        target: null,
        targetEnemy: null,
        targetDefense: null,
        age: 0,
        life: 2.4,
        damage: 12,
        alive: true,
      });
      wingman.cooldown = 1.25 + i * 0.2;
    });

    // Update ground defenses (SAM / AAA / Radar / Destroyer / CIWS)
    let lockWarning = false;
    let maskedAny = false;
    let defensesDestroyed = 0;
    for (const df of defenses) {
      if (!df.alive) {
        defensesDestroyed++;
        continue;
      }
      // Patrolling destroyer motion
      if (df.kind === 'destroyer' && df.patrolZ > 0) {
        df.pos.z = df.baseZ + Math.sin(time * 0.08) * df.patrolZ;
        df.mesh.position.z = df.pos.z;
        df.ring.position.z = df.pos.z;
      }

      const d = df.pos.distanceTo(playerPos);
      df.inRange = d < df.range;
      const masked = isMasked(playerPos, df);
      if (df.inRange && masked) maskedAny = true;
      df.locking = !crashed && df.inRange && !masked && (df.kind === 'sam' || df.kind === 'destroyer' || df.kind === 'aaa' || df.kind === 'ciws');

      // Pulse range ring brighter when actively locking
      const rMat = df.ring.material as THREE.MeshBasicMaterial;
      rMat.opacity = df.locking ? 0.55 + Math.sin(time * 12) * 0.25 : 0.22;

      if (df.locking) {
        lockWarning = true;
        df.cooldown -= dt;
        if (df.cooldown <= 0) {
          df.cooldown = df.fireInterval;
          if (df.kind === 'aaa' || df.kind === 'ciws') {
            const lead = playerPos.clone().addScaledVector(playerVel, d / 650);
            const aim = lead.sub(df.pos).normalize();
            const mat = new THREE.MeshBasicMaterial({ color: 0xff5a22, toneMapped: false });
            const mesh = new THREE.Mesh(tracerGeo, mat);
            mesh.position.copy(df.pos);
            mesh.lookAt(df.pos.clone().add(aim));
            group.add(mesh);
            projectiles.push({
              mesh,
              pos: df.pos.clone(),
              vel: aim.multiplyScalar(590),
              friendly: false,
              isMissile: false,
              target: null,
              targetEnemy: null,
              targetDefense: null,
              age: 0,
              life: 2.2,
              damage: 7,
              alive: true,
            });
          } else {
            // Launch evadable SAM missile!
            const aim = playerPos.clone().sub(df.pos).normalize();
            const mat = new THREE.MeshBasicMaterial({ color: 0xff2f3a, toneMapped: false });
            const mesh = new THREE.Mesh(missileGeo, mat);
            mesh.position.copy(df.pos).add(new THREE.Vector3(0, 14, 0));
            mesh.lookAt(playerPos);
            group.add(mesh);
            projectiles.push({
              mesh,
              pos: mesh.position.clone(),
              vel: aim.multiplyScalar(235),
              friendly: false,
              isMissile: true,
              target: playerPos,
              targetEnemy: null,
              targetDefense: null,
              age: 0,
              life: 8.5,
              damage: 34,
              alive: true,
            });
          }
        }
      }
    }

    if (maskedAny && lockWarning === false) maskedSeconds += dt;

    // Update flares
    let flaresActive = 0;
    for (const fl of flares) {
      if (!fl.alive) continue;
      flaresActive++;
      fl.age += dt;
      if (fl.age >= fl.life) {
        fl.alive = false;
        group.remove(fl.sprite);
        continue;
      }
      fl.pos.addScaledVector(fl.vel, dt);
      fl.vel.y -= 6 * dt;
      fl.sprite.position.copy(fl.pos);
      fl.sprite.material.opacity = Math.max(0, 1 - fl.age / fl.life);
    }

    // Update projectiles & missiles (check hits and flare decoys!)
    let samIncoming = false;
    let cameraShake = 0;
    for (const p of projectiles) {
      if (!p.alive) continue;
      p.age += dt;
      if (p.age >= p.life) {
        retireProjectile(p);
        continue;
      }

      if (p.isMissile) {
        if (p.friendly) {
          p.releaseAge = (p.releaseAge ?? 0) + dt;
          if (p.playerMissile && p.releaseAge < 0.24) {
            if (p.launchDir) p.vel.addScaledVector(p.launchDir, 18 * dt);
            p.vel.y -= 2.5 * dt;
          }
          const tgt = p.targetEnemy?.alive
            ? p.targetEnemy.pos
            : p.targetDefense?.alive
              ? p.targetDefense.pos
              : null;
          if (tgt && (!p.playerMissile || (p.releaseAge ?? 0) >= 0.24)) {
            const want = tgt.clone().sub(p.pos).normalize().multiplyScalar(430);
            p.vel.lerp(want, Math.min(1, dt * (p.playerMissile ? 3.2 : 4.8)));
          }
          if (p.playerMissile) {
            const ignition = THREE.MathUtils.clamp(((p.releaseAge ?? 0) - 0.18) / 0.2, 0, 1);
            if (p.flameOuter) {
              p.flameOuter.visible = ignition > 0;
              p.flameOuter.scale.set(
                0.82 + Math.sin(p.age * 74) * 0.12,
                0.82 + Math.sin(p.age * 61) * 0.1,
                ignition,
              );
            }
            if (p.flameCore) {
              p.flameCore.visible = ignition > 0;
              p.flameCore.scale.set(0.78, 0.78, ignition * (0.82 + Math.sin(p.age * 93) * 0.12));
            }
            if (p.exhaustGlow) p.exhaustGlow.visible = ignition > 0;
            if (p.exhaustLight) p.exhaustLight.intensity = ignition * (5.5 + Math.sin(p.age * 58) * 1.4);
            p.trailTimer = (p.trailTimer ?? 0) + dt;
            if (ignition > 0 && p.trailTimer >= 0.075) {
              p.trailTimer = 0;
              effects.missileTrail(p.pos, p.vel);
            }
          }
        } else {
          samIncoming = true;
          // Incoming SAM gets decoyed by active flares!
          let tgt = p.target;
          let decoyDist = 260;
          for (const fl of flares) {
            if (!fl.alive) continue;
            const fd = p.pos.distanceTo(fl.pos);
            if (fd < decoyDist) {
              decoyDist = fd;
              tgt = fl.pos;
            }
          }
          if (tgt) {
            const want = tgt.clone().sub(p.pos).normalize().multiplyScalar(255);
            p.vel.lerp(want, Math.min(1, dt * 2.15));
          }
        }
      }

      p.pos.addScaledVector(p.vel, dt);
      p.mesh.position.copy(p.pos);
      p.mesh.lookAt(p.playerMissile ? p.pos.clone().sub(p.vel) : p.pos.clone().add(p.vel));

      if (p.isMissile) {
        const groundY = Math.max(mission.seaLevel, sampleH(p.pos.x, p.pos.z));
        if (p.pos.y <= groundY + 0.6) {
          p.pos.y = groundY + 0.2;
          retireProjectile(p);
          spawnExplosion(p.pos, p.playerMissile ? 76 : 48, 0xff8735);
          effects.missileImpact(p.pos, 1);
          if (groundY > mission.seaLevel + 0.75) effects.terrainImpact(p.pos, p.playerMissile ? 1.35 : 0.85);
          cameraShake = Math.max(cameraShake, 0.68);
          continue;
        }
      }

      if (p.friendly) {
        // Check hit on enemy jets
        for (const e of enemies) {
          if (!e.alive) continue;
          if (p.pos.distanceTo(e.pos) < (p.isMissile ? 44 : 28)) {
            e.hp -= p.damage;
            retireProjectile(p);
            spawnExplosion(e.pos, p.isMissile ? 52 : 16, 0xffaa33);
            if (p.isMissile) {
              effects.missileImpact(e.pos, 1);
              cameraShake = Math.max(cameraShake, 0.58);
            }
            if (e.hp <= 0) {
              e.alive = false;
              e.mesh.visible = false;
              spawnExplosion(e.pos, 95, 0xff5522);
              cameraShake = Math.max(cameraShake, 0.72);
            }
            break;
          }
        }
        // Check hit on ground defenses / destroyer / radar domes
        if (p.alive) {
          for (const df of defenses) {
            if (!df.alive) continue;
            if (p.pos.distanceTo(df.pos) < (p.isMissile ? 58 : 42)) {
              df.hp -= p.damage;
              retireProjectile(p);
              spawnExplosion(df.pos, p.isMissile ? 48 : 18, 0xff8822);
              if (p.isMissile) {
                effects.missileImpact(df.pos, 1);
                effects.terrainImpact(
                  new THREE.Vector3(
                    df.pos.x,
                    Math.max(mission.seaLevel, sampleH(df.pos.x, df.pos.z)) + 1,
                    df.pos.z,
                  ),
                  1.15,
                );
                cameraShake = Math.max(cameraShake, 0.56);
              }
              if (df.hp <= 0) {
                df.alive = false;
                df.mesh.visible = false;
                df.ring.visible = false;
                spawnExplosion(df.pos, 88, 0xff4411);
                cameraShake = Math.max(cameraShake, 0.7);
              }
              break;
            }
          }
        }
      } else if (!crashed && p.pos.distanceTo(playerPos) < (p.isMissile ? 26 : 16)) {
        playerHp = Math.max(0, playerHp - p.damage);
        retireProjectile(p);
        spawnExplosion(playerPos, 32, 0xff3322);
        if (p.isMissile) {
          effects.missileImpact(playerPos, 0.7);
          cameraShake = Math.max(cameraShake, 0.7);
        }
      }
    }

    // Update explosion spheres
    for (let i = explosions.length - 1; i >= 0; i--) {
      const ex = explosions[i];
      ex.age += dt;
      if (ex.age >= ex.life) {
        group.remove(ex.fireball);
        if (ex.flash) group.remove(ex.flash);
        if (ex.smoke) group.remove(ex.smoke);
        if (ex.light) group.remove(ex.light);
        ex.fireball.geometry.dispose();
        ex.flashMaterial?.dispose();
        ex.fireballMaterial.dispose();
        ex.smokeMaterial?.dispose();
        explosions.splice(i, 1);
        continue;
      }
      const t = ex.age / ex.life;
      const sc = 3 + Math.pow(t, 0.55) * ex.maxScale;
      ex.fireball.scale.setScalar(sc);
      ex.fireballMaterial.opacity = Math.pow(1 - t, 1.6);
      if (ex.flash && ex.flashMaterial) {
        ex.flash.scale.setScalar(2 + (1 - t) * ex.maxScale * 0.2);
        ex.flashMaterial.opacity = Math.max(0, 1 - t * 8);
      }
      if (ex.smoke && ex.smokeMaterial) {
        ex.smoke.scale.setScalar(ex.maxScale * (0.18 + t * 0.62));
        ex.smokeMaterial.opacity = t < 0.16 ? 0 : Math.pow((t - 0.16) / 0.84, 0.7) * (1 - t) * 0.58;
      }
      if (ex.light) ex.light.intensity = (1 - t) * (1 - t) * 20;
    }

    // Project active lock target into 2D HUD reticle coordinates
    let lockedTargetScreen: CombatSnapshot['lockedTargetScreen'] = null;
    const activeTgt = bestEnemy
      ? { pos: bestEnemy.pos, id: bestEnemy.id, label: bestEnemy.callsign, hpPct: bestEnemy.hp / bestEnemy.maxHp, isEnemy: true }
      : bestDefense
        ? { pos: bestDefense.pos, id: bestDefense.id, label: bestDefense.label, hpPct: bestDefense.hp / (bestDefense.kind === 'destroyer' ? 140 : 65), isEnemy: false }
        : null;
    if (activeTgt) {
      ndc.copy(activeTgt.pos).project(camera);
      if (ndc.z < 1) {
        lockedTargetScreen = {
          x: (ndc.x * 0.5 + 0.5) * innerWidth,
          y: (-ndc.y * 0.5 + 0.5) * innerHeight,
          dist: activeTgt.pos.distanceTo(playerPos),
          hpPct: Math.max(0, activeTgt.hpPct),
          label: activeTgt.label,
          isEnemy: activeTgt.isEnemy,
        };
      }
    }

    // Compute mission objectives completion
    const obj1 =
      mission.id === 'canyon'
        ? playerPos.y < 400 || maskedSeconds > 1.5
        : mission.id === 'azure'
          ? playerPos.y < 160 || maskedSeconds > 1.5
          : mission.id === 'dune'
            ? defenses.some((d) => d.kind === 'radar' && !d.alive) || (playerPos.x < -1500 && playerPos.y < 290)
            : Boolean(bestEnemy);
    const obj2 =
      mission.id === 'canyon'
        ? defenses.some((d) => d.kind === 'aaa' && !d.alive) || enemiesAlive < enemies.length
        : mission.id === 'azure'
          ? defenses.some((d) => d.kind === 'destroyer' && !d.alive)
          : mission.id === 'dune'
            ? enemiesAlive === 0
            : flaresActive > 0 || defensesDestroyed > 0 || !samIncoming;
    const threatsCleared = enemiesAlive === 0 && defensesDestroyed === defenses.length;
    const captureDistance = Math.hypot(playerPos.x - mission.enemyBase.x, playerPos.z - mission.enemyBase.z);
    const lowAndSlow = playerPos.y - sampleH(playerPos.x, playerPos.z) < 110 && playerVel.length() < 150;
    if (!baseCaptured && threatsCleared && captureDistance < 320 && lowAndSlow) {
      baseCaptureProgress = Math.min(1, baseCaptureProgress + dt / 10);
      if (baseCaptureProgress >= 1) baseCaptured = true;
    } else if (!baseCaptured) {
      baseCaptureProgress = Math.max(0, baseCaptureProgress - dt * 0.35);
    }

    const obj3 = baseCaptured;

    let outcome: CombatSnapshot['outcome'] = 'PLAYING';
    if (crashed || playerHp <= 0) outcome = 'DESTROYED';
    else if (baseCaptured) outcome = 'VICTORY';

    return {
      enemiesAlive,
      enemiesTotal: enemies.length,
      defensesDestroyed,
      defensesTotal: defenses.length,
      lockWarning,
      samIncoming,
      masked: maskedAny,
      playerHp,
      ammo,
      missiles,
      missileCooldown,
      missileReady: canFireMissile(),
      flares: flareCount,
      lockedTargetId: activeTgt?.id ?? null,
      lockedTargetScreen,
      objectivesDone: [obj1, obj2, obj3],
      outcome,
      baseCaptureProgress,
      baseCaptured,
      wingmenAlive: wingmen.length,
      cameraShake,
      playerTrail,
    };
  };

  const getProjectiles = () =>
    projectiles
      .filter((p) => p.alive)
      .map((p) => ({ x: p.pos.x, z: p.pos.z, friendly: p.friendly, isMissile: p.isMissile }));

  const dispose = () => {
    for (const projectile of projectiles) projectile.stopSound?.();
    tracerGeo.dispose();
    missileGeo.dispose();
    outerFlameGeo.dispose();
    coreFlameGeo.dispose();
    outerFlameMat.dispose();
    coreFlameMat.dispose();
    glowTex.dispose();
  };

  return {
    group,
    defenses,
    enemies,
    wingmen,
    get flaresActive() {
      return flares.filter((f) => f.alive).length;
    },
    canFireMissile,
    fireGun,
    fireMissile,
    deployFlare,
    rearm,
    update,
    getProjectiles,
    dispose,
  };
}
