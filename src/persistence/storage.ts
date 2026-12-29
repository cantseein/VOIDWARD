import { DAMAGE_TYPES, DIFFICULTIES, ENEMY_KINDS, INNER_RADIUS, MAX_TOWERS, OUTER_RADIUS, TOWER_KINDS, TOWER_RADIUS } from '../data/combatConfig';
import type { Difficulty, EnemyKind, TowerKind } from '../data/combatConfig';
import { ABILITY_KEYS, RESEARCH_KEYS } from '../data/strategy';
import { PRIORITIES } from '../game/model';
import type { Checkpoint, Mode, Tower } from '../game/model';
import { towerStats } from '../game/simulation';
import { CAMPAIGN_LENGTH } from '../game/waves';

export const KEYS = { profile: 'voidward_profile_v1', checkpoint: 'voidward_checkpoint_v1', settings: 'voidward_settings_v1' } as const;
export const PRESETS = ['Low', 'Medium', 'High', 'Ultra'] as const;
export type Preset = typeof PRESETS[number];
export interface Settings {
  preset: Preset; fps: 30 | 60 | 'native'; resolution: 1 | 1.5 | 2; master: number; music: number; sfx: number; mute: boolean;
  reducedMotion: boolean; shake: number; particles: number; flashes: number; damageNumbers: boolean; contrast: boolean; performance: boolean;
  bloom: boolean; distortion: boolean; nebula: boolean;
}
export const DEFAULT_SETTINGS: Settings = { preset: 'High', fps: 'native', resolution: 2, master: 0.68, music: 0.38, sfx: 0.69, mute: false,
  reducedMotion: false, shake: 0.45, particles: 0.72, flashes: 0.65, damageNumbers: false, contrast: false, performance: false,
  bloom: true, distortion: true, nebula: true };
export interface Score { wave: number; kills: number; seed: number; difficulty: keyof typeof DIFFICULTIES }
export interface Profile {
  stages: number; runs: number; wins: number; kills: number; income: number; bosses: number; achievements: string[];
  encounters: EnemyKind[]; towers: TowerKind[]; scores: Score[]; tutorialSeen: boolean;
}
export interface Checkpoints { campaign?: Checkpoint; endless?: Checkpoint }
export const emptyProfile = (): Profile => ({ stages: 0, runs: 0, wins: 0, kills: 0, income: 0, bosses: 0,
  achievements: [], encounters: [], towers: [], scores: [], tutorialSeen: false });
export const difficultyAvailable = (profile: Profile, difficulty: Difficulty): boolean => difficulty !== 'Nightmare' || profile.stages >= 3;
export interface StoragePort { getItem(key: string): string | null; setItem(key: string, value: string): void }
type Dict = Record<string, unknown>;
type Validator<T> = (raw: unknown) => raw is T;
const record = (v: unknown): v is Dict => typeof v === 'object' && v !== null && !Array.isArray(v);
const finite = (v: unknown, min = 0, max = Number.MAX_SAFE_INTEGER): v is number => typeof v === 'number' && Number.isFinite(v) && v >= min && v <= max;
const integer = (v: unknown, min = 0, max = Number.MAX_SAFE_INTEGER): v is number => finite(v, min, max) && Number.isInteger(v);
const u32 = (v: unknown): v is number => integer(v, 0, 0xffffffff);
const oneOf = <T>(v: unknown, items: readonly T[]): v is T => items.includes(v as T);
const flags = (v: Dict, keys: string[]): boolean => keys.every((key) => typeof v[key] === 'boolean');
const numbers = (v: Dict, keys: readonly string[], min = 0, max = Number.MAX_SAFE_INTEGER): boolean => keys.every((key) => finite(v[key], min, max));
const kinds = <T>(v: unknown, values: readonly T[]): v is T[] => Array.isArray(v) && v.every((item) => oneOf(item, values)) && new Set(v).size === v.length;

export function isSettings(v: unknown): v is Settings {
  return record(v) && oneOf(v.preset, PRESETS) && oneOf(v.fps, [30, 60, 'native']) && oneOf(v.resolution, [1, 1.5, 2])
    && numbers(v, ['master', 'music', 'sfx', 'shake', 'particles', 'flashes'], 0, 1)
    && flags(v, ['mute', 'reducedMotion', 'damageNumbers', 'contrast', 'performance', 'bloom', 'distortion', 'nebula']);
}

export function isProfile(v: unknown): v is Profile {
  return record(v) && integer(v.stages, 0, 5) && ['runs', 'wins', 'kills', 'income', 'bosses'].every((key) => integer(v[key]))
    && kinds(v.encounters, ENEMY_KINDS) && kinds(v.towers, TOWER_KINDS) && typeof v.tutorialSeen === 'boolean'
    && Array.isArray(v.achievements) && v.achievements.length <= 24 && v.achievements.every((value) => typeof value === 'string' && /^[a-z-]{1,32}$/.test(value))
    && Array.isArray(v.scores) && v.scores.length <= 10 && v.scores.every((score: unknown) => record(score) && integer(score.wave, 1)
      && integer(score.kills) && u32(score.seed) && oneOf(score.difficulty, Object.keys(DIFFICULTIES)));
}

function isTower(value: unknown): value is Tower {
  if (!record(value) || !finite(value.x, -OUTER_RADIUS, OUTER_RADIUS) || !finite(value.y, -OUTER_RADIUS, OUTER_RADIUS)) return false;
  const distance = Math.hypot(value.x, value.y);
  return distance >= INNER_RADIUS - 1e-6 && distance <= OUTER_RADIUS + 1e-6 && integer(value.id, 1)
    && oneOf(value.kind, TOWER_KINDS) && integer(value.level, 1, 5)
    && (value.level >= 3 ? oneOf(value.branch, [0, 1]) : value.branch === null)
    && oneOf(value.priority, Object.keys(PRIORITIES)) && typeof value.fresh === 'boolean'
    && finite(value.angle, -20, 20) && numbers(value, ['cooldown', 'spent', 'damage', 'kills', 'spin', 'disabledUntil']);
}

export function isCheckpoint(v: unknown): v is Checkpoint {
  if (!record(v) || !oneOf(v.mode, ['campaign', 'endless']) || !oneOf(v.difficulty, Object.keys(DIFFICULTIES))
    || ![v.seed, v.rng, v.planSeed].every(u32) || !integer(v.wave, 1, v.mode === 'campaign' ? CAMPAIGN_LENGTH : Number.MAX_SAFE_INTEGER)
    || !integer(v.nextId, 1) || !numbers(v, ['time', 'credits', 'researchPoints', 'overdriveUntil', 'repairUntil', 'prepRemaining', 'kills', 'income', 'bossesDefeated', 'peakWave'])
    || !kinds(v.research, RESEARCH_KEYS) || !kinds(v.encountered, ENEMY_KINDS) || !kinds(v.deployed, TOWER_KINDS)
    || !record(v.readyAt) || !numbers(v.readyAt, ABILITY_KEYS) || !record(v.damageByType) || !numbers(v.damageByType, DAMAGE_TYPES)) return false;
  if (v.strike !== null && (!record(v.strike) || !finite(v.strike.x, -785, 785) || !finite(v.strike.y, -785, 785) || !finite(v.strike.until))) return false;
  if (!record(v.station) || !finite(v.station.maxHull, 1) || !finite(v.station.hull, 0, v.station.maxHull)
    || !integer(v.station.power, 14, 232) || !integer(v.station.reactorLevel, 0, 42) || !finite(v.station.lastDivert, -10)
    || !oneOf(v.station.reinforced, [0, 1, 2, 3, null]) || !Array.isArray(v.station.shields) || v.station.shields.length !== 4
    || !v.station.shields.every((shield: unknown) => record(shield) && finite(shield.charge, 0, 212) && finite(shield.lastHit, -10))) return false;
  if (!Array.isArray(v.towers) || v.towers.length > MAX_TOWERS || !v.towers.every(isTower)) return false;
  const towers: Tower[] = v.towers;
  const nextId = v.nextId;
  return towers.reduce((sum, tower) => sum + towerStats(tower).power, 0) <= v.station.power && new Set(towers.map((tower) => tower.id)).size === towers.length
    && towers.every((tower, index) => tower.id < nextId && towers.slice(index + 1).every((other) => Math.hypot(tower.x - other.x, tower.y - other.y) >= TOWER_RADIUS * 2 + 3 - 1e-6));
}

export function isCheckpoints(v: unknown): v is Checkpoints {
  return record(v) && (['campaign', 'endless'] as Mode[]).every((mode) => v[mode] === undefined || isCheckpoint(v[mode]) && v[mode].mode === mode);
}

function decode<T>(raw: string | null, validate: Validator<T>): T | undefined {
  if (raw === null) return undefined;
  try {
    const v: unknown = JSON.parse(raw);
    if (record(v) && v.schemaVersion === 1 && validate(v.data)) return v.data;
  } catch { /* Try the backup. */ }
  return undefined;
}

export function readSave<T>(storage: StoragePort, key: string, validate: Validator<T>, fallback: T): { value: T; warning: string } {
  try {
    const raw = storage.getItem(key);
    const value = decode(raw, validate);
    if (value !== undefined) return { value, warning: '' };
    const backup = storage.getItem(`${key}.bak`);
    const recovered = decode(backup, validate);
    if (recovered !== undefined) return { value: recovered, warning: 'Recovered saved data from the last valid backup.' };
    return { value: fallback, warning: raw === null && backup === null ? '' : 'Saved data could not be recovered. Default data loaded.' };
  } catch {
    return { value: fallback, warning: 'Local storage is unavailable in this browser session.' };
  }
}

export function writeSave<T>(storage: StoragePort, key: string, validate: Validator<T>, value: T): string {
  try {
    const next = JSON.stringify({ schemaVersion: 1, data: value });
    const prior = storage.getItem(key);
    if (next === prior) return '';
    if (prior !== null && decode(prior, validate) !== undefined) storage.setItem(`${key}.bak`, prior);
    storage.setItem(key, next);
    return '';
  } catch (error) {
    const quota = error instanceof Error && error.name === 'QuotaExceededError';
    return quota ? 'Storage is full. Your previous save is intact.' : 'Save unavailable. Your previous save is intact.';
  }
}
