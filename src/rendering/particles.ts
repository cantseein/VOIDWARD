import { Particle, ParticleContainer, Texture } from 'pixi.js';
import { TAU } from '../core/geometry';
import type { Random } from '../core/random';
import type { Effect } from '../game/model';
import type { Settings } from '../persistence/storage';

interface Spark { art: Particle; vx: number; vy: number; age: number; ttl: number; size: number }
const LIMIT = 720;

export class Particles {
  readonly layer = new ParticleContainer({ texture: Texture.WHITE, blendMode: 'add', dynamicProperties: { position: true,
    color: true, rotation: true, vertex: true, uvs: false } });
  private readonly active: Spark[] = [];
  private readonly free: Spark[] = [];

  constructor(private readonly rng: Random) {}

  scatter(effect: Effect, settings: Settings): void {
    if (settings.reducedMotion || settings.particles <= 0) return;
    const preset = settings.preset === 'Ultra' ? 1.6 : settings.preset === 'High' ? 1 : settings.preset === 'Medium' ? 0.55 : 0.23;
    const budget = Math.floor(LIMIT * preset * settings.particles / 1.6);
    const count = Math.ceil((effect.size ?? 10) * 0.66 * preset * settings.particles);
    for (let i = 0; i < count && this.active.length < budget; i++) {
      const spark = this.free.pop() ?? { art: new Particle({ texture: Texture.WHITE, anchorX: 0.5, anchorY: 0.5 }),
        vx: 0, vy: 0, age: 0, ttl: 0, size: 0 };
      const angle = this.rng.between(0, TAU);
      const speed = this.rng.between(30, 140) * Math.min(1.8, 0.75 + (effect.size ?? 10) / 90);
      spark.age = 0;
      spark.ttl = this.rng.between(0.22, settings.preset === 'Ultra' ? 2.45 : 1.05);
      spark.size = this.rng.between(1.1, 4.1);
      spark.art.x = effect.x;
      spark.art.y = effect.y;
      spark.art.rotation = angle;
      spark.art.tint = i % 4 ? effect.color : 0xfff1db;
      spark.art.alpha = 0.9;
      spark.vx = Math.cos(angle) * speed;
      spark.vy = Math.sin(angle) * speed;
      this.active.push(spark);
      this.layer.addParticle(spark.art);
    }
  }

  draw(dt: number): void {
    const drag = Math.exp(-dt * 1.46);
    const expired: Particle[] = [];
    for (let i = this.active.length - 1; i >= 0; i--) {
      const spark = this.active[i];
      if (!spark) continue;
      spark.age += dt;
      const remaining = 1 - spark.age / spark.ttl;
      if (remaining <= 0) {
        this.active.splice(i, 1);
        this.free.push(spark);
        expired.push(spark.art);
        continue;
      }
      spark.vx *= drag;
      spark.vy *= drag;
      spark.art.x += spark.vx * dt;
      spark.art.y += spark.vy * dt;
      spark.art.alpha = remaining * remaining * 0.87;
      spark.art.scaleX = spark.size * (1.4 + remaining);
      spark.art.scaleY = spark.size * 0.58;
    }
    if (expired.length) this.layer.removeParticle(...expired);
  }

  reset(): void { this.layer.removeParticles(); this.free.push(...this.active); this.active.length = 0; }
}
