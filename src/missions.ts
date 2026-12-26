import * as THREE from 'three';

export type MapId = 'canyon' | 'azure' | 'dune' | 'skyline';

export type DefenseKind = 'sam' | 'aaa' | 'radar' | 'destroyer' | 'ciws';

export interface DefenseDef {
  id: string;
  label: string;
  kind: DefenseKind;
  x: number;
  z: number;
  range: number; // engagement radius in meters
  fireInterval: number;
  yOffset?: number; // extra height (e.g., rooftop SAM)
  patrolZ?: number; // for patrolling destroyer
  patrolSpeed?: number;
}

export interface EnemyDef {
  id: string;
  callsign: string;
  model: 'ace' | 'recon' | 'strike' | 'stealth';
  hp: number;
  speed: number;
  waypoints: Array<[number, number, number]>; // [x, y, z]
  scrambleFromRunway?: boolean;
}

export interface MissionDef {
  id: MapId;
  code: string;
  mapName: string;
  missionName: string;
  theater: string;
  theme: {
    sunDir: THREE.Vector3;
    sunColor: number;
    fogColor: number;
    skyColor: number;
    sunInt: number;
    hemiInt: number;
    fogDensity: number;
    exposure: number;
    // Tactical map accent colors matching reference uploads
    uiAccent: string;
    uiAccent2: string;
    gridColor: string;
    mapBg: string;
    friendlyTrail: string;
    enemyColor: string;
  };
  seaLevel: number;
  hasWater: boolean;
  waterShallow: number;
  waterDeep: number;
  spawn: { x: number; y: number; z: number; headingDeg: number; speed: number; gear: boolean };
  escapeZ: number; // northern boundary where fleeing enemies escape
  defenses: DefenseDef[];
  enemies: EnemyDef[];
  objectives: [string, string, string];
  maskHint: string;
  briefing: string;
  threatLevel: 'HIGH' | 'CRITICAL';
}

export const MISSIONS: MissionDef[] = [
  // 1. IRON RIDGE CANYON — Operation Silent Gorge
  {
    id: 'canyon',
    code: '01',
    mapName: 'Iron Ridge Canyon',
    missionName: 'Operation Silent Gorge',
    theater: 'GRID SECTOR 04-B',
    theme: {
      sunDir: new THREE.Vector3(-0.72, 0.24, -0.65).normalize(),
      sunColor: 0xffd0a0,
      fogColor: 0x62707d,
      skyColor: 0x243448,
      sunInt: 2.5,
      hemiInt: 1.05,
      fogDensity: 0.000125,
      exposure: 1.08,
      uiAccent: '#48c8ff',
      uiAccent2: '#88e2ff',
      gridColor: 'rgba(130,175,210,0.22)',
      mapBg: '#171f27',
      friendlyTrail: '#3ec6ff',
      enemyColor: '#ff4238',
    },
    seaLevel: -55, // shallow canyon river running along ravine floor
    hasWater: true,
    waterShallow: 0x1e4a56,
    waterDeep: 0x102833,
    spawn: { x: -450, y: 260, z: 3400, headingDeg: 0, speed: 205, gear: false },
    escapeZ: -4600,
    defenses: [
      { id: 'sam-1', label: 'SAM-1', kind: 'sam', x: -1350, z: 850, range: 1750, fireInterval: 7.5 },
      { id: 'sam-2', label: 'SAM-2', kind: 'sam', x: 1450, z: -1350, range: 1750, fireInterval: 7.5 },
      { id: 'aaa-1', label: 'AAA-N', kind: 'aaa', x: -620, z: -2650, range: 1150, fireInterval: 0.22 },
      { id: 'aaa-2', label: 'AAA-S', kind: 'aaa', x: 780, z: 2250, range: 1100, fireInterval: 0.24 },
    ],
    enemies: [
      {
        id: 'ace-1',
        callsign: 'BOGEY-01',
        model: 'ace',
        hp: 100,
        speed: 145,
        waypoints: [
          [-260, 220, 1700],
          [320, 210, 450],
          [-280, 240, -1050],
          [260, 260, -2450],
          [0, 320, -4900],
        ],
      },
      {
        id: 'ace-2',
        callsign: 'BOGEY-02',
        model: 'ace',
        hp: 100,
        speed: 140,
        waypoints: [
          [-60, 260, 1950],
          [480, 230, 720],
          [-120, 260, -820],
          [410, 280, -2200],
          [140, 340, -4900],
        ],
      },
    ],
    objectives: [
      'Stay below ridge height (< 400m) to mask from SAM locks',
      'Evade or neutralize ridge AAA turrets guarding canyon exits',
      'Intercept both Red Ace fighters before the northern pass',
    ],
    maskHint: 'RIDGE MASK < 400m',
    briefing:
      'Steep mountain ridges and narrow winding canyon corridors provide natural radar masking. Pursue two fleeing Red Ace interceptors along the ravine floor before they clear the northern pass.',
    threatLevel: 'HIGH',
  },

  // 2. OPERATION AZURE — Operation Blue Horizon
  {
    id: 'azure',
    code: '02',
    mapName: 'Operation Azure',
    missionName: 'Operation Blue Horizon',
    theater: 'ARCHIPELAGO GRID-AZ-04',
    theme: {
      sunDir: new THREE.Vector3(-0.62, 0.38, -0.68).normalize(),
      sunColor: 0xffe4b8,
      fogColor: 0x6c96bf,
      skyColor: 0x164a85,
      sunInt: 2.8,
      hemiInt: 1.2,
      fogDensity: 0.000075,
      exposure: 1.0,
      uiAccent: '#38f0ff',
      uiAccent2: '#8af8ff',
      gridColor: 'rgba(65,185,235,0.22)',
      mapBg: '#0b1e33',
      friendlyTrail: '#3ef5ff',
      enemyColor: '#ff5244',
    },
    seaLevel: 0,
    hasWater: true,
    waterShallow: 0x0b7a80,
    waterDeep: 0x05284c,
    spawn: { x: -1650, y: 120, z: 3250, headingDeg: -34, speed: 210, gear: false },
    escapeZ: -4900,
    defenses: [
      { id: 'sam-az1', label: 'HQ-9 WEST', kind: 'sam', x: -2450, z: 100, range: 2150, fireInterval: 7.0 },
      { id: 'sam-az2', label: 'ISLAND-02', kind: 'sam', x: 2550, z: -2100, range: 2150, fireInterval: 7.2 },
      { id: 'sam-az3', label: 'SAM SOUTH', kind: 'sam', x: 2450, z: 1750, range: 1900, fireInterval: 7.4 },
      {
        id: 'ddg-1',
        label: 'RADAR DDG',
        kind: 'destroyer',
        x: 1150,
        z: 350,
        range: 1950,
        fireInterval: 6.5,
        patrolZ: 1250,
        patrolSpeed: 22,
      },
    ],
    enemies: [
      {
        id: 'recon-1',
        callsign: 'FELON-LEAD',
        model: 'recon',
        hp: 120,
        speed: 158,
        waypoints: [
          [-250, 320, 1250],
          [380, 290, -200],
          [1100, 310, -1950],
          [850, 350, -3700],
          [500, 380, -5200],
        ],
      },
      {
        id: 'recon-2',
        callsign: 'FELON-02',
        model: 'recon',
        hp: 90,
        speed: 150,
        waypoints: [
          [-550, 260, 1500],
          [150, 280, -350],
          [750, 280, -2100],
          [400, 340, -3900],
          [150, 360, -5200],
        ],
      },
    ],
    objectives: [
      'Skim low (< 160m) between overlapping island SAM rings',
      'Disable the patrolling eastern radar destroyer',
      'Shoot down the lead recon jet before the northern umbrella',
    ],
    maskHint: 'SEA SKIM < 160m',
    briefing:
      'Launch past CSG-7 carrier group across open water. Overlapping island SAM domes and a patrolling radar destroyer guard the archipelago channel—intercept the fleeing recon wing.',
    threatLevel: 'CRITICAL',
  },

  // 3. CRIMSON DUNE — Operation Scorched Talon
  {
    id: 'dune',
    code: '03',
    mapName: 'Crimson Dune',
    missionName: 'Operation Scorched Talon',
    theater: 'SECTOR 4 // AIRBASE KADISH',
    theme: {
      sunDir: new THREE.Vector3(-0.82, 0.22, -0.53).normalize(),
      sunColor: 0xffb36b,
      fogColor: 0xc98b5b,
      skyColor: 0x4c5f7c,
      sunInt: 3.1,
      hemiInt: 1.0,
      fogDensity: 0.000105,
      exposure: 1.02,
      uiAccent: '#48c8ff',
      uiAccent2: '#ffb866',
      gridColor: 'rgba(255,168,85,0.22)',
      mapBg: '#2c1910',
      friendlyTrail: '#40d0ff',
      enemyColor: '#ff4b3a',
    },
    seaLevel: -120,
    hasWater: false,
    waterShallow: 0x4a3020,
    waterDeep: 0x2c1b12,
    spawn: { x: -2550, y: 210, z: 2550, headingDeg: -65, speed: 205, gear: false },
    escapeZ: -4700,
    defenses: [
      { id: 'rad-1', label: 'RADAR-W', kind: 'radar', x: -1650, z: 650, range: 1750, fireInterval: 99 },
      { id: 'rad-2', label: 'RADAR-E', kind: 'radar', x: -350, z: -1550, range: 1750, fireInterval: 99 },
      { id: 'aaa-d1', label: 'AAA-01', kind: 'aaa', x: -1150, z: -120, range: 1250, fireInterval: 0.22 },
      { id: 'aaa-d2', label: 'AAA-02', kind: 'aaa', x: 1650, z: 1250, range: 1250, fireInterval: 0.22 },
      { id: 'sam-d1', label: 'SAM-04', kind: 'sam', x: 1850, z: 250, range: 1850, fireInterval: 7.2 },
    ],
    enemies: [
      {
        id: 'str-1',
        callsign: 'BANDIT-01',
        model: 'strike',
        hp: 105,
        speed: 142,
        scrambleFromRunway: true,
        waypoints: [
          [1450, 90, 900],
          [850, 320, -250],
          [1200, 620, -1850],
          [600, 950, -3400],
          [400, 1250, -5000],
        ],
      },
      {
        id: 'str-2',
        callsign: 'BANDIT-02',
        model: 'strike',
        hp: 95,
        speed: 136,
        scrambleFromRunway: true,
        waypoints: [
          [1550, 60, 1150],
          [1250, 290, 0],
          [1650, 560, -1600],
          [950, 880, -3200],
          [700, 1200, -5000],
        ],
      },
    ],
    objectives: [
      'Blind western mobile radar domes using mesa cover',
      'Intercept scrambling strike fighters below cruising altitude',
      'Destroy perimeter AAA batteries guarding Airbase Kadish',
    ],
    maskHint: 'MESA COVER',
    briefing:
      'An enemy strike squadron is scrambling from the hidden desert runway at Airbase Kadish. Mask behind the western sandstone mesas, catch the bandits climbing out, and silence perimeter AAA.',
    threatLevel: 'HIGH',
  },

  // 4. MIDNIGHT SKYLINE — Operation Neon Viper
  {
    id: 'skyline',
    code: '04',
    mapName: 'Midnight Skyline',
    missionName: 'Operation Neon Viper',
    theater: 'METROPLEX COASTAL SECTOR',
    theme: {
      sunDir: new THREE.Vector3(-0.45, 0.08, -0.89).normalize(),
      sunColor: 0x6ea8ff,
      fogColor: 0x0c1326,
      skyColor: 0x040712,
      sunInt: 0.75,
      hemiInt: 0.55,
      fogDensity: 0.00014,
      exposure: 1.32,
      uiAccent: '#3dffb4',
      uiAccent2: '#b366ff',
      gridColor: 'rgba(65,245,255,0.16)',
      mapBg: '#090d16',
      friendlyTrail: '#3dffb4',
      enemyColor: '#ff3b5c',
    },
    seaLevel: 0,
    hasWater: true,
    waterShallow: 0x0e2a4a,
    waterDeep: 0x040a18,
    spawn: { x: -1750, y: 270, z: 2650, headingDeg: -38, speed: 200, gear: false },
    escapeZ: -4900,
    defenses: [
      { id: 'sam-n1', label: 'NEST-01', kind: 'sam', x: 350, z: -250, range: 1550, fireInterval: 7.4, yOffset: 245 },
      { id: 'sam-n2', label: 'NEST-02', kind: 'sam', x: -850, z: -1350, range: 1550, fireInterval: 7.6, yOffset: 265 },
      { id: 'sam-n3', label: 'NEST-03', kind: 'sam', x: 1150, z: -1750, range: 1500, fireInterval: 7.4, yOffset: 225 },
      { id: 'ciws-1', label: 'HARBOR CIWS', kind: 'ciws', x: 1550, z: 1200, range: 1350, fireInterval: 0.16, yOffset: 24 },
    ],
    enemies: [
      {
        id: 'stealth-1',
        callsign: 'SU-57 ADV',
        model: 'stealth',
        hp: 160,
        speed: 155,
        waypoints: [
          [-620, 210, 1250],
          [-80, 195, 250],
          [620, 185, -800],
          [1250, 175, -1950],
          [2350, 160, -2950],
          [2950, 180, -4950],
        ],
      },
    ],
    objectives: [
      'Hold lock on the stealth prototype weaving downtown',
      'Evade rooftop SAM rings with flares [F] & harbor dives',
      'Force the engagement over open water to neutralize',
    ],
    maskHint: 'URBAN COVER / FLARE [F]',
    briefing:
      'A hostile stealth prototype is darting through the illuminated skyscrapers of Metroplex at night. Stay sharp through rooftop SAM domes, flare incoming missiles, and finish the target over the bay.',
    threatLevel: 'CRITICAL',
  },
];

export function getMission(id: MapId): MissionDef {
  return MISSIONS.find((m) => m.id === id) ?? MISSIONS[0];
}
