import { expect, it } from 'vitest';
import { STEP } from '../../src/core/clock';
import { Simulation } from '../../src/game/simulation';
import { isCheckpoint, isCheckpoints, KEYS, readSave, writeSave } from '../../src/persistence/storage';

class MemoryStorage {
  readonly data = new Map<string, string>();
  failKey: string | undefined;
  getItem(key: string): string | null { return this.data.get(key) ?? null; }
  setItem(key: string, data: string): void {
    if (key === this.failKey) throw new DOMException('Quota exceeded', 'QuotaExceededError');
    this.data.set(key, data);
  }
}

it('round-trips a fully validated checkpoint and resumes a deterministic plan and cooldowns', () => {
  const game = new Simulation('Cadet', 'endless', 1234);
  const tower = game.build('rail', { x: 80, y: -150 });
  if (!tower) throw new Error('Expected legal tower');
  game.upgrade(tower.id);
  game.targetPriority(tower.id, 'fastest');
  game.divert(1);
  game.useAbility('overdrive');
  game.startWave();
  expect(game.checkpoint()).toBeNull();
  for (let i = 0; i < 2200 && game.phase === 'combat'; i++) game.step(STEP);
  const checkpoint = game.checkpoint();
  if (!checkpoint) throw new Error(`Expected prep, got ${game.phase}`);
  const storage = new MemoryStorage();
  expect(isCheckpoint(checkpoint)).toBe(true);
  expect(writeSave(storage, KEYS.checkpoint, isCheckpoints, { endless: checkpoint })).toBe('');
  const restored = readSave(storage, KEYS.checkpoint, isCheckpoints, {}).value.endless;
  if (!restored) throw new Error('Expected stored run');
  const clone = Simulation.fromCheckpoint(restored);
  expect(clone.checkpoint()).toEqual(checkpoint);
  expect(clone.plan).toEqual(game.plan);
  expect(clone.rng.next()).toEqual(game.rng.next());
  expect(isCheckpoint({ ...checkpoint, credits: 'bad' })).toBe(false);
  expect(isCheckpoint({ ...checkpoint, towers: [checkpoint.towers[0], checkpoint.towers[0]] })).toBe(false);
});

it('loads the previous valid backup on corruption, and protects a primary save on quota failure', () => {
  const storage = new MemoryStorage();
  const game = new Simulation();
  const before = game.checkpoint();
  if (!before) throw new Error('Expected prep snapshot');
  writeSave(storage, KEYS.checkpoint, isCheckpoints, { campaign: before });
  game.build('pulse', { x: 100, y: 0 });
  const after = game.checkpoint();
  if (!after) throw new Error('Expected prep snapshot');
  storage.failKey = KEYS.checkpoint;
  expect(writeSave(storage, KEYS.checkpoint, isCheckpoints, { campaign: after })).toMatch(/Storage is full/);
  expect(readSave(storage, KEYS.checkpoint, isCheckpoints, {}).value.campaign).toEqual(before);
  storage.failKey = undefined;
  writeSave(storage, KEYS.checkpoint, isCheckpoints, { campaign: after });
  storage.setItem(KEYS.checkpoint, 'broken');
  const recovered = readSave(storage, KEYS.checkpoint, isCheckpoints, {});
  expect(recovered.warning).toMatch(/Recovered/);
  expect(recovered.value.campaign).toEqual(before);
  storage.setItem(`${KEYS.checkpoint}.bak`, '{"schemaVersion":2,"data":{}}');
  expect(readSave(storage, KEYS.checkpoint, isCheckpoints, {}).warning).toMatch(/could not be recovered/);
});
