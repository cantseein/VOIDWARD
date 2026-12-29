import { expect, it } from 'vitest';
import { STEP } from '../../src/core/clock';
import { BRANCHES, ENEMIES, ENEMY_KINDS, TOWER_KINDS } from '../../src/data/combatConfig';
import { isCloaked, Simulation, towerStats } from '../../src/game/simulation';
import type { SpawnOrder } from '../../src/game/waves';

it.each(TOWER_KINDS)('%s upgrades through both exclusive paths and contributes combat effects', (kind) => {
  for (const branch of [0, 1] as const) {
    const game = new Simulation('Commander', 'endless');
    game.credits = 20000;
    const tower = game.build(kind, { x: 270, y: 0 });
    if (!tower) throw new Error(`Unable to build ${kind}`);
    expect(game.upgrade(tower.id, branch)).toBe(false);
    expect(game.upgrade(tower.id)).toBe(true);
    expect(game.upgrade(tower.id)).toBe(false);
    expect(game.upgrade(tower.id, branch)).toBe(true);
    expect(tower.branch).toBe(branch);
    expect(BRANCHES[kind][branch][0].length).toBeGreaterThan(8);
    expect(game.upgrade(tower.id, branch === 0 ? 1 : 0)).toBe(false);
    expect(game.upgrade(tower.id)).toBe(true);
    expect(game.upgrade(tower.id)).toBe(true);
    expect(game.upgrade(tower.id)).toBe(false);
    expect(tower.level).toBe(5);
    expect(towerStats(tower).damage).toBeGreaterThan(10);
    game.plan.orders = Array.from({ length: 5 }, (_, i): SpawnOrder => ({ kind: 'dreadnought', angle: i * 0.025, at: i * 0.11, offset: 0 }));
    game.startWave(false);
    for (let i = 0; i < 720 && game.phase === 'combat'; i++) game.step(STEP);
    expect(tower.damage).toBeGreaterThan(0);
    if (kind === 'drone') expect(game.drones.length).toBeLessThanOrEqual(branch === 0 ? 4 : 3);
  }
});

it('spawns all eight normal hulls with distinct profiles and keeps ranged ships inside the construction ring', () => {
  const game = new Simulation();
  game.plan.orders = ENEMY_KINDS.map((kind, i) => ({ kind, angle: i * 0.66, at: 0, offset: 0 }));
  game.startWave(false);
  game.step(STEP);
  expect(game.enemies.map((enemy) => enemy.kind)).toEqual(ENEMY_KINDS);
  for (const enemy of game.enemies) {
    expect(enemy.speed).toBe(ENEMIES[enemy.kind].speed);
    expect(ENEMIES[enemy.kind].range).toBeLessThan(322);
  }
  expect(new Set(ENEMY_KINDS.map((kind) => ENEMIES[kind].speed)).size).toBe(8);
});

it('Phantoms cloak on a cycle and Tesla or a core gravity field reveals them for focus', () => {
  for (const tower of ['tesla', 'gravity'] as const) {
    const game = new Simulation('Commander', 'endless');
    game.build(tower, { x: 315, y: 0 });
    game.plan.orders = [{ kind: 'phantom', angle: 0, at: 0, offset: 0 }];
    game.startWave(false);
    game.step(STEP);
    const [phantom] = game.enemies;
    if (!phantom) throw new Error('Expected a Phantom');
    expect(isCloaked(phantom, game.time)).toBe(true);
    expect(game.setFocus(phantom.id)).toBe(false);
    for (let i = 0; i < 95; i++) game.step(STEP);
    expect(phantom.revealUntil).toBeGreaterThan(game.time);
    expect(isCloaked(phantom, game.time)).toBe(false);
    expect(game.setFocus(phantom.id)).toBe(true);
  }
});
