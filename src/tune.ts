import { Euler, Vector3 } from 'three';
import { createState, step, DT, KT, DEG, TUNE, State } from './aero';

// holds bank and altitude while pulling a target G, for one full circle
function turn(gCmd: number, kias: number, throttle = 1) {
  const s: State = createState(1000, kias / KT);
  s.throttle = throttle; s.thrust = throttle > 0.9 ? TUNE.thrustAB : TUNE.thrustMil;
  const e = new Euler(), right = new Vector3();
  let t = 0, turned = 0, last = 0, gSum = 0, n = 0;
  while (turned < 2 * Math.PI && t < 60) {
    e.setFromQuaternion(s.quat, 'YXZ');
    right.set(1, 0, 0).applyQuaternion(s.quat);
    const bank = -Math.asin(right.y);
    const want = Math.acos(1 / gCmd) - (1000 - s.pos.y) * 0.001 + s.vel.y * 0.01;
    step(s, { pitch: t < 0.6 ? 0.2 : (gCmd - 0.6) / 8, roll: Math.max(-1, Math.min(1, (want - bank) / (20 * DEG))), yaw: 0, override: false });
    const h = Math.atan2(s.vel.x, -s.vel.z);
    turned += Math.abs(Math.atan2(Math.sin(h - last), Math.cos(h - last))); last = h;
    t += DT; gSum += s.g; n++;
  }
  console.log(`${gCmd} g from ${kias} kt: ${t.toFixed(1)} s, avg ${(gSum / n).toFixed(1)} g, end ${(s.vel.length() * KT).toFixed(0)} kt, alt ${s.pos.y.toFixed(0)} m`);
}
turn(4, 350);
turn(7, 350);
turn(7, 350, 0.9);
