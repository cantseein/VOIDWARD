import { Random } from '../core/random';

export function starfield(seed: number): HTMLCanvasElement {
  const canvas = document.createElement('canvas');
  canvas.width = 1600;
  canvas.height = 1000;
  const ctx = canvas.getContext('2d');
  if (!ctx) return canvas;
  const rng = new Random(seed);
  ctx.fillStyle = '#090a12';
  ctx.fillRect(0, 0, 1600, 1000);
  for (let i = 0; i < 26; i++) {
    const x = 490 + i * 37 + rng.between(-200, 200);
    const y = 750 - i * 14 + rng.between(-100, 100);
    const radius = rng.between(110, 340);
    const cloud = ctx.createRadialGradient(x, y, 0, x, y, radius);
    cloud.addColorStop(0, i % 4 ? 'rgba(92,45,166,0.08)' : 'rgba(33,111,150,0.09)');
    cloud.addColorStop(1, 'rgba(42,26,73,0)');
    ctx.fillStyle = cloud;
    ctx.fillRect(x - radius, y - radius, radius * 2, radius * 2);
  }
  for (let i = 0; i < 1150; i++) {
    const x = rng.between(0, 1600);
    const y = rng.between(0, 1000);
    const bright = i % 31 === 0;
    const size = bright ? rng.between(1, 2) : rng.between(0.35, 1.15);
    ctx.globalAlpha = rng.between(0.12, bright ? 0.94 : 0.48);
    ctx.fillStyle = i % 5 === 0 ? '#a2e9ff' : i % 3 === 0 ? '#cf9aff' : '#dce5ff';
    ctx.fillRect(x, y, size, size);
    if (bright) {
      ctx.globalAlpha *= 0.29;
      ctx.fillRect(x - 3, y + 0.3, 7, 0.6);
      ctx.fillRect(x + 0.3, y - 3, 0.6, 7);
    }
  }
  ctx.globalAlpha = 1;
  return canvas;
}

export function orbitalPlanet(seed: number): HTMLCanvasElement {
  const canvas = document.createElement('canvas');
  canvas.width = 1100;
  canvas.height = 790;
  const ctx = canvas.getContext('2d');
  if (!ctx) return canvas;
  const rng = new Random(seed);
  const cx = 630;
  const cy = 403;
  const radius = 291;
  const atmosphere = ctx.createRadialGradient(cx, cy, 260, cx, cy, 365);
  atmosphere.addColorStop(0, 'rgba(110,59,196,0.44)');
  atmosphere.addColorStop(0.31, 'rgba(135,84,223,0.32)');
  atmosphere.addColorStop(0.5, 'rgba(72,43,151,0.16)');
  atmosphere.addColorStop(1, 'rgba(60,29,120,0)');
  ctx.fillStyle = atmosphere;
  ctx.fillRect(200, 0, 850, 790);
  ctx.save();
  ctx.beginPath(); ctx.arc(cx, cy, radius, 0, Math.PI * 2); ctx.clip();
  const terrain = ctx.createRadialGradient(465, 240, 18, 670, 446, 355);
  terrain.addColorStop(0, '#7161ad'); terrain.addColorStop(0.33, '#30244f'); terrain.addColorStop(0.66, '#151027'); terrain.addColorStop(1, '#080815');
  ctx.fillStyle = terrain; ctx.fillRect(0, 0, 1100, 790);
  ctx.globalCompositeOperation = 'screen';
  for (let i = 0; i < 95; i++) {
    const x = rng.between(324, 920);
    const y = rng.between(109, 703);
    const size = rng.between(14, 128);
    const cloud = ctx.createRadialGradient(x, y, 0, x, y, size);
    cloud.addColorStop(0, i % 3 ? 'rgba(87,60,142,0.105)' : 'rgba(92,122,192,0.12)');
    cloud.addColorStop(1, 'rgba(30,25,80,0)');
    ctx.fillStyle = cloud; ctx.fillRect(x - size, y - size, size * 2, size * 2);
  }
  ctx.lineWidth = 0.8;
  for (let i = 0; i < 285; i++) {
    const x = rng.between(330, 930);
    const y = rng.between(117, 700);
    ctx.strokeStyle = `rgba(191,159,244,${rng.between(0.012, 0.094)})`;
    ctx.beginPath(); ctx.moveTo(x, y);
    ctx.bezierCurveTo(x + rng.between(4, 40), y - rng.between(7, 35), x + rng.between(25, 82), y + 1, x + rng.between(70, 129), y - 30);
    ctx.stroke();
  }
  ctx.restore();
  const limb = ctx.createLinearGradient(368, 195, 845, 647);
  limb.addColorStop(0, 'rgba(202,171,255,0.8)'); limb.addColorStop(0.42, 'rgba(149,95,245,0.49)'); limb.addColorStop(0.79, 'rgba(164,103,240,0.04)');
  ctx.strokeStyle = limb; ctx.lineWidth = 2.8;
  ctx.beginPath(); ctx.arc(cx, cy, radius, 0, 2 * Math.PI); ctx.stroke();
  for (let i = 0; i < 150; i++) {
    const a = rng.between(0, Math.PI * 2);
    const r = rng.between(318, 446);
    const x = cx + Math.cos(a) * r;
    const y = cy + Math.sin(a) * r * 0.56;
    const s = rng.between(0.55, i % 8 ? 2.3 : 5.2);
    ctx.fillStyle = `rgba(185,155,220,${rng.between(0.1, 0.38)})`;
    ctx.beginPath(); ctx.moveTo(x - s, y); ctx.lineTo(x + 0.2, y - s * 0.6); ctx.lineTo(x + s, y + s * 0.1); ctx.lineTo(x + s * 0.1, y + s * 0.65); ctx.fill();
  }
  return canvas;
}
