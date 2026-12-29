import { polar, TAU } from '../core/geometry';
import type { Point } from '../core/geometry';
import { Random } from '../core/random';
import { ENEMY_KINDS, TOWER_KINDS } from '../data/combatConfig';
import type { Sector } from '../data/combatConfig';
import { Simulation } from '../game/simulation';
import { CAMPAIGN_LENGTH, wavePlan } from '../game/waves';
import type { SpawnOrder } from '../game/waves';

interface Access {
  game: () => Simulation;
  enter: (game: Simulation) => void;
  paint: () => void;
  screen: (point: Point) => Point;
  metrics: () => { simMs: number };
}

export function testControls(access: Access) {
  return {
    inspect() {
      const game = access.game();
      return { wave: game.wave, phase: game.phase, time: game.time, seed: game.seed, mode: game.mode, credits: game.credits,
        research: game.researchPoints, focus: game.focus, powers: [game.powerUsed, game.station.power], hull: game.station.hull,
        towers: game.towers.map((tower) => ({ ...tower, screen: access.screen(tower) })),
        contacts: game.enemies.map((enemy) => ({ id: enemy.id, hp: enemy.hp, kind: enemy.kind, boss: enemy.boss,
          module: enemy.module, x: enemy.x, y: enemy.y, screen: access.screen(enemy) })),
        cooldowns: { ...game.readyAt }, entities: game.enemies.length, projectiles: game.projectiles.length,
        drones: game.drones.length, fields: game.fields.filter((field) => field.kind === 'singularity').length,
        ...access.metrics() };
    },
    measure() {
      const game = access.game();
      return { ...access.metrics(), entities: game.enemies.length, projectiles: game.projectiles.length,
        drones: game.drones.length, singularities: game.fields.reduce((count, field) => count + Number(field.kind === 'singularity'), 0) };
    },
    jump(wave: number) {
      if (!Number.isInteger(wave) || wave < 1 || wave > 100000) throw new RangeError('Wave number out of range');
      const old = access.game();
      const next = new Simulation(old.difficulty, old.mode, old.seed);
      const checkpoint = next.checkpoint();
      if (!checkpoint || old.mode === 'campaign' && wave > CAMPAIGN_LENGTH) throw new RangeError('Campaign wave number out of range');
      const rng = new Random(old.seed);
      for (let i = 1; i < wave; i++) wavePlan(i, old.difficulty, rng, old.mode);
      checkpoint.wave = wave;
      checkpoint.planSeed = rng.state;
      wavePlan(wave, old.difficulty, rng, old.mode);
      checkpoint.rng = rng.state;
      access.enter(Simulation.fromCheckpoint(checkpoint));
      access.paint();
    },
    grant(credits = 5000, research = 15, power = 35, hull = 0) {
      const game = access.game();
      game.credits += credits;
      game.researchPoints += research;
      game.station.power += power;
      game.station.maxHull += hull;
      game.station.hull += hull;
      access.paint();
    },
    finish(outcome: 'victory' | 'defeat') {
      const game = access.game();
      if (outcome === 'defeat') {
        game.station.shields.forEach((shield) => { shield.charge = 0; });
        game.damageStation(0, game.station.hull + 1);
      } else {
        game.wave = CAMPAIGN_LENGTH;
        game.phase = 'victory';
      }
    },
    stress(seconds = 60) {
      const game = new Simulation('Commander', 'endless', 0x307071);
      game.wave = 45;
      game.credits = 1_000_000;
      game.station.power = 900;
      game.station.maxHull = game.station.hull = 500_000;
      const rng = new Random(game.seed);
      for (let i = 0; i < 45; i++) {
        const kind = TOWER_KINDS[i % TOWER_KINDS.length];
        if (!kind) continue;
        const bearing = Math.floor(i / 3) * TAU / 15 + (i % 3) * 0.07;
        const tower = game.build(kind, polar(122 + (i % 3) * 91, bearing));
        if (!tower) continue;
        game.upgrade(tower.id);
        game.upgrade(tower.id, i % 2 === 0 ? 0 : 1);
        game.upgrade(tower.id);
      }
      const spacing = 0.012;
      const count = Math.min(26000, 246 + Math.ceil((seconds + 4) / spacing));
      const orders: SpawnOrder[] = Array.from({ length: count }, (_, i) => ({
        kind: ENEMY_KINDS[rng.index(ENEMY_KINDS.length)] ?? 'scout', angle: rng.between(0, TAU),
        at: i < 246 ? 0 : (i - 246) * spacing, offset: rng.between(-110, 29), elite: i % 9 === 0,
      }));
      game.plan = { name: 'Stress scenario', transmission: 'Six attack vectors with a sustained spawn queue.',
        vectors: Array.from({ length: 6 }, (_, i) => i * TAU / 6), orders };
      access.enter(game);
      game.startWave(false);
      game.divert(0 as Sector);
      game.useAbility('overdrive');
      access.paint();
    },
  };
}

export type VoidwardTest = ReturnType<typeof testControls>;

declare global {
  interface Window { __VOIDWARD_TEST__?: VoidwardTest }
}
