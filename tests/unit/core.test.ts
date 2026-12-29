import { describe, expect, it } from 'vitest';
import { DualClock, STEP } from '../../src/core/clock';
import { sweptCircle } from '../../src/core/geometry';
import { Random } from '../../src/core/random';
import { SpatialHash } from '../../src/core/spatial';

describe('dual clock', () => {
  it('runs fixed steps at native, fast and paused speeds while keeping presentation alive', () => {
    const clock = new DualClock();
    const steps: number[] = [];
    const frames: number[] = [];
    const advance = (t: number) => clock.advance(t, (dt) => steps.push(dt), (dt) => frames.push(dt));
    advance(0);
    expect(advance(1000 / 60)).toBe(1);
    clock.speed = 4;
    expect(advance(2000 / 60)).toBe(4);
    expect(advance(150)).toBe(8);
    clock.speed = 0;
    expect(advance(166)).toBe(0);
    expect(steps).toEqual(Array(13).fill(STEP));
    expect(frames.at(-1)).toBeCloseTo(0.016);
  });

  it('caps presentation separately from simulation', () => {
    const clock = new DualClock();
    clock.rate = 30;
    let steps = 0;
    let frames = 0;
    for (let i = 0; i <= 120; i++) clock.advance(i * 1000 / 120, () => steps++, () => frames++);
    expect(steps).toBe(60);
    expect(frames).toBeGreaterThanOrEqual(29);
    expect(frames).toBeLessThanOrEqual(30);
  });
});

it('restores a gameplay random stream independently of cosmetic draws', () => {
  const sim = new Random(0x123456);
  const fx = new Random(0x765432);
  const first = sim.next();
  expect(first).toBe(new Random(0x123456).next());
  const restored = new Random(sim.state);
  for (let i = 0; i < 80; i++) fx.next();
  expect(sim.next()).toBe(restored.next());
});

it('queries signed grid cells and sweeps high-speed shots across small hulls', () => {
  const grid = new SpatialHash(20);
  grid.insert({ x: -2, y: -8 });
  grid.insert({ x: 12, y: 17 });
  const hits: number[] = [];
  grid.around({ x: 0, y: 0 }, 14, (_, squared) => hits.push(squared));
  expect(hits).toEqual([68]);
  expect(sweptCircle({ x: -70, y: 2 }, { x: 70, y: 2 }, { x: 0, y: 0 }, 3)).toBeCloseTo(0.484, 3);
  expect(sweptCircle({ x: -70, y: 4 }, { x: 70, y: 4 }, { x: 0, y: 0 }, 3)).toBe(Infinity);
});
