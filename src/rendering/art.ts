import type { Graphics } from 'pixi.js';
import { TAU } from '../core/geometry';
import type { EnemyKind, TowerKind } from '../data/combatConfig';

function polygon(sides: number, radius: number, phase = -Math.PI / 2): number[] {
  return Array.from({ length: sides }, (_, i) => phase + i * TAU / sides)
    .flatMap((angle) => [Math.cos(angle) * radius, Math.sin(angle) * radius]);
}

export function stationArt(g: Graphics, time: number, hull: number): void {
  g.poly(polygon(12, 58)).fill(0x0c1024).stroke({ color: 0x57517d, width: 1.5 });
  g.poly(polygon(8, 45, time * 0.07)).fill(0x141b34).stroke({ color: 0x8d81b7, width: 1.2 });
  for (let i = 0; i < 8; i++) {
    const a = i * TAU / 8 - time * 0.13;
    const x = Math.cos(a);
    const y = Math.sin(a);
    g.poly([x * 34 - y * 7, y * 34 + x * 7, x * 65 - y * 6, y * 65 + x * 6,
      x * 71, y * 71, x * 65 + y * 6, y * 65 - x * 6, x * 34 + y * 7, y * 34 - x * 7])
      .fill(i % 2 === 0 ? 0x8390a6 : 0x303951).stroke({ color: 0xb9c3d8, alpha: 0.5, width: 0.8 });
    g.moveTo(x * 51, y * 51).lineTo(x * 63, y * 63).stroke({ color: i % 2 ? 0x65e6ed : 0xb48bff, width: 2 });
  }
  g.poly(polygon(6, 33, time * 0.17)).fill(0x1c1740).stroke({ color: 0x9b5de5, width: 2 });
  g.poly(polygon(6, 24, -time * 0.19)).fill(0x432574).stroke({ color: 0xe3c0ff, width: 1 });
  const energy = 0.6 + Math.sin(time * (hull < 0.35 ? 18 : 3)) * 0.16;
  g.circle(0, 0, 26).fill({ color: 0xa559ff, alpha: energy * 0.26 });
  g.poly([0, -20, 12, 0, 0, 20, -12, 0]).fill({ color: 0xd1a0ff, alpha: energy });
  g.poly([0, -12, 6, 0, 0, 12, -6, 0]).fill(0xf2dfff);
  if (hull < 0.55) {
    const spark = time * 4.15;
    g.moveTo(Math.cos(spark) * 34, Math.sin(spark) * 34)
      .lineTo(Math.cos(spark + 0.2) * 58, Math.sin(spark + 0.2) * 58).stroke({ color: 0xffab73, alpha: energy, width: 2 });
  }
}

export function towerBase(g: Graphics, color: number, level: number, branch: number | null): void {
  g.poly(polygon(6, 19)).fill(0x111729).stroke({ color, alpha: 0.55, width: 1.15 });
  g.poly(polygon(branch === 1 ? 4 : 6, 13, branch === 0 ? 0.3 : -Math.PI / 2))
    .fill(0x28324b).stroke({ color: 0x8f9bb5, width: 0.8 });
  g.moveTo(-16, 5).lineTo(-9, 13).moveTo(16, 5).lineTo(9, 13).stroke({ color, width: 1.4 });
  for (let i = 0; i < level; i++) g.rect((i - (level - 1) / 2) * 4 - 1, 15, 2, 2).fill(color);
}

export function towerHead(g: Graphics, kind: TowerKind, color: number, recoil: number, branch: number | null): void {
  if (kind === 'rail') {
    g.poly([-9, -7, 10, -7, 11, -4, 25 - recoil, -4, 25 - recoil, 4, 11, 4, 9, 7, -9, 7, -13, 0])
      .fill(0x566984).stroke({ color: 0xc3d5e9, width: 0.75 });
    g.moveTo(-4, -2.6).lineTo(23 - recoil, -2.6).moveTo(-4, 2.6).lineTo(23 - recoil, 2.6).stroke({ color, width: branch === 1 ? 2.8 : 1.5 });
    return;
  }
  if (kind !== 'pulse') {
    const specialized = branch === null ? 0 : branch === 0 ? 4 : -3;
    const body = 12 + specialized;
    if (kind === 'plasma' || kind === 'missile') {
      g.poly([-14, -10, 6, -12, body, -7, body, 7, 6, 12, -14, 10]).fill(0x343957).stroke({ color: 0x9a9cb1, width: 1 });
      const count = kind === 'plasma' ? 1 : branch === 0 ? 5 : 3;
      for (let i = 0; i < count; i++) {
        const y = (i - (count - 1) / 2) * 5;
        g.roundRect(-8 - recoil, y - (count === 1 ? 6 : 2), 26 + specialized, count === 1 ? 12 : 4, 2)
          .fill(0x26243a).stroke({ color, width: 1.3 });
      }
    } else if (kind === 'tesla') {
      for (const side of [-1, 1]) g.poly([-11, side * 2, -5, side * 11, body, side * 12, body + 7, side * 4, 3, side * 6])
        .fill(0x344766).stroke({ color, width: 1.2 });
      g.poly([13 - recoil, 0, 0, -5, -8, 0, 0, 5]).fill(0xc4fcff);
    } else if (kind === 'drone') {
      g.poly([-14, -10, 4, -12, body + 4, -6, body + 4, 6, 4, 12, -14, 10]).fill(0x283b49).stroke({ color, width: 1 });
      for (const y of [-5, 5]) g.moveTo(-8, y).lineTo(body + 3, y).stroke({ color, width: 2 });
      g.moveTo(6, -12).lineTo(10, 0).lineTo(6, 12).stroke({ color: 0xc9e7f4, width: 1.3 });
    } else {
      g.poly(polygon(kind === 'gravity' ? 3 : 6, body + 2, 0)).fill(0x382857).stroke({ color, width: 1.5 });
      g.circle(0, 0, kind === 'gravity' ? 5 : 7).fill(0x130b26).stroke({ color, width: 2 });
      g.moveTo(4, -7).lineTo(body + 7 - recoil, -4).moveTo(4, 7).lineTo(body + 7 - recoil, 4).stroke({ color: 0xe6cfff, width: 1 });
    }
    return;
  }
  g.poly([-12, -7, 1, -11, 11, -6, 11, 6, 1, 11, -12, 7]).fill(0x67718b).stroke({ color: 0xc7cbd8, width: 1 });
  g.roundRect(-1 - recoil, -3, 20, 6, 2).fill(0x282c48).stroke({ color, width: 1.4 });
  g.moveTo(-8, 0).lineTo(-3, 0).stroke({ color, width: 2 });
}

export function enemyArt(g: Graphics, kind: EnemyKind, color: number, size: number): void {
  const r = size;
  const silhouettes: Record<EnemyKind, number[]> = {
    scout: [1.25, 0, -0.44, -0.52, -1, -1, -0.66, 0, -1, 1, -0.44, 0.52],
    swarmer: [1, 0, -0.78, -0.76, -0.32, 0, -0.78, 0.76],
    frigate: [1.32, 0, 0.25, -0.73, -1, -0.61, -0.64, 0, -1, 0.61, 0.25, 0.73],
    interceptor: [1.85, 0, 0.1, -0.25, -0.63, -1.4, -1, -1.2, -0.56, 0, -1, 1.2, -0.63, 1.4, 0.1, 0.25],
    cruiser: [1.2, 0, 0.81, -0.32, 0.52, -0.8, -0.86, -0.83, -1.14, -0.53, -0.8, 0, -1.14, 0.53, -0.86, 0.83, 0.52, 0.8, 0.81, 0.32],
    carrier: [1.1, 0, 0.8, -0.83, -0.7, -1.06, -1.22, -0.67, -0.52, -0.36, -0.47, 0.36, -1.22, 0.67, -0.71, 1.06, 0.8, 0.83],
    phantom: [1.34, 0, 0.42, -0.6, -1.32, -0.76, -0.44, -0.18, -0.75, 0, -0.44, 0.18, -1.32, 0.76, 0.42, 0.6],
    dreadnought: [1.46, 0.18, 1.46, -0.18, 0.72, -0.28, 0.95, -0.72, 0.12, -0.68, -0.95, -0.98, -1.3, -0.59, -1, 0, -1.3, 0.59, -0.95, 0.98, 0.12, 0.68, 0.95, 0.72, 0.72, 0.28],
  };
  const shape = silhouettes[kind].map((value) => value * r);
  g.poly(shape).fill(0x662e47).stroke({ color, width: Math.max(0.75, r * 0.075) });
  g.poly([r * 0.57, 0, -r * 0.27, -r * 0.26, -r * 0.47, 0, -r * 0.27, r * 0.26]).fill(0xffc0a2);
  g.moveTo(-r * 0.7, 0).lineTo(-r * 1.53, 0).stroke({ color: 0xff9a69, alpha: 0.8, width: Math.max(1, r * 0.24) });
}
