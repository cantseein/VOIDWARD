import { expect, it } from 'vitest';
import { STEP } from '../../src/core/clock';
import { angleTo, distanceTo, polar, TAU } from '../../src/core/geometry';
import { Random } from '../../src/core/random';
import { TOWERS } from '../../src/data/combatConfig';
import type { TowerKind } from '../../src/data/combatConfig';
import { RESEARCH_KEYS } from '../../src/data/strategy';
import type { Enemy, Mode } from '../../src/game/model';
import { isCloaked, Simulation } from '../../src/game/simulation';
import { CAMPAIGN, wavePlan } from '../../src/game/waves';

it('defines each campaign wave and generates reproducible Endless threat budgets with boss cadence', () => {
  expect(CAMPAIGN).toHaveLength(50);
  expect(new Set(CAMPAIGN.map(({ name }) => name)).size).toBe(50);
  const rng = new Random(123);
  for (let wave = 1; wave <= 50; wave++) {
    const plan = wavePlan(wave, 'Commander', rng);
    expect(plan.orders.length).toBeGreaterThanOrEqual(7);
    expect(plan.boss).toBe(wave === 20 ? 'harbinger' : wave === 35 ? 'sovereign' : wave === 50 ? 'horizon' : undefined);
  }
  expect(wavePlan(30, 'Commander', new Random(765), 'endless')).toEqual(wavePlan(30, 'Commander', new Random(765), 'endless'));
  expect(wavePlan(30, 'Commander', rng, 'endless').boss).toBe('sovereign');
  expect(wavePlan(15, 'Commander', rng, 'endless').boss).toBe('harbinger');
});

it('keeps abilities on simulation time and enforces research prerequisites', () => {
  const game = new Simulation('Commander', 'endless');
  game.researchPoints = 5;
  expect(game.buyResearch('flux')).toBe(false);
  expect(game.buyResearch('capacitors')).toBe(true);
  expect(game.station.power).toBe(22);
  expect(game.buyResearch('flux')).toBe(true);
  expect(game.useAbility('overdrive')).toBe(true);
  expect(game.abilityCooldown('overdrive')).toBe(29);
  expect(game.useAbility('overdrive')).toBe(false);
  for (let step = 0; step < 481; step++) game.step(STEP);
  expect(game.overdrive).toBe(false);
  expect(game.abilityCooldown('overdrive')).toBeCloseTo(21, 1);
  game.damageStation(0, 215);
  expect(game.useAbility('repair')).toBe(true);
  for (let step = 0; step < 181; step++) game.step(STEP);
  expect(game.station.hull).toBe(460);
});

it('spawns independently focusable boss modules and advances all three boss phase models', () => {
  for (const boss of ['harbinger', 'sovereign', 'horizon'] as const) {
    const game = new Simulation('Commander', 'endless');
    game.plan.orders = [{ kind: 'dreadnought', angle: 0, at: 0, offset: 0, boss }];
    game.startWave(false);
    game.step(STEP);
    const hull = game.activeBoss;
    if (!hull) throw new Error('Boss did not spawn');
    const parts = game.enemies.filter((ship) => ship.parentId === hull.id);
    expect(parts).toHaveLength(4);
    expect(game.setFocus(parts[0]?.id ?? null)).toBe(true);
    expect(hull.bossPhase).toBe(1);
    hull.hp = hull.maxHp * 0.55;
    game.step(STEP);
    expect(hull.bossPhase).toBe(2);
    hull.hp = hull.maxHp * 0.22;
    game.step(STEP);
    expect(hull.bossPhase).toBe(3);
    expect(game.drainEffects().filter(({ kind }) => kind === 'phase')).toHaveLength(2);
  }
});

function prepare(game: Simulation): void {
  for (const node of RESEARCH_KEYS) game.buyResearch(node);
  while (game.station.hull < game.station.maxHull - 24 && game.repair()) { /* repair between waves */ }
  if (game.wave === 1) {
    const heading = game.plan.vectors[0] ?? 0;
    game.build('rail', polar(132, heading));
    game.build('pulse', polar(245, heading - 0.12));
    game.build('pulse', polar(215, heading + 0.24));
    return;
  }
  const buy = (kind: TowerKind, index: number, radius: number): void => {
    if (game.mode === 'campaign' && game.wave < TOWERS[kind].unlock) return;
    const point = polar(radius, index * TAU / 12);
    if (game.credits >= TOWERS[kind].cost + game.reactorCost && game.powerUsed + TOWERS[kind].power > game.station.power) game.expandReactor();
    game.build(kind, point);
  };
  for (let index = 0; index < 12; index++) {
    buy(index % 2 ? 'rail' : 'plasma', index, 120);
    if (game.wave >= 9) buy(index % 2 ? 'rail' : 'plasma', index + 0.25, 189);
    if (game.wave >= 15) buy(index % 2 ? 'tesla' : 'rail', index + 0.12, 252);
    if (game.wave >= 22) buy(index % 3 === 0 ? 'drone' : 'missile', index + 0.37, 298);
    if (game.wave >= 32) buy(index % 2 ? 'singularity' : 'gravity', index + 0.5, 220);
  }
  for (const tower of game.towers) {
    while (tower.level < (game.wave < 8 ? 2 : game.wave < 17 ? 3 : 5)) {
      if (game.powerUsed === game.station.power && game.credits >= game.reactorCost + game.upgradeCost(tower)) game.expandReactor();
      if (!game.upgrade(tower.id, tower.level === 2 ? (tower.kind === 'plasma' || tower.kind === 'rail' ? 0 : 1) : undefined)) break;
    }
  }
}

function threat(game: Simulation): Enemy | undefined {
  const boss = game.activeBoss;
  const module = boss && game.enemies.find((ship) => ship.parentId === boss.id && ship.hp > 0
    && Math.hypot(ship.x, ship.y) < 389 && ship.module !== 'Flank turret');
  if (module || boss && Math.hypot(boss.x, boss.y) < 400) return module ?? boss;
  let nearest: Enemy | undefined;
  for (const enemy of game.enemies) {
    if (enemy.hp <= 0 || Math.hypot(enemy.x, enemy.y) > 355) continue;
    if (!nearest || Math.hypot(enemy.x, enemy.y) < Math.hypot(nearest.x, nearest.y)) nearest = enemy;
  }
  return nearest;
}

it.each([['campaign', 50], ['endless', 30]] as const)('clears %s waves 1–%i on Commander using normal player actions', (mode: Mode, waves) => {
  const game = new Simulation('Commander', mode);
  const bosses: number[] = [];
  for (let wave = 1; wave <= waves; wave++) {
    expect(game.wave).toBe(wave);
    prepare(game);
    game.startWave();
    for (let ticks = 0; ticks < 9000 && game.phase === 'combat'; ticks++) {
      game.step(STEP);
      if (ticks % 30 !== 0) continue;
      const enemy = threat(game);
      if (!enemy) continue;
      if (enemy.parentId !== undefined || enemy.boss) {
        if (!bosses.includes(wave)) bosses.push(wave);
        game.setFocus(enemy.id);
      } else if (!isCloaked(enemy, game.time) && enemy.kind === 'carrier' && game.focus === null) game.setFocus(enemy.id);
      if (game.enemies.filter((ship) => distanceTo(ship, enemy) < 135).length >= 4 || enemy.boss || enemy.parentId !== undefined) {
        game.useAbility('emp', enemy);
        const lead = polar(38, angleTo(enemy, { x: 0, y: 0 }));
        game.useAbility('strike', { x: enemy.x + lead.x, y: enemy.y + lead.y });
        game.useAbility('overdrive');
      }
      if (game.station.hull < game.station.maxHull * 0.79) game.useAbility('repair');
    }
    expect(game.phase, `wave ${wave}, hull ${game.station.hull}, defence ${game.towers.length}, credits ${game.credits}, power ${game.powerUsed}/${game.station.power}, remaining ${game.enemiesRemaining}`)
      .toBe(mode === 'campaign' && wave === waves ? 'victory' : 'prep');
  }
  expect(bosses).toEqual(mode === 'campaign' ? [20, 35, 50] : [15, 30]);
  expect(game.station.hull).toBeGreaterThan(0);
}, 35_000);
