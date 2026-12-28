import * as THREE from 'three';
import { createAircraftPBR, createGlowTexture, createTitaniumPBR } from './textures';

export interface JetRig {
  group: THREE.Group;
  canardL: THREE.Group;
  canardR: THREE.Group;
  elevonL: THREE.Group;
  elevonR: THREE.Group;
  rudder: THREE.Group;
  gearGroup: THREE.Group;
  nozzlePetalsL: THREE.Mesh[];
  nozzlePetalsR: THREE.Mesh[];
  burnerLight: THREE.PointLight;
  landingLightCone: THREE.Mesh;
  leftNozzleWorld: (out: THREE.Vector3) => THREE.Vector3;
  rightNozzleWorld: (out: THREE.Vector3) => THREE.Vector3;
  wingtipLWorld: (out: THREE.Vector3) => THREE.Vector3;
  wingtipRWorld: (out: THREE.Vector3) => THREE.Vector3;
  canardLWorld: (out: THREE.Vector3) => THREE.Vector3;
  canardRWorld: (out: THREE.Vector3) => THREE.Vector3;
  update: (
    time: number,
    throttle: number,
    fuel: number,
    alphaDeg: number,
    gLoad: number,
    pitchInput: number,
    rollInput: number,
    yawInput: number,
    gearDown: boolean,
    mach: number,
  ) => void;
}

// Lofted fuselage helper using elliptical cross-sections for a modern multirole fighter
function buildLoftedFuselage(
  stations: Array<{ z: number; rx: number; ryTop: number; ryBot: number; yOff: number; sq?: number }>,
  radialSegs = 24,
): THREE.BufferGeometry {
  const positions: number[] = [];
  const uvs: number[] = [];
  const indices: number[] = [];

  for (let i = 0; i < stations.length; i++) {
    const st = stations[i];
    const sq = st.sq ?? 0; // slight boxiness near mid-fuselage / engine humps
    const v = i / (stations.length - 1);
    for (let j = 0; j <= radialSegs; j++) {
      const u = j / radialSegs;
      const th = u * Math.PI * 2;
      const ct = Math.cos(th);
      const stn = Math.sin(th);
      const exp = 1 - sq * 0.35;
      const x = Math.sign(ct) * Math.pow(Math.abs(ct), exp) * st.rx;
      const ry = stn >= 0 ? st.ryTop : st.ryBot;
      const y = st.yOff + Math.sign(stn) * Math.pow(Math.abs(stn), exp) * ry;
      positions.push(x, y, st.z);
      uvs.push(u * 2.0, v * 4.5);
    }
  }

  const row = radialSegs + 1;
  for (let i = 0; i < stations.length - 1; i++) {
    for (let j = 0; j < radialSegs; j++) {
      const a = i * row + j;
      const b = a + 1;
      const c = a + row;
      const d = c + 1;
      indices.push(a, b, c);
      indices.push(b, d, c);
    }
  }

  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
  geo.setAttribute('uv', new THREE.Float32BufferAttribute(uvs, 2));
  geo.setIndex(indices);
  geo.computeVertexNormals();
  return geo;
}

// Symmetric airfoil extruded between root & tip chords (gives crisp leading edges & thickness)
function buildAirfoilPanel(
  pts: Array<[number, number, number]>, // [x, z, chordLength] from root to tip
  thicknessRatio: number,
  segsX = 12,
  mirrorX = 1,
): THREE.BufferGeometry {
  const positions: number[] = [];
  const uvs: number[] = [];
  const indices: number[] = [];

  const profile: Array<[number, number]> = [];
  for (let i = 0; i <= segsX; i++) {
    const t = i / segsX;
    // Classic symmetric NACA-like thickness distribution
    const yt =
      5 *
      thicknessRatio *
      (0.2969 * Math.sqrt(t) - 0.126 * t - 0.3516 * t * t + 0.2843 * t * t * t - 0.1015 * t * t * t * t);
    profile.push([t, yt]);
  }
  // Wrap top surface LE->TE then bottom surface TE->LE
  const loop: Array<[number, number]> = [];
  for (let i = 0; i <= segsX; i++) loop.push(profile[i]);
  for (let i = segsX - 1; i >= 0; i--) loop.push([profile[i][0], -profile[i][1]]);

  for (let s = 0; s < pts.length; s++) {
    const [x, zLE, chord] = pts[s];
    const v = s / (pts.length - 1);
    for (let j = 0; j < loop.length; j++) {
      const [u, ty] = loop[j];
      positions.push(x * mirrorX, ty * chord, zLE + u * chord);
      uvs.push(u * 1.4, v * 1.8);
    }
  }

  const ring = loop.length;
  for (let s = 0; s < pts.length - 1; s++) {
    for (let j = 0; j < ring - 1; j++) {
      const a = s * ring + j;
      const b = a + 1;
      const c = a + ring;
      const d = c + 1;
      if (mirrorX > 0) {
        indices.push(a, b, c);
        indices.push(b, d, c);
      } else {
        indices.push(a, c, b);
        indices.push(b, c, d);
      }
    }
  }

  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
  geo.setAttribute('uv', new THREE.Float32BufferAttribute(uvs, 2));
  geo.setIndex(indices);
  geo.computeVertexNormals();
  return geo;
}

function buildMissle(skinMat: THREE.Material, darkMat: THREE.Material, noseMat: THREE.Material): THREE.Group {
  const m = new THREE.Group();
  const body = new THREE.Mesh(new THREE.CylinderGeometry(0.095, 0.095, 3.3, 12), skinMat);
  body.rotation.x = Math.PI / 2;
  m.add(body);

  const nose = new THREE.Mesh(new THREE.ConeGeometry(0.095, 0.55, 12), noseMat);
  nose.rotation.x = -Math.PI / 2;
  nose.position.z = -1.92;
  m.add(nose);

  // Mid & rear cruciform fins
  const finGeo = new THREE.BoxGeometry(0.42, 0.025, 0.42);
  const f1 = new THREE.Mesh(finGeo, darkMat);
  f1.position.z = 1.32;
  const f2 = f1.clone();
  f2.rotation.z = Math.PI / 2;
  m.add(f1, f2);

  const strakeGeo = new THREE.BoxGeometry(0.28, 0.02, 0.55);
  const s1 = new THREE.Mesh(strakeGeo, darkMat);
  s1.position.z = 0.05;
  const s2 = s1.clone();
  s2.rotation.z = Math.PI / 2;
  m.add(s1, s2);
  return m;
}

// Supersonic fuel drop tank matching the twin under-fuselage tanks in all reference photos
function buildDropTank(mat: THREE.Material, darkMat: THREE.Material): THREE.Group {
  const t = new THREE.Group();
  const tankStations = [
    { z: -2.45, rx: 0.01, ryTop: 0.01, ryBot: 0.01, yOff: 0 },
    { z: -1.95, rx: 0.19, ryTop: 0.19, ryBot: 0.19, yOff: 0 },
    { z: -1.15, rx: 0.31, ryTop: 0.31, ryBot: 0.31, yOff: 0 },
    { z: 0.65, rx: 0.31, ryTop: 0.31, ryBot: 0.31, yOff: 0 },
    { z: 1.75, rx: 0.21, ryTop: 0.21, ryBot: 0.21, yOff: 0 },
    { z: 2.35, rx: 0.01, ryTop: 0.01, ryBot: 0.01, yOff: 0 },
  ];
  t.add(new THREE.Mesh(buildLoftedFuselage(tankStations, 16), mat));
  // Pylon strut attaching tank to underside
  const pylon = new THREE.Mesh(new THREE.BoxGeometry(0.11, 0.42, 2.3), darkMat);
  pylon.position.set(0, 0.36, -0.1);
  t.add(pylon);
  return t;
}

export function createEurofighterJet(): JetRig {
  const group = new THREE.Group();
  const airPBR = createAircraftPBR();
  const tiPBR = createTitaniumPBR();
  const glowTex = createGlowTexture(128);

  const skinMat = new THREE.MeshStandardMaterial({
    map: airPBR.map,
    normalMap: airPBR.normalMap,
    normalScale: new THREE.Vector2(0.55, 0.55),
    roughnessMap: airPBR.roughnessMap,
    metalnessMap: airPBR.metalnessMap,
    roughness: 0.86,
    metalness: 0.2,
    side: THREE.DoubleSide,
  });

  const darkTrimMat = new THREE.MeshStandardMaterial({
    color: 0x3b4149,
    normalMap: airPBR.normalMap,
    normalScale: new THREE.Vector2(0.4, 0.4),
    roughness: 0.55,
    metalness: 0.52,
  });

  const radomeMat = new THREE.MeshStandardMaterial({
    color: 0x535c67,
    roughness: 0.42,
    metalness: 0.12,
  });

  const titaniumMat = new THREE.MeshStandardMaterial({
    map: tiPBR.map,
    normalMap: tiPBR.normalMap,
    normalScale: new THREE.Vector2(0.85, 0.85),
    roughnessMap: tiPBR.roughnessMap,
    roughness: 0.48,
    metalness: 0.85,
  });

  const canopyGlassMat = new THREE.MeshPhysicalMaterial({
    color: 0x1a2634,
    metalness: 0.25,
    roughness: 0.06,
    reflectivity: 1.0,
    clearcoat: 1.0,
    clearcoatRoughness: 0.04,
    transparent: true,
    opacity: 0.76,
    iridescence: 0.85,
    iridescenceIOR: 1.52,
    emissive: 0x1e3546,
    emissiveIntensity: 0.18,
  });

  // 1. LOFTED FUSELAGE — fighter proportions (nose at z=-8.3, nozzles at z=+6.9)
  const fuselage = new THREE.Mesh(
    buildLoftedFuselage([
      { z: -6.55, rx: 0.46, ryTop: 0.43, ryBot: 0.41, yOff: -0.02 },
      { z: -5.4, rx: 0.63, ryTop: 0.58, ryBot: 0.52, yOff: 0.02, sq: 0.2 },
      { z: -3.8, rx: 0.79, ryTop: 0.69, ryBot: 0.59, yOff: 0.06, sq: 0.35 },
      { z: -2.0, rx: 0.92, ryTop: 0.72, ryBot: 0.66, yOff: 0.04, sq: 0.45 },
      { z: 0.6, rx: 0.99, ryTop: 0.74, ryBot: 0.68, yOff: 0.02, sq: 0.48 },
      { z: 3.1, rx: 1.08, ryTop: 0.75, ryBot: 0.66, yOff: 0.02, sq: 0.52 },
      { z: 4.8, rx: 1.11, ryTop: 0.72, ryBot: 0.62, yOff: 0.01, sq: 0.58 },
      { z: 6.1, rx: 1.04, ryTop: 0.64, ryBot: 0.56, yOff: 0.0, sq: 0.6 },
    ], 28),
    skinMat,
  );
  group.add(fuselage);

  // Sharp ogive nose radome + pitot boom tip
  const radomeStations = [
    { z: -8.65, rx: 0.012, ryTop: 0.012, ryBot: 0.012, yOff: -0.08 },
    { z: -8.05, rx: 0.19, ryTop: 0.18, ryBot: 0.17, yOff: -0.06 },
    { z: -7.25, rx: 0.34, ryTop: 0.32, ryBot: 0.31, yOff: -0.04 },
    { z: -6.52, rx: 0.465, ryTop: 0.435, ryBot: 0.415, yOff: -0.02 },
  ];
  group.add(new THREE.Mesh(buildLoftedFuselage(radomeStations, 24), radomeMat));
  const pitot = new THREE.Mesh(new THREE.CylinderGeometry(0.012, 0.025, 0.55, 8), titaniumMat);
  pitot.rotation.x = Math.PI / 2;
  pitot.position.set(0, -0.08, -8.9);
  group.add(pitot);

  // Subtle dorsal spine running smoothly from canopy aft to vertical tail base
  const spine = new THREE.Mesh(
    buildLoftedFuselage([
      { z: -2.05, rx: 0.46, ryTop: 0.58, ryBot: 0.05, yOff: 0.58 },
      { z: -0.4, rx: 0.37, ryTop: 0.46, ryBot: 0.05, yOff: 0.64 },
      { z: 1.8, rx: 0.31, ryTop: 0.38, ryBot: 0.05, yOff: 0.66 },
      { z: 3.9, rx: 0.28, ryTop: 0.35, ryBot: 0.05, yOff: 0.63 },
      { z: 5.5, rx: 0.22, ryTop: 0.24, ryBot: 0.05, yOff: 0.55 },
    ], 16),
    skinMat,
  );
  group.add(spine);

  // Twin side-by-side rear engine nacelle fairings blending smoothly into twin nozzles
  for (const s of [-1, 1]) {
    const hump = new THREE.Mesh(
      buildLoftedFuselage([
        { z: -0.8, rx: 0.46, ryTop: 0.48, ryBot: 0.46, yOff: 0.0 },
        { z: 2.2, rx: 0.58, ryTop: 0.58, ryBot: 0.55, yOff: 0.02 },
        { z: 4.8, rx: 0.60, ryTop: 0.58, ryBot: 0.56, yOff: 0.02 },
        { z: 6.18, rx: 0.54, ryTop: 0.54, ryBot: 0.53, yOff: 0.02 },
      ], 20),
      skinMat,
    );
    hump.position.x = s * 0.56;
    group.add(hump);

    // Side ECS cooling louvers behind canopy (visible in side profile uploads)
    const louver = new THREE.Mesh(new THREE.BoxGeometry(0.12, 0.11, 0.85), darkTrimMat);
    louver.position.set(s * 0.78, 0.46, -2.95);
    group.add(louver);
    const louver2 = new THREE.Mesh(new THREE.BoxGeometry(0.11, 0.08, 0.65), darkTrimMat);
    louver2.position.set(s * 0.79, 0.32, -2.95);
    group.add(louver2);
  }

  // 2. BUBBLE CANOPY + COCKPIT INTERIOR + EMISSIVE HUD
  const canopyBase = new THREE.Mesh(
    buildLoftedFuselage([
      { z: -5.5, rx: 0.42, ryTop: 0.08, ryBot: 0.02, yOff: 0.56 },
      { z: -4.4, rx: 0.49, ryTop: 0.14, ryBot: 0.02, yOff: 0.64 },
      { z: -3.1, rx: 0.51, ryTop: 0.12, ryBot: 0.02, yOff: 0.66 },
      { z: -1.9, rx: 0.44, ryTop: 0.08, ryBot: 0.02, yOff: 0.60 },
    ], 18),
    darkTrimMat,
  );
  group.add(canopyBase);

  const canopyGlass = new THREE.Mesh(
    buildLoftedFuselage([
      { z: -5.45, rx: 0.06, ryTop: 0.06, ryBot: 0.01, yOff: 0.6 },
      { z: -4.75, rx: 0.41, ryTop: 0.54, ryBot: 0.02, yOff: 0.62 },
      { z: -3.95, rx: 0.48, ryTop: 0.76, ryBot: 0.02, yOff: 0.66 },
      { z: -3.15, rx: 0.46, ryTop: 0.71, ryBot: 0.02, yOff: 0.65 },
      { z: -2.05, rx: 0.36, ryTop: 0.42, ryBot: 0.02, yOff: 0.62 },
      { z: -1.75, rx: 0.12, ryTop: 0.14, ryBot: 0.02, yOff: 0.60 },
    ], 24),
    canopyGlassMat,
  );
  group.add(canopyGlass);

  // Windscreen arch bow frame separating front windscreen & clamshell canopy
  const bow = new THREE.Mesh(new THREE.TorusGeometry(0.45, 0.032, 8, 20, Math.PI), darkTrimMat);
  bow.position.set(0, 0.72, -4.45);
  bow.rotation.x = -0.35;
  group.add(bow);

  // Cockpit interior: ejection seat, pilot helmet, emissive green HUD combiner glass
  const seat = new THREE.Mesh(new THREE.BoxGeometry(0.36, 0.62, 0.34), darkTrimMat);
  seat.position.set(0, 0.78, -3.55);
  seat.rotation.x = -0.25;
  group.add(seat);
  const helmet = new THREE.Mesh(
    new THREE.SphereGeometry(0.15, 12, 10),
    new THREE.MeshStandardMaterial({ color: 0xd0d4d8, roughness: 0.25, metalness: 0.3 }),
  );
  helmet.position.set(0, 1.07, -3.62);
  group.add(helmet);
  const hudGlass = new THREE.Mesh(
    new THREE.PlaneGeometry(0.24, 0.18),
    new THREE.MeshBasicMaterial({
      color: 0x35ff88,
      transparent: true,
      opacity: 0.7,
      side: THREE.DoubleSide,
      toneMapped: false,
    }),
  );
  hudGlass.position.set(0, 0.96, -4.68);
  hudGlass.rotation.x = -0.45;
  group.add(hudGlass);

  // Multi-function displays and switches add cockpit detail visible in cockpit view.
  const cockpitPanel = new THREE.Mesh(
    new THREE.BoxGeometry(0.94, 0.15, 0.2),
    new THREE.MeshStandardMaterial({ color: 0x252c34, roughness: 0.78, metalness: 0.25 }),
  );
  cockpitPanel.position.set(0, 0.54, -4.72);
  cockpitPanel.rotation.x = -0.12;
  group.add(cockpitPanel);

  const displayCanvas = document.createElement('canvas');
  displayCanvas.width = 128;
  displayCanvas.height = 96;
  const display = displayCanvas.getContext('2d')!;
  display.fillStyle = '#06120f';
  display.fillRect(0, 0, 128, 96);
  display.strokeStyle = '#37c98b';
  display.lineWidth = 2;
  display.strokeRect(5, 5, 118, 86);
  display.beginPath();
  display.moveTo(12, 72);
  display.lineTo(34, 55);
  display.lineTo(49, 61);
  display.lineTo(76, 26);
  display.lineTo(113, 39);
  display.stroke();
  display.strokeRect(12, 12, 29, 16);
  display.strokeRect(48, 12, 28, 16);
  display.strokeRect(84, 12, 30, 16);
  display.fillStyle = '#85efb6';
  display.font = '9px monospace';
  display.fillText('NAV  04', 14, 23);
  const displayTexture = new THREE.CanvasTexture(displayCanvas);
  displayTexture.colorSpace = THREE.SRGBColorSpace;
  const displayMat = new THREE.MeshBasicMaterial({ map: displayTexture, toneMapped: false });
  for (const x of [-0.29, 0, 0.29]) {
    const screen = new THREE.Mesh(new THREE.PlaneGeometry(0.23, 0.16), displayMat);
    screen.position.set(x, 0.66, -4.84);
    group.add(screen);
  }
  const switchMat = new THREE.MeshStandardMaterial({ color: 0x9ca6ad, roughness: 0.48, metalness: 0.55 });
  for (const x of [-0.34, -0.17, 0, 0.17, 0.34]) {
    const button = new THREE.Mesh(new THREE.BoxGeometry(0.045, 0.035, 0.035), switchMat);
    button.position.set(x, 0.48, -4.83);
    group.add(button);
  }

  // 3. TWIN RECTANGULAR UNDER-FUSELAGE CHIN SPLITTER INTAKE (iconic Typhoon face!)
  const intakeOuter = new THREE.Mesh(new THREE.BoxGeometry(1.48, 0.68, 3.8), skinMat);
  intakeOuter.position.set(0, -0.78, -1.55);
  group.add(intakeOuter);

  // Sloped front intake lip & sharp side splitter cheeks
  for (const s of [-1, 1]) {
    const lip = new THREE.Mesh(new THREE.BoxGeometry(0.09, 0.66, 0.85), skinMat);
    lip.position.set(s * 0.72, -0.76, -3.65);
    lip.rotation.x = -0.18;
    group.add(lip);

    // Dark recessed twin air duct throats
    const duct = new THREE.Mesh(
      new THREE.BoxGeometry(0.58, 0.50, 0.55),
      new THREE.MeshStandardMaterial({ color: 0x111318, roughness: 0.95, metalness: 0.1 }),
    );
    duct.position.set(s * 0.35, -0.78, -3.28);
    group.add(duct);

    // Metallic bright interior compressor lip highlight (visible in front view upload)
    const rim = new THREE.Mesh(new THREE.BoxGeometry(0.58, 0.04, 0.18), titaniumMat);
    rim.position.set(s * 0.35, -0.54, -3.52);
    group.add(rim);
  }
  // Central vertical divider splitter plate
  const divider = new THREE.Mesh(new THREE.BoxGeometry(0.07, 0.60, 1.15), skinMat);
  divider.position.set(0, -0.78, -3.55);
  group.add(divider);

  // Chin pitot / sensor blade behind intake underside (matches side/front uploads)
  const chinAntenna = new THREE.Mesh(new THREE.BoxGeometry(0.04, 0.36, 0.28), darkTrimMat);
  chinAntenna.position.set(0, -1.24, -2.55);
  group.add(chinAntenna);
  const pirSensor = new THREE.Mesh(
    new THREE.SphereGeometry(0.075, 10, 8),
    new THREE.MeshStandardMaterial({ color: 0x1c2836, roughness: 0.15, metalness: 0.8 }),
  );
  pirSensor.position.set(-0.28, 0.56, -5.65);
  group.add(pirSensor);

  // 4. CLOSE-COUPLED ANHEDRAL FOREPLANE CANARDS (dynamic deflection!)
  const makeCanard = (side: number): THREE.Group => {
    const pivot = new THREE.Group();
    pivot.position.set(side * 0.52, -0.05, -5.25);
    // Anhedral droop visible in the uploaded front view!
    pivot.rotation.z = side * -0.26;
    const mesh = new THREE.Mesh(
      buildAirfoilPanel(
        [
          [0, -0.45, 1.35],
          [1.52, 0.55, 0.56],
        ],
        0.055,
        8,
        side,
      ),
      skinMat,
    );
    pivot.add(mesh);
    group.add(pivot);
    return pivot;
  };
  const canardR = makeCanard(1);
  const canardL = makeCanard(-1);

  // 5. CROPPED DELTA MAIN WINGS (accurate Typhoon planform!)
  const wingR = new THREE.Mesh(
    buildAirfoilPanel(
      [
        [0.85, -2.35, 6.25],
        [2.65, -0.42, 4.45],
        [4.55, 1.55, 2.55],
        [5.48, 2.52, 1.68],
      ],
      0.048,
      12,
      1,
    ),
    skinMat,
  );
  const wingL = new THREE.Mesh(
    buildAirfoilPanel(
      [
        [0.85, -2.35, 6.25],
        [2.65, -0.42, 4.45],
        [4.55, 1.55, 2.55],
        [5.48, 2.52, 1.68],
      ],
      0.048,
      12,
      -1,
    ),
    skinMat,
  );
  wingR.position.y = -0.18;
  wingL.position.y = -0.18;
  group.add(wingR, wingL);

  // Animated trailing-edge elevons (inboard/outboard flaperon flaps)
  const makeElevon = (side: number): THREE.Group => {
    const pivot = new THREE.Group();
    pivot.position.set(side * 3.1, -0.18, 3.85);
    const flap = new THREE.Mesh(new THREE.BoxGeometry(3.55, 0.08, 0.62), darkTrimMat);
    flap.position.set(0, 0, 0.3);
    pivot.add(flap);
    group.add(pivot);
    return pivot;
  };
  const elevonR = makeElevon(1);
  const elevonL = makeElevon(-1);

  // 6. TALL SINGLE SWEPT VERTICAL TAIL FIN (matching all 6 reference views!)
  const finGeo = buildAirfoilPanel(
    [
      [0.0, 2.35, 3.85],
      [2.25, 4.48, 2.02],
      [3.52, 5.75, 0.96],
    ],
    0.052,
    10,
    1,
  );
  const fin = new THREE.Mesh(finGeo, skinMat);
  fin.rotation.z = Math.PI / 2;
  fin.position.set(0, 0.56, 0);
  group.add(fin);

  // Low-visibility squadron markings on both sides of the tail.
  const markingCanvas = document.createElement('canvas');
  markingCanvas.width = 192;
  markingCanvas.height = 256;
  const marking = markingCanvas.getContext('2d')!;
  marking.strokeStyle = '#b2bdc7';
  marking.lineWidth = 7;
  marking.beginPath();
  marking.moveTo(28, 226);
  marking.lineTo(142, 32);
  marking.lineTo(165, 32);
  marking.stroke();
  marking.fillStyle = '#b2bdc7';
  marking.font = 'bold 34px monospace';
  marking.fillText('FR-07', 24, 182);
  marking.font = 'bold 15px monospace';
  marking.fillText('FLEET RANGE', 24, 207);
  const markingTexture = new THREE.CanvasTexture(markingCanvas);
  markingTexture.colorSpace = THREE.SRGBColorSpace;
  const markingMat = new THREE.MeshBasicMaterial({
    map: markingTexture,
    transparent: true,
    side: THREE.DoubleSide,
    depthWrite: false,
  });
  for (const side of [-1, 1]) {
    const decal = new THREE.Mesh(new THREE.PlaneGeometry(0.78, 1.12), markingMat);
    decal.position.set(side * 0.075, 2.82, 5.34);
    decal.rotation.y = side * Math.PI / 2;
    group.add(decal);
  }

  // Leading-edge cooling scoop bullet fairing at base of vertical tail (seen in side & rear views)
  const finBaseFairing = new THREE.Mesh(new THREE.BoxGeometry(0.32, 0.42, 2.3), skinMat);
  finBaseFairing.position.set(0, 0.95, 3.6);
  group.add(finBaseFairing);
  const finIntake = new THREE.Mesh(
    new THREE.BoxGeometry(0.24, 0.28, 0.14),
    new THREE.MeshStandardMaterial({ color: 0x111316, roughness: 0.9 }),
  );
  finIntake.position.set(0, 0.95, 2.42);
  group.add(finIntake);

  // Tip ECM cap fairing on vertical tail
  const finTipCap = new THREE.Mesh(new THREE.CylinderGeometry(0.08, 0.08, 1.32, 10), darkTrimMat);
  finTipCap.rotation.x = Math.PI / 2;
  finTipCap.position.set(0, 4.08, 6.22);
  group.add(finTipCap);

  // Parachute/APU housing between nozzles right beneath rudder trailing edge
  const chutePod = new THREE.Mesh(new THREE.CylinderGeometry(0.18, 0.24, 1.9, 12), skinMat);
  chutePod.rotation.x = Math.PI / 2;
  chutePod.position.set(0, 0.62, 6.05);
  group.add(chutePod);

  // Animated rudder
  const rudder = new THREE.Group();
  rudder.position.set(0, 2.25, 6.12);
  const rudderBlade = new THREE.Mesh(new THREE.BoxGeometry(0.09, 2.65, 0.65), darkTrimMat);
  rudderBlade.rotation.x = -0.35;
  rudderBlade.position.set(0, 0.15, 0.35);
  rudder.add(rudderBlade);
  group.add(rudder);

  // 7. ORDNANCE MATCHING THE 6 UPLOADED IMAGES
  // Wingtip EW/ECM pods on both wingtips
  for (const s of [-1, 1]) {
    const pod = new THREE.Group();
    pod.position.set(s * 5.58, -0.18, 3.25);
    const body = new THREE.Mesh(new THREE.CylinderGeometry(0.145, 0.145, 2.25, 12), skinMat);
    body.rotation.x = Math.PI / 2;
    const tipF = new THREE.Mesh(new THREE.ConeGeometry(0.145, 0.42, 12), darkTrimMat);
    tipF.rotation.x = -Math.PI / 2;
    tipF.position.z = -1.32;
    const tipR = new THREE.Mesh(new THREE.ConeGeometry(0.145, 0.38, 12), darkTrimMat);
    tipR.rotation.x = Math.PI / 2;
    tipR.position.z = 1.3;
    pod.add(body, tipF, tipR);
    group.add(pod);

    // Outer underwing missile pylon + sleek Meteor/AMRAAM missile
    const pylon = new THREE.Mesh(new THREE.BoxGeometry(0.09, 0.46, 2.15), darkTrimMat);
    pylon.position.set(s * 4.22, -0.44, 2.55);
    group.add(pylon);
    const missile = buildMissle(skinMat, darkTrimMat, radomeMat);
    missile.position.set(s * 4.22, -0.78, 2.48);
    group.add(missile);

    // Twin side-by-side under-fuselage supersonic drop tanks
    const tank = buildDropTank(skinMat, darkTrimMat);
    tank.position.set(s * 0.92, -1.16, 0.42);
    group.add(tank);
  }

  // Centerline sensor/cannon pod ahead of the twin drop tanks (visible in bottom view)
  const centerPod = new THREE.Mesh(new THREE.CylinderGeometry(0.13, 0.15, 1.85, 10), darkTrimMat);
  centerPod.rotation.x = Math.PI / 2;
  centerPod.position.set(0, -1.14, -1.25);
  group.add(centerPod);

  // 8. TWIN EUROJET EJ200 EXHAUST NOZZLES + ANIMATED PETALS + SHOCK-DIAMOND AFTERBURNERS
  const nozzlePetalsL: THREE.Mesh[] = [];
  const nozzlePetalsR: THREE.Mesh[] = [];
  const glowCores: THREE.Mesh[] = [];
  const shockPlumes: THREE.Mesh[] = [];
  const innerPlumes: THREE.Mesh[] = [];
  const nozzleAnchors: THREE.Object3D[] = [];

  const plumeMat = new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    blending: THREE.AdditiveBlending,
    side: THREE.DoubleSide,
    toneMapped: false,
    uniforms: {
      uTime: { value: 0 },
      uPower: { value: 0.5 },
      uAB: { value: 0 },
    },
    vertexShader: /* glsl */ `
      varying vec2 vUv;
      varying vec3 vNormal;
      varying vec3 vView;
      void main() {
        vUv = uv;
        vec4 wp = modelMatrix * vec4(position, 1.0);
        vNormal = normalize(mat3(modelMatrix) * normal);
        vView = normalize(cameraPosition - wp.xyz);
        gl_Position = projectionMatrix * viewMatrix * wp;
      }
    `,
    fragmentShader: /* glsl */ `
      uniform float uTime;
      uniform float uPower;
      uniform float uAB;
      varying vec2 vUv;
      varying vec3 vNormal;
      varying vec3 vView;
      void main() {
        // vUv.y = 1 near nozzle exit, 0 at plume tail
        float t = 1.0 - vUv.y;
        float core = pow(abs(dot(vNormal, vView)), 0.75);
        float flicker = 0.88 + 0.12 * sin(uTime * 68.0 + t * 18.0);
        // Repeating Mach shock diamond nodes along afterburner cone
        float diamonds = pow(max(0.0, cos(t * 28.0 - uTime * 22.0)), 6.0) * (1.0 - t) * uAB;

        vec3 blueCore = vec3(0.45, 0.78, 1.85);
        vec3 amberTail = vec3(2.4, 0.85, 0.18);
        vec3 whiteHot = vec3(2.8, 2.6, 2.2);

        vec3 col = mix(blueCore, amberTail, smoothstep(0.08, 0.65, t));
        col = mix(col, whiteHot, diamonds * 0.85);
        float fade = smoothstep(0.0, 0.12, t) * pow(1.0 - t, 1.65);
        float alpha = fade * core * flicker * (0.28 + uPower * 0.68 + uAB * 0.72);
        gl_FragColor = vec4(col * alpha * 1.45, alpha);
      }
    `,
  });

  const makeNozzle = (side: number, petalsOut: THREE.Mesh[]) => {
    const ng = new THREE.Group();
    ng.position.set(side * 0.56, 0.02, 6.2);

    // Titanium shroud ring
    const shroud = new THREE.Mesh(new THREE.CylinderGeometry(0.51, 0.45, 0.65, 20, 1, true), titaniumMat);
    shroud.rotation.x = Math.PI / 2;
    shroud.position.z = 0.25;
    ng.add(shroud);

    // 12 articulated converging/diverging exhaust petals
    const petalGeo = new THREE.BoxGeometry(0.21, 0.04, 0.82);
    for (let i = 0; i < 12; i++) {
      const ang = (i / 12) * Math.PI * 2;
      const p = new THREE.Mesh(petalGeo, titaniumMat);
      p.position.set(Math.cos(ang) * 0.42, Math.sin(ang) * 0.42, 0.62);
      p.rotation.z = ang + Math.PI / 2;
      ng.add(p);
      petalsOut.push(p);
    }

    // Incandescent inner turbine flameholder glow disc
    const core = new THREE.Mesh(
      new THREE.CircleGeometry(0.36, 18),
      new THREE.MeshBasicMaterial({ color: 0xffa64d, toneMapped: false }),
    );
    core.position.z = 0.28;
    ng.add(core);
    glowCores.push(core);

    // Outer volumetric flame plume + tight inner shock diamond cone
    const outerPlume = new THREE.Mesh(new THREE.CylinderGeometry(0.41, 0.04, 6.2, 18, 12, true), plumeMat);
    outerPlume.rotation.x = -Math.PI / 2;
    outerPlume.position.z = 3.65;
    ng.add(outerPlume);
    shockPlumes.push(outerPlume);

    const innerPlume = new THREE.Mesh(new THREE.CylinderGeometry(0.24, 0.03, 3.6, 14, 8, true), plumeMat);
    innerPlume.rotation.x = -Math.PI / 2;
    innerPlume.position.z = 2.35;
    ng.add(innerPlume);
    innerPlumes.push(innerPlume);

    const anchor = new THREE.Object3D();
    anchor.position.set(0, 0, 1.0);
    ng.add(anchor);
    nozzleAnchors.push(anchor);

    group.add(ng);
  };
  makeNozzle(-1, nozzlePetalsL);
  makeNozzle(1, nozzlePetalsR);

  // Dynamic point light behind twin nozzles illuminates fuselage tail & ocean/runway below
  const burnerLight = new THREE.PointLight(0xff8a30, 0, 48, 1.6);
  burnerLight.position.set(0, 0.0, 8.2);
  group.add(burnerLight);

  // 9. RETRACTABLE TRICYCLE LANDING GEAR
  const gearGroup = new THREE.Group();
  const tireMat = new THREE.MeshStandardMaterial({ color: 0x1a1c1f, roughness: 0.9, metalness: 0.1 });
  const strutMat = new THREE.MeshStandardMaterial({ color: 0xc2c8ce, roughness: 0.35, metalness: 0.85 });

  const makeWheel = (r: number, w: number) => {
    const wheel = new THREE.Mesh(new THREE.CylinderGeometry(r, r, w, 14), tireMat);
    wheel.rotation.z = Math.PI / 2;
    return wheel;
  };
  const noseStrut = new THREE.Mesh(new THREE.CylinderGeometry(0.055, 0.05, 1.25, 8), strutMat);
  noseStrut.position.set(0, -1.35, -4.35);
  const noseWheel = makeWheel(0.24, 0.18);
  noseWheel.position.set(0, -1.92, -4.35);
  gearGroup.add(noseStrut, noseWheel);

  for (const s of [-1, 1]) {
    const mainStrut = new THREE.Mesh(new THREE.CylinderGeometry(0.075, 0.065, 1.38, 8), strutMat);
    mainStrut.position.set(s * 1.95, -1.28, 1.65);
    const mainWheel = makeWheel(0.36, 0.25);
    mainWheel.position.set(s * 1.95, -1.88, 1.65);
    gearGroup.add(mainStrut, mainWheel);
  }
  group.add(gearGroup);

  // Volumetric nose landing light cone when gear is down
  const landingLightCone = new THREE.Mesh(
    new THREE.ConeGeometry(4.5, 42, 16, 1, true),
    new THREE.MeshBasicMaterial({
      color: 0xfff4d6,
      transparent: true,
      opacity: 0.09,
      blending: THREE.AdditiveBlending,
      depthWrite: false,
      side: THREE.DoubleSide,
    }),
  );
  landingLightCone.rotation.x = Math.PI / 2 + 0.12;
  landingLightCone.position.set(0, -1.5, -25.4);
  group.add(landingLightCone);

  // 10. EMISSIVE NAVIGATION & ANTI-COLLISION STROBE LIGHTS
  const navGlow = (color: number, x: number, y: number, z: number, scale: number) => {
    const sp = new THREE.Sprite(
      new THREE.SpriteMaterial({
        map: glowTex,
        color,
        blending: THREE.AdditiveBlending,
        transparent: true,
        depthWrite: false,
        opacity: 0.9,
      }),
    );
    sp.position.set(x, y, z);
    sp.scale.set(scale, scale, 1);
    group.add(sp);
    return sp;
  };
  navGlow(0xff2222, -5.58, -0.18, 2.9, 1.45); // port red
  navGlow(0x22ff66, 5.58, -0.18, 2.9, 1.45); // starboard green
  navGlow(0xffffff, 0, 4.08, 6.88, 1.15); // tail white
  const strobeTop = navGlow(0xff3b22, 0, 4.18, 6.22, 2.2);
  const strobeSpine = navGlow(0xff3b22, 0, 1.05, 0.2, 1.9);

  // 11. OVER-WING G-INDUCED VAPOR CONDENSATION SHEETS (transonic/high-G vortex cloud over delta roots)
  const vaporMat = new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    side: THREE.DoubleSide,
    uniforms: {
      uTime: { value: 0 },
      uIntensity: { value: 0 },
    },
    vertexShader: /* glsl */ `
      varying vec2 vUv;
      void main() {
        vUv = uv;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
      }
    `,
    fragmentShader: /* glsl */ `
      uniform float uTime;
      uniform float uIntensity;
      varying vec2 vUv;
      float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
      float noise(vec2 p) {
        vec2 i = floor(p), f = fract(p);
        f = f * f * (3.0 - 2.0 * f);
        return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
      }
      void main() {
        float n = noise(vUv * vec2(7.0, 4.5) - vec2(0.0, uTime * 7.5)) * 0.65
                + noise(vUv * vec2(14.0, 9.0) - vec2(0.0, uTime * 11.5)) * 0.35;
        float mask = sin(vUv.x * 3.14159) * smoothstep(0.0, 0.25, vUv.y) * smoothstep(1.0, 0.25, vUv.y);
        float alpha = mask * smoothstep(0.28, 0.85, n) * uIntensity * 0.65;
        gl_FragColor = vec4(vec3(0.95, 0.97, 1.0), alpha);
      }
    `,
  });
  for (const s of [-1, 1]) {
    const sheet = new THREE.Mesh(new THREE.PlaneGeometry(3.4, 4.6, 8, 8), vaporMat);
    sheet.rotation.x = -Math.PI / 2;
    sheet.rotation.z = s * -0.45;
    sheet.position.set(s * 2.55, 0.24, 1.15);
    group.add(sheet);
  }

  // Reference anchor nodes for wingtip & canard vapor ribbons
  const tipL = new THREE.Object3D();
  tipL.position.set(-5.58, -0.18, 4.45);
  const tipR = new THREE.Object3D();
  tipR.position.set(5.58, -0.18, 4.45);
  const cTipL = new THREE.Object3D();
  cTipL.position.set(-1.95, -0.42, -4.65);
  const cTipR = new THREE.Object3D();
  cTipR.position.set(1.95, -0.42, -4.65);
  group.add(tipL, tipR, cTipL, cTipR);

  let gearDeploy = 0;

  const update = (
    time: number,
    throttle: number,
    fuel: number,
    alphaDeg: number,
    gLoad: number,
    pitchInput: number,
    rollInput: number,
    yawInput: number,
    gearDown: boolean,
    mach: number,
  ) => {
    const active = fuel > 0 && throttle > 0.02;
    const ab = active && throttle > 0.9 ? THREE.MathUtils.clamp((throttle - 0.9) / 0.1, 0, 1) : 0;
    const pwr = active ? throttle : 0;

    // Animated flight control surfaces
    const canardDefl = THREE.MathUtils.clamp(-pitchInput * 0.34 - alphaDeg * 0.012, -0.42, 0.35);
    canardL.rotation.x = canardDefl;
    canardR.rotation.x = canardDefl;
    elevonL.rotation.x = THREE.MathUtils.clamp(pitchInput * 0.26 - rollInput * 0.32, -0.45, 0.45);
    elevonR.rotation.x = THREE.MathUtils.clamp(pitchInput * 0.26 + rollInput * 0.32, -0.45, 0.45);
    rudder.rotation.y = THREE.MathUtils.clamp(yawInput * 0.36, -0.42, 0.42);

    // Smooth gear deploy/retract animation
    const gTarget = gearDown ? 1 : 0;
    gearDeploy += (gTarget - gearDeploy) * 0.08;
    gearGroup.visible = gearDeploy > 0.03;
    gearGroup.position.y = (1 - gearDeploy) * 1.45;
    landingLightCone.visible = gearDeploy > 0.65;

    // Articulated nozzle petals open wider under afterburner
    const petalOpen = 0.06 - ab * 0.18;
    for (const p of nozzlePetalsL) p.rotation.x = petalOpen;
    for (const p of nozzlePetalsR) p.rotation.x = petalOpen;

    // Afterburner plumes & incandescent turbine glow
    plumeMat.uniforms.uTime.value = time;
    plumeMat.uniforms.uPower.value = pwr;
    plumeMat.uniforms.uAB.value = ab;
    const plumeScale = 0.35 + pwr * 0.55 + ab * 0.95;
    const flicker = 0.94 + 0.06 * Math.sin(time * 55);
    for (const pl of shockPlumes) {
      pl.visible = active;
      const lenS = plumeScale * flicker;
      pl.scale.set(0.88 + ab * 0.22, lenS, 0.88 + ab * 0.22);
      pl.position.z = 0.62 + 3.05 * lenS;
    }
    for (const ip of innerPlumes) {
      ip.visible = active;
      const lenI = (0.3 + ab * 1.15) * flicker;
      ip.scale.set(0.85 + ab * 0.18, lenI, 0.85 + ab * 0.18);
      ip.position.z = 0.62 + 1.75 * lenI;
    }
    for (const core of glowCores) {
      const m = core.material as THREE.MeshBasicMaterial;
      if (!active) {
        m.color.setRGB(0.06, 0.05, 0.05);
      } else {
        m.color.setRGB(1.0 + ab * 1.6, 0.35 + pwr * 0.4 + ab * 0.85, 0.08 + ab * 1.15);
      }
    }

    burnerLight.intensity = active ? (0.8 + pwr * 1.4 + ab * 7.5) * flicker : 0;
    burnerLight.color.setRGB(1.0, 0.52 + ab * 0.25, 0.22 + ab * 0.48);

    // Anti-collision strobe pulses (double-blink aviation pattern)
    const cycle = (time * 1.1) % 1;
    const blink = (cycle < 0.07 || (cycle > 0.14 && cycle < 0.21)) ? 1 : 0;
    strobeTop.material.opacity = 0.1 + blink * 0.95;
    strobeSpine.material.opacity = 0.05 + blink * 0.85;
    const sc = 1.1 + blink * 2.2;
    strobeTop.scale.set(sc, sc, 1);
    strobeSpine.scale.set(sc * 0.85, sc * 0.85, 1);

    // Over-wing condensation sheet intensity driven by real aero G, AoA & transonic Mach
    const gFactor = THREE.MathUtils.clamp((Math.abs(gLoad) - 2.8) / 4.2, 0, 1);
    const aFactor = THREE.MathUtils.clamp((Math.abs(alphaDeg) - 8.5) / 10.0, 0, 1);
    const mFactor = THREE.MathUtils.clamp(1.0 - Math.abs(mach - 0.96) * 4.5, 0, 1) * 0.65;
    vaporMat.uniforms.uTime.value = time;
    vaporMat.uniforms.uIntensity.value = Math.max(gFactor, aFactor * 0.85, mFactor);
  };

  return {
    group,
    canardL,
    canardR,
    elevonL,
    elevonR,
    rudder,
    gearGroup,
    nozzlePetalsL,
    nozzlePetalsR,
    burnerLight,
    landingLightCone,
    leftNozzleWorld: (out) => nozzleAnchors[0].getWorldPosition(out),
    rightNozzleWorld: (out) => nozzleAnchors[1].getWorldPosition(out),
    wingtipLWorld: (out) => tipL.getWorldPosition(out),
    wingtipRWorld: (out) => tipR.getWorldPosition(out),
    canardLWorld: (out) => cTipL.getWorldPosition(out),
    canardRWorld: (out) => cTipR.getWorldPosition(out),
    update,
  };
}

// Distinct hostile fighter jet (crimson/charcoal stealth interceptor with glowing red/amber burners)
export function createEnemyJet(model: 'ace' | 'recon' | 'strike' | 'stealth'): THREE.Group {
  const g = new THREE.Group();
  const hullColor = model === 'stealth' ? 0x1e202c : model === 'recon' ? 0x2a2f38 : 0x2c2424;
  const trimColor = model === 'stealth' ? 0xff2868 : 0xff3b2f;

  const hullMat = new THREE.MeshStandardMaterial({
    color: hullColor,
    roughness: model === 'stealth' ? 0.35 : 0.48,
    metalness: model === 'stealth' ? 0.72 : 0.52,
  });
  const trimMat = new THREE.MeshStandardMaterial({
    color: trimColor,
    emissive: trimColor,
    emissiveIntensity: 0.9,
    roughness: 0.35,
    toneMapped: false,
  });
  const canopyMat = new THREE.MeshStandardMaterial({
    color: 0x3b0b12,
    emissive: 0x6b121c,
    emissiveIntensity: 0.45,
    roughness: 0.1,
    metalness: 0.9,
  });

  // Fuselage + nose
  const body = new THREE.Mesh(
    buildLoftedFuselage(
      [
        { z: -7.8, rx: 0.04, ryTop: 0.04, ryBot: 0.04, yOff: 0 },
        { z: -4.2, rx: 0.95, ryTop: 0.52, ryBot: 0.42, yOff: 0.02, sq: 0.55 },
        { z: 1.5, rx: 1.25, ryTop: 0.62, ryBot: 0.48, yOff: 0, sq: 0.65 },
        { z: 5.8, rx: 1.15, ryTop: 0.55, ryBot: 0.45, yOff: 0, sq: 0.65 },
      ],
      18,
    ),
    hullMat,
  );
  g.add(body);

  // Broad diamond/stealth delta wings
  for (const s of [-1, 1]) {
    const w = new THREE.Mesh(
      buildAirfoilPanel(
        [
          [0.85, -2.5, 6.2],
          [3.6, 0.2, 3.6],
          [6.1, 2.5, 1.35],
        ],
        0.045,
        8,
        s,
      ),
      hullMat,
    );
    w.position.y = -0.1;
    g.add(w);

    // Wingtip glowing crimson ID stripe for sharp visual readability against terrain/sky
    const tip = new THREE.Mesh(new THREE.BoxGeometry(0.18, 0.14, 1.85), trimMat);
    tip.position.set(s * 6.08, -0.08, 3.15);
    g.add(tip);

    // Canted twin vertical tails (Su-57 / MiG style hostile silhouette!)
    const vt = new THREE.Mesh(new THREE.BoxGeometry(0.12, 2.5, 2.1), hullMat);
    vt.position.set(s * 1.15, 1.15, 4.45);
    vt.rotation.z = s * -0.34;
    vt.rotation.x = 0.25;
    g.add(vt);

    // Glowing twin red/orange afterburner plumes
    const pl = new THREE.Mesh(
      new THREE.ConeGeometry(0.36, 4.8, 10),
      new THREE.MeshBasicMaterial({
        color: model === 'stealth' ? 0xff4288 : 0xff6222,
        transparent: true,
        opacity: 0.85,
        blending: THREE.AdditiveBlending,
        depthWrite: false,
        toneMapped: false,
      }),
    );
    pl.rotation.x = Math.PI / 2;
    pl.position.set(s * 0.58, 0, 8.2);
    g.add(pl);
  }

  const canopy = new THREE.Mesh(new THREE.SphereGeometry(0.55, 12, 8), canopyMat);
  canopy.scale.set(0.95, 0.72, 2.9);
  canopy.position.set(0, 0.58, -3.5);
  g.add(canopy);

  return g;
}

export function createWingmanJet(): THREE.Group {
  const jet = createEnemyJet('recon');
  jet.traverse((node) => {
    if (!(node instanceof THREE.Mesh)) return;
    const materials = Array.isArray(node.material) ? node.material : [node.material];
    for (const material of materials) {
      if (!(material instanceof THREE.MeshStandardMaterial)) continue;
      if (material.color.getHex() === 0xff3b2f) {
        material.color.setHex(0x54d8ff);
        material.emissive.setHex(0x12506b);
      } else if (material.color.getHex() === 0x2a2f38) {
        material.color.setHex(0x526576);
      } else if (material.color.getHex() === 0x3b0b12) {
        material.color.setHex(0x142a36);
        material.emissive.setHex(0x07141d);
      }
    }
  });
  return jet;
}
