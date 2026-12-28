import { HOME_BASE, type MissionDef } from './missions';
import { TERRAIN_RES, TERRAIN_SIZE, type FootprintRect } from './terrain';
import type { CombatSnapshot, LiveDefense, LiveEnemy, LiveWingman } from './combat';

// Renders the live top-down tactical radar map matching the 4 uploaded reference maps!
export class TacticalMapRenderer {
  private canvas: HTMLCanvasElement;
  private ctx: CanvasRenderingContext2D;
  private bgCanvas: HTMLCanvasElement;
  private mapHalf = 4600; // visible tactical window in meters around center

  constructor(canvas: HTMLCanvasElement) {
    this.canvas = canvas;
    this.ctx = canvas.getContext('2d')!;
    this.bgCanvas = document.createElement('canvas');
    this.bgCanvas.width = 480;
    this.bgCanvas.height = 480;
  }

  // Pre-render high-contrast topographic/city contour base map when switching mission
  public bakeBase(mission: MissionDef, heightMap: Float32Array, footprints: FootprintRect[]): void {
    const c = this.bgCanvas;
    const ctx = c.getContext('2d')!;
    const W = c.width;
    const H = c.height;
    const img = ctx.createImageData(W, H);
    const data = img.data;

    for (let py = 0; py < H; py++) {
      for (let px = 0; px < W; px++) {
        const wx = ((px / (W - 1)) * 2 - 1) * this.mapHalf;
        const wz = ((py / (H - 1)) * 2 - 1) * this.mapHalf;
        const u = Math.min(TERRAIN_RES - 1, Math.max(0, Math.round((wx / TERRAIN_SIZE + 0.5) * (TERRAIN_RES - 1))));
        const v = Math.min(TERRAIN_RES - 1, Math.max(0, Math.round((wz / TERRAIN_SIZE + 0.5) * (TERRAIN_RES - 1))));
        const h = heightMap[v * TERRAIN_RES + u];
        const idx = (py * W + px) * 4;

        let r = 15, g = 25, b = 35;
        if (mission.id === 'canyon') {
          // Dark slate canyon topographic bands
          const t = Math.max(0, Math.min(1, (h + 60) / 920));
          const contour = Math.abs(((h + 80) % 90) - 45) < 4 ? 14 : 0;
          r = 24 + t * 56 + contour;
          g = 30 + t * 52 + contour;
          b = 34 + t * 44 + contour;
          if (h < mission.seaLevel + 8) {
            r = 18; g = 46; b = 62;
          }
        } else if (mission.id === 'azure') {
          // Deep navy sonar ocean + olive fortified islets
          if (h < mission.seaLevel) {
            const d = Math.min(1, (mission.seaLevel - h) / 48);
            r = 10 + (1 - d) * 18;
            g = 36 + (1 - d) * 48;
            b = 62 + (1 - d) * 46;
          } else {
            const t = Math.min(1, (h - mission.seaLevel) / 140);
            r = 58 + t * 52;
            g = 76 + t * 48;
            b = 54 + t * 28;
          }
        } else if (mission.id === 'dune') {
          // Warm amber & burnt sienna desert mesas
          const t = Math.max(0, Math.min(1, h / 280));
          const contour = Math.abs((h % 36) - 18) < 2.2 ? -18 : 0;
          r = 115 + t * 92 + contour;
          g = 68 + t * 56 + contour * 0.7;
          b = 38 + t * 28 + contour * 0.4;
        } else {
          // Midnight Skyline charcoal city grid & deep harbor bay
          if (h < mission.seaLevel) {
            r = 8; g = 18; b = 36;
          } else {
            const t = Math.min(1, h / 180);
            r = 14 + t * 18;
            g = 18 + t * 22;
            b = 28 + t * 30;
          }
        }
        data[idx] = Math.min(255, Math.max(0, r));
        data[idx + 1] = Math.min(255, Math.max(0, g));
        data[idx + 2] = Math.min(255, Math.max(0, b));
        data[idx + 3] = 255;
      }
    }
    ctx.putImageData(img, 0, 0);

    // Draw city neon cyan/purple building footprints or carrier silhouette
    const toPx = (wx: number, wz: number): [number, number] => [
      ((wx / this.mapHalf) * 0.5 + 0.5) * W,
      ((wz / this.mapHalf) * 0.5 + 0.5) * H,
    ];

    if (mission.id === 'skyline') {
      // Faint neon street lines
      ctx.strokeStyle = 'rgba(0, 235, 255, 0.14)';
      ctx.lineWidth = 1;
      for (let z = -2700; z <= 2100; z += 370) {
        const [x0, y0] = toPx(-2400, z);
        const [x1] = toPx(1600, z);
        ctx.beginPath();
        ctx.moveTo(x0, y0);
        ctx.lineTo(x1, y0);
        ctx.stroke();
      }
      ctx.strokeStyle = 'rgba(180, 90, 255, 0.14)';
      for (let x = -2300; x <= 1400; x += 370) {
        const [x0, y0] = toPx(x, -2900);
        const [, y1] = toPx(x, 2200);
        ctx.beginPath();
        ctx.moveTo(x0, y0);
        ctx.lineTo(x0, y1);
        ctx.stroke();
      }
    }

    for (const fp of footprints) {
      const [fx, fy] = toPx(fp.x, fp.z);
      const fw = Math.max(2, (fp.w / (this.mapHalf * 2)) * W);
      const fd = Math.max(2, (fp.d / (this.mapHalf * 2)) * H);
      ctx.fillStyle = fp.color;
      ctx.fillRect(fx - fw * 0.5, fy - fd * 0.5, fw, fd);
    }

    // Draw Airbase Kadish runway on Crimson Dune map
    if (mission.id === 'dune') {
      const [rx, ry] = toPx(1450, 900);
      ctx.fillStyle = '#3c4248';
      ctx.fillRect(rx - 3, ry - 48, 6, 96);
      ctx.strokeStyle = '#ffdfb0';
      ctx.setLineDash([4, 4]);
      ctx.beginPath();
      ctx.moveTo(rx, ry - 44);
      ctx.lineTo(rx, ry + 44);
      ctx.stroke();
      ctx.setLineDash([]);
    }

    for (const base of [
      { x: HOME_BASE.x, z: HOME_BASE.z, label: 'HOME', color: '#58cfff' },
      { x: mission.enemyBase.x, z: mission.enemyBase.z, label: 'ENEMY', color: '#ff594a' },
    ]) {
      const [bx, by] = toPx(base.x, base.z);
      ctx.strokeStyle = base.color;
      ctx.lineWidth = 2;
      ctx.strokeRect(bx - 6, by - 6, 12, 12);
      ctx.font = '700 8px Consolas, monospace';
      ctx.fillStyle = base.color;
      ctx.fillText(base.label, bx + 8, by + 3);
    }
  }

  public render(
    time: number,
    mission: MissionDef,
    playerX: number,
    playerZ: number,
    playerHeadingRad: number,
    defenses: LiveDefense[],
    enemies: LiveEnemy[],
    wingmen: LiveWingman[],
    projectiles: Array<{ x: number; z: number; friendly: boolean; isMissile: boolean }>,
    snap: CombatSnapshot,
  ): void {
    const ctx = this.ctx;
    const W = this.canvas.width;
    const H = this.canvas.height;
    const toPx = (wx: number, wz: number): [number, number] => [
      ((wx / this.mapHalf) * 0.5 + 0.5) * W,
      ((wz / this.mapHalf) * 0.5 + 0.5) * H,
    ];

    ctx.clearRect(0, 0, W, H);
    ctx.drawImage(this.bgCanvas, 0, 0, W, H);

    // Tactical radar grid overlay
    ctx.strokeStyle = mission.theme.gridColor;
    ctx.lineWidth = 1;
    const cells = 6;
    for (let i = 1; i < cells; i++) {
      const p = (i / cells) * W;
      ctx.beginPath(); ctx.moveTo(p, 0); ctx.lineTo(p, H); ctx.stroke();
      ctx.beginPath(); ctx.moveTo(0, p); ctx.lineTo(W, p); ctx.stroke();
    }

    // Rotating subtle radar sweep arc
    const sweep = (time * 0.9) % (Math.PI * 2);
    const [cx, cy] = [W * 0.5, H * 0.5];
    const grad = ctx.createRadialGradient(cx, cy, 0, cx, cy, W * 0.52);
    grad.addColorStop(0, 'rgba(255,255,255,0)');
    grad.addColorStop(1, mission.id === 'dune' ? 'rgba(255,175,85,0.10)' : 'rgba(65,245,255,0.10)');
    ctx.fillStyle = grad;
    ctx.beginPath();
    ctx.moveTo(cx, cy);
    ctx.arc(cx, cy, W * 0.65, sweep - 0.55, sweep);
    ctx.closePath();
    ctx.fill();

    // Ground defense rings (dashed red SAM/AAA/Radar/CIWS domes matching reference images!)
    for (const df of defenses) {
      const [dx, dy] = toPx(df.pos.x, df.pos.z);
      const radPx = (df.range / (this.mapHalf * 2)) * W;
      if (!df.alive) {
        ctx.strokeStyle = 'rgba(90,255,140,0.45)';
        ctx.lineWidth = 1.2;
        ctx.beginPath();
        ctx.moveTo(dx - 5, dy - 5); ctx.lineTo(dx + 5, dy + 5);
        ctx.moveTo(dx + 5, dy - 5); ctx.lineTo(dx - 5, dy + 5);
        ctx.stroke();
        continue;
      }

      const isAmber = df.kind === 'radar';
      ctx.fillStyle = df.locking
        ? 'rgba(255, 45, 35, 0.24)'
        : isAmber
          ? 'rgba(255, 165, 50, 0.10)'
          : 'rgba(255, 50, 40, 0.12)';
      ctx.beginPath();
      ctx.arc(dx, dy, radPx, 0, Math.PI * 2);
      ctx.fill();

      ctx.strokeStyle = isAmber ? 'rgba(255,180,70,0.85)' : 'rgba(255,68,54,0.85)';
      ctx.lineWidth = df.locking ? 2 : 1.3;
      ctx.setLineDash([5, 4]);
      ctx.beginPath();
      ctx.arc(dx, dy, radPx, 0, Math.PI * 2);
      ctx.stroke();
      ctx.setLineDash([]);

      // Inner concentric radar ring
      ctx.strokeStyle = isAmber ? 'rgba(255,180,70,0.42)' : 'rgba(255,68,54,0.42)';
      ctx.lineWidth = 1;
      ctx.beginPath();
      ctx.arc(dx, dy, radPx * 0.45, 0, Math.PI * 2);
      ctx.stroke();

      // Icon center marker
      ctx.fillStyle = isAmber ? '#ffaa44' : '#ff4433';
      ctx.beginPath();
      ctx.arc(dx, dy, 3.2, 0, Math.PI * 2);
      ctx.fill();

      ctx.font = '600 8px Consolas, monospace';
      ctx.fillStyle = isAmber ? '#ffd088' : '#ff9888';
      ctx.fillText(df.label, dx + 6, dy - 4);
    }

    // Enemy projected flight corridor & live trail
    for (const e of enemies) {
      if (!e.alive) continue;
      ctx.strokeStyle = 'rgba(255, 78, 62, 0.42)';
      ctx.lineWidth = 1.4;
      ctx.setLineDash([4, 4]);
      ctx.beginPath();
      const [sx, sy] = toPx(e.pos.x, e.pos.z);
      ctx.moveTo(sx, sy);
      for (let i = e.wpIndex; i < e.waypoints.length; i++) {
        const [wx, wy] = toPx(e.waypoints[i][0], e.waypoints[i][2]);
        ctx.lineTo(wx, wy);
      }
      ctx.stroke();
      ctx.setLineDash([]);

      if (e.trail.length > 1) {
        ctx.strokeStyle = mission.theme.enemyColor;
        ctx.lineWidth = 2;
        ctx.beginPath();
        e.trail.forEach(([tx, tz], idx) => {
          const [px, py] = toPx(tx, tz);
          if (idx === 0) ctx.moveTo(px, py);
          else ctx.lineTo(px, py);
        });
        ctx.stroke();
      }
    }

    // Friendly glowing blue/cyan/green intercept trail
    if (snap.playerTrail.length > 1) {
      ctx.strokeStyle = mission.theme.friendlyTrail;
      ctx.lineWidth = 2.4;
      ctx.shadowColor = mission.theme.friendlyTrail;
      ctx.shadowBlur = 6;
      ctx.beginPath();
      snap.playerTrail.forEach(([tx, tz], idx) => {
        const [px, py] = toPx(tx, tz);
        if (idx === 0) ctx.moveTo(px, py);
        else ctx.lineTo(px, py);
      });
      ctx.stroke();
      ctx.shadowBlur = 0;
    }

    // Active missiles
    for (const pr of projectiles) {
      if (!pr.isMissile) continue;
      const [mx, my] = toPx(pr.x, pr.z);
      ctx.fillStyle = pr.friendly ? '#77ffff' : '#ffdd44';
      ctx.beginPath();
      ctx.arc(mx, my, 2.3, 0, Math.PI * 2);
      ctx.fill();
    }

    // Draw enemy fighter jet icons (red chevron darts)
    for (const e of enemies) {
      if (!e.alive) continue;
      const [ex, ey] = toPx(e.pos.x, e.pos.z);
      const hdg = Math.atan2(e.vel.x, -e.vel.z);
      ctx.save();
      ctx.translate(ex, ey);
      ctx.rotate(hdg);
      ctx.fillStyle = mission.theme.enemyColor;
      ctx.shadowColor = mission.theme.enemyColor;
      ctx.shadowBlur = 8;
      ctx.beginPath();
      ctx.moveTo(0, -7);
      ctx.lineTo(5.5, 5);
      ctx.lineTo(0, 2.5);
      ctx.lineTo(-5.5, 5);
      ctx.closePath();
      ctx.fill();
      ctx.restore();
      ctx.shadowBlur = 0;

      ctx.font = '700 8px Consolas, monospace';
      ctx.fillStyle = '#ff9888';
      ctx.fillText(e.callsign, ex + 8, ey + 3);
    }

    for (const wingman of wingmen) {
      const [wx, wy] = toPx(wingman.pos.x, wingman.pos.z);
      ctx.fillStyle = '#9beaff';
      ctx.beginPath();
      ctx.arc(wx, wy, 3.2, 0, Math.PI * 2);
      ctx.fill();
    }

    // Friendly Eurofighter jet icon (glowing cyan/green interceptor dart)
    const [px, py] = toPx(playerX, playerZ);
    ctx.save();
    ctx.translate(px, py);
    ctx.rotate(playerHeadingRad);
    ctx.fillStyle = mission.theme.friendlyTrail;
    ctx.shadowColor = mission.theme.friendlyTrail;
    ctx.shadowBlur = 10;
    ctx.beginPath();
    ctx.moveTo(0, -8);
    ctx.lineTo(6.5, 5);
    ctx.lineTo(0, 2.2);
    ctx.lineTo(-6.5, 5);
    ctx.closePath();
    ctx.fill();
    ctx.restore();
    ctx.shadowBlur = 0;

    // Compass frame border
    ctx.strokeStyle = mission.theme.uiAccent;
    ctx.lineWidth = 1.5;
    ctx.strokeRect(0.75, 0.75, W - 1.5, H - 1.5);
  }
}
