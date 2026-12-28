import { Quaternion, Vector3 } from 'three';

export const DT = 1 / 120, G = 9.81, KT = 1.94384, DEG = Math.PI / 180;
export const TUNE = {
  emptyMass: 8600, fuel: 2800, area: 30, span: 10,
  clPerDeg: 0.092, cd0: 0.02, k: 0.13,
  thrustMil: 76000, thrustAB: 127000, burnMil: 1.1, burnAB: 4,
};
export interface Input { pitch: number; roll: number; yaw: number; override: boolean }
export interface State {
  pos: Vector3; vel: Vector3; quat: Quaternion; rates: Vector3;
  fuel: number; throttle: number; thrust: number; gear: boolean; crashed: boolean;
  landed: boolean; alpha: number; g: number; mach: number;
}
export function createState(alt: number, speed: number): State {
  return {
    pos: new Vector3(0, alt, 0), vel: new Vector3(0, 0, -speed), quat: new Quaternion(), rates: new Vector3(),
    fuel: TUNE.fuel, throttle: speed ? 0.9 : 0, thrust: speed ? TUNE.thrustMil : 0,
    gear: speed === 0, crashed: false, landed: speed === 0, alpha: 0, g: 1, mach: 0,
  };
}
const clamp = (v: number, a: number, b: number) => Math.min(b, Math.max(a, v));
function table(x: number, t: ReadonlyArray<readonly [number, number]>): number {
  if (x <= t[0][0]) return t[0][1];
  for (let i = 1; i < t.length; i++) {
    const [a, va] = t[i - 1], [b, vb] = t[i];
    if (x <= b) return va + ((vb - va) * (x - a)) / (b - a);
  }
  return t[t.length - 1][1];
}
// lift: linear to 17 deg, stall break, then a decaying plateau to 35 deg
export function liftCoef(alphaDeg: number, mach: number): number {
  const peak = 17 * TUNE.clPerDeg;
  const cl = table(Math.abs(alphaDeg), [[0, 0], [17, peak], [20, peak * 0.82], [35, peak * 0.65], [90, 0]]);
  return Math.sign(alphaDeg) * cl * table(mach, [[0, 1], [0.8, 1.05], [1.05, 0.95], [2, 0.65]]);
}
const waveDrag = (m: number) => table(m, [[0.85, 0], [0.95, 0.012], [1.05, 0.032], [1.4, 0.024], [2, 0.02]]);

const inv = new Quaternion(), dq = new Quaternion();
const vb = new Vector3(), lift = new Vector3(), force = new Vector3(), tmp = new Vector3(), up = new Vector3();

export function step(s: State, inp: Input): void {
  if (s.crashed || s.landed) return;
  const rho = 1.225 * Math.exp(-s.pos.y / 8500);
  const V = s.vel.length();
  const q = 0.5 * rho * V * V;
  const mass = TUNE.emptyMass + s.fuel;
  s.mach = V / Math.max(295, 340 - 0.0041 * s.pos.y);
  vb.copy(s.vel).applyQuaternion(inv.copy(s.quat).invert());
  const alpha = V > 5 ? Math.atan2(-vb.y, -vb.z) : 0;
  const beta = V > 5 ? Math.asin(clamp(vb.x / V, -1, 1)) : 0;
  s.alpha = alpha / DEG;

  const cl = liftCoef(s.alpha, s.mach);
  const cd = TUNE.cd0 + TUNE.k * cl * cl + waveDrag(s.mach) + (s.gear ? 0.025 : 0)
    + Math.max(0, Math.sin(Math.abs(alpha)) - Math.sin(17 * DEG)) * 1.2;
  // ground effect: less induced drag within one wingspan
  const ge = s.pos.y < TUNE.span ? TUNE.k * cl * cl * 0.4 * (1 - s.pos.y / TUNE.span) : 0;
  const L = q * TUNE.area * cl;

  const ab = s.throttle > 0.9;
  const target = s.fuel > 0 ? (ab ? TUNE.thrustAB : TUNE.thrustMil * (s.throttle / 0.9)) : 0;
  s.thrust += (target - s.thrust) * (DT / (5 / 3));
  s.fuel = Math.max(0, s.fuel - (ab ? TUNE.burnAB : TUNE.burnMil * s.throttle) * DT);

  force.set(0, 0, -1).applyQuaternion(s.quat).multiplyScalar(s.thrust * Math.pow(rho / 1.225, 0.7));
  if (V > 1) {
    const dir = tmp.copy(s.vel).divideScalar(V);
    force.addScaledVector(dir, -q * TUNE.area * (cd - ge));
    // lift: perpendicular to velocity, in the plane of symmetry
    lift.set(1, 0, 0).applyQuaternion(s.quat).cross(dir).normalize();
    force.addScaledVector(lift, L);
    force.addScaledVector(lift.set(1, 0, 0).applyQuaternion(s.quat), -q * TUNE.area * beta * 0.9);
  }
  s.g = L / (mass * G);
  force.y -= mass * G;

  // fly-by-wire: stick commands G, limited by angle of attack
  const auth = clamp(q / 12000, 0.15, 1);
  up.set(0, 1, 0).applyQuaternion(s.quat);
  const gMax = inp.override ? 12 : 9, aMax = inp.override ? 35 : 24;
  const nCmd = clamp(up.y + inp.pitch * (inp.pitch > 0 ? gMax - 1 : 4), -3, gMax);
  const clNeeded = (nCmd * mass * G) / Math.max(q * TUNE.area, 1);
  const alphaCmd = clamp(clNeeded / TUNE.clPerDeg, -10, inp.pitch > 0.95 ? aMax : 17);
  const pathRate = V > 30 ? ((s.g - up.y) * G) / V : 0;
  const pitchCmd = V > 60 ? pathRate + 3 * (alphaCmd - s.alpha) * DEG : inp.pitch * 12 * DEG;
  const held = s.pos.y <= 2.01 && inp.pitch <= 0 ? Math.min(pitchCmd, 0) : pitchCmd;
  const k = DT * 8;
  s.rates.x += (clamp(held, -28 * DEG * auth, 28 * DEG * auth) - s.rates.x) * k;
  s.rates.y += (-inp.yaw * 12 * DEG * auth - beta * 2 - s.rates.y) * k;
  s.rates.z += (-inp.roll * 160 * DEG * auth - s.rates.z) * k;
  dq.set(s.rates.x * DT * 0.5, s.rates.y * DT * 0.5, s.rates.z * DT * 0.5, 1).normalize();
  s.quat.multiply(dq).normalize();

  s.vel.addScaledVector(force, DT / mass);
  s.pos.addScaledVector(s.vel, DT);

  if (s.pos.y <= 2) {
    const level = up.set(0, 1, 0).applyQuaternion(s.quat).y > 0.94;
    if (s.vel.y < -5 || !s.gear || !level) { s.crashed = true; return; }
    s.pos.y = 2;
    s.vel.y = Math.max(0, s.vel.y);
    s.vel.multiplyScalar(1 - 0.02 * DT);
  }
}
