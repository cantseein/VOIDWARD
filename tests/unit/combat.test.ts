import { describe, expect, it } from 'vitest';
import { STEP } from '../../src/core/clock';
import { Simulation } from '../../src/game/simulation';
import { applyDamage, sectorForAngle } from '../../src/systems/damage';

describe('damage and station', () => {
  it('resolves shield multipliers, penetration and armour bypass', () => {
    const kinetic = { hp: 100, shield: 17, armour: 0.5 };
    expect(applyDamage(kinetic, 40, 'kinetic', 0.5)).toBe(32);
    expect(kinetic).toEqual({ hp: 85, shield: 0, armour: 0.5 });
    const energy = { hp: 100, shield: 50, armour: 0.8 };
    expect(applyDamage(energy, 20, 'energy')).toBe(27);
    expect(energy.shield).toBe(23);
    expect(applyDamage({ hp: 100, shield: 0, armour: 0.8 }, 42, 'gravity')).toBe(42);
  });

  it('assigns clockwise boundaries and diverts independent shield capacity and regeneration', () => {
    expect([-135, -90, -45, 0, 45, 90, 135, 180, 225].map((d) => sectorForAngle(d * Math.PI / 180)))
      .toEqual([0, 0, 1, 1, 2, 2, 3, 3, 0]);
    const game = new Simulation();
    expect(game.divert(0)).toBe(true);
    expect(game.shieldMax(0)).toBe(172.5);
    expect(game.shieldMax(2)).toBe(86.25);
    expect(game.divert(1)).toBe(false);
    game.damageStation(-Math.PI / 2, 145);
    expect(game.station.hull).toBe(430);
    expect(game.station.shields[0].charge).toBe(0);
    expect(game.station.shields[1].charge).toBe(115);
    for (let i = 0; i < 239; i++) game.step(STEP);
    expect(game.station.shields[0].charge).toBe(0);
    for (let i = 0; i < 65; i++) game.step(STEP);
    expect(game.station.shields[0].charge).toBeGreaterThan(29);
    expect(game.divert(null)).toBe(true);
  });
});

it('conserves placement and upgrade resources on invalid operations and enforces resale', () => {
  const game = new Simulation();
  expect(game.build('pulse', { x: 0, y: 0 })).toBeNull();
  expect(game.build('pulse', { x: NaN, y: 190 })).toBeNull();
  const first = game.build('rail', { x: 200, y: 0 });
  expect(first).not.toBeNull();
  if (!first) throw new Error('Expected a tower');
  expect(game.build('pulse', { x: 199, y: 0 })).toBeNull();
  expect(game.sellValue(first)).toBe(190);
  expect(game.upgrade(first.id)).toBe(true);
  expect(game.sellValue(first)).toBe(first.spent);
  expect(game.startWave(false)).toBe(true);
  expect(game.sellValue(first)).toBe(Math.floor(first.spent * 0.75));
  game.station.power = game.powerUsed;
  const credits = game.credits;
  expect(game.build('pulse', { x: -200, y: 0 })).toBeNull();
  expect(game.credits).toBe(credits);
  expect(game.towers).toHaveLength(1);
  expect(game.sell(first.id)).toBe(true);
  expect(game.powerUsed).toBe(0);
});

it('can clear the starter operation with legal placement and experience defeat with no defence', () => {
  const game = new Simulation();
  expect(game.build('rail', { x: 55, y: -142 })).not.toBeNull();
  expect(game.build('pulse', { x: 95, y: -218 })).not.toBeNull();
  expect(game.build('pulse', { x: -96, y: 110 })).not.toBeNull();
  for (let wave = 1; wave <= 3; wave++) {
    expect(game.startWave()).toBe(true);
    for (let i = 0; i < 3600 && game.phase === 'combat'; i++) game.step(STEP);
    if (wave === 1) game.build('rail', { x: 90, y: 125 });
    if (wave === 2) game.build('rail', { x: -135, y: -34 });
  }
  expect(game.phase).toBe('prep');
  expect(game.wave).toBe(4);
  expect(game.kills).toBe(27);
  const abandoned = new Simulation();
  abandoned.startWave();
  for (let i = 0; i < 3600 && abandoned.phase === 'combat'; i++) abandoned.step(STEP);
  expect(abandoned.phase).toBe('defeat');
});
