import { TAU } from '../core/geometry';
import type { Random } from '../core/random';
import { DIFFICULTIES } from '../data/combatConfig';
import type { Difficulty, EnemyKind } from '../data/combatConfig';
import type { Mode } from './model';

export const STAGES = ['First Contact', 'The Outer Siege', 'Broken Orbit', 'Into the Abyss', 'The Last Light'] as const;
export const CAMPAIGN_LENGTH = 50;
export const stageForWave = (wave: number): number => Math.min(4, Math.floor((wave - 1) / 10));
export type BossKind = 'harbinger' | 'sovereign' | 'horizon';
export type HazardKind = 'asteroids' | 'flare' | 'anomaly';
export const HAZARDS: Record<HazardKind, string> = {
  asteroids: 'Micro-Asteroid Drift', flare: 'Solar Flare', anomaly: 'Gravitational Anomaly',
};
export interface SpawnOrder { kind: EnemyKind; angle: number; at: number; offset: number; elite?: boolean; boss?: BossKind; asteroid?: boolean }
export interface WavePlan { name: string; transmission: string; vectors: number[]; orders: SpawnOrder[]; hazard?: HazardKind; boss?: BossKind }
type Symbol = 's' | 'w' | 'f' | 'i' | 'c' | 'a' | 'p' | 'd';
const FLEETS: Record<Symbol, EnemyKind> = { s: 'scout', w: 'swarmer', f: 'frigate', i: 'interceptor', c: 'cruiser', a: 'carrier', p: 'phantom', d: 'dreadnought' };
interface Pattern { name: string; mix: string; count: number; directions: number; spacing: number; note?: string; hazard?: HazardKind; boss?: BossKind }
const pattern = (name: string, mix: string, count: number, directions: number, spacing: number,
  note?: string, hazard?: HazardKind, boss?: BossKind): Pattern => ({ name, mix, count, directions, spacing, note, hazard, boss });

export const CAMPAIGN: readonly Pattern[] = [
  pattern('First Contact', 's', 7, 1, 0.49, 'Contacts inbound. Build on the approach vector and hold the line.'),
  pattern('Crossfire', 'ssw', 9, 2, 0.49, 'Two vectors. Watch the directional shields.'),
  pattern('Breakwater', 'sswf', 11, 3, 0.49, 'Frigates incoming. Keep a clean firing line for your railguns.'),
  pattern('Ash Sweep', 'wws', 15, 1, 0.25, 'Tight clusters inbound. Plasma platforms can clear a whole formation.'),
  pattern('Pincer', 'sfwsw', 16, 2, 0.4),
  pattern('Spearpoint', 'fsswf', 18, 2, 0.36),
  pattern('Crosswinds', 'sswwwf', 20, 3, 0.28),
  pattern('Tripwire', 'fwwfss', 21, 3, 0.34),
  pattern('Blindside', 'wswfs', 23, 3, 0.25),
  pattern('Rimfall', 'fwsfww', 28, 4, 0.28, 'First contact logged. The next fleet is already burning toward us.'),
  pattern('Afterburn', 'ifwsis', 26, 2, 0.28, 'Interceptors can outrun conventional fire. Tesla arrays are cleared for deployment.'),
  pattern('Holding Pattern', 'iwwf', 31, 3, 0.25, 'Gravity fields can group ships for plasma fire.'),
  pattern('Iron Weather', 'csffw', 32, 2, 0.35),
  pattern('Shattered Wing', 'wiwiif', 34, 3, 0.22),
  pattern('Aegis Convoy', 'aficww', 35, 3, 0.32, 'Shield carriers are protecting the formation. Mark them for focus fire.'),
  pattern('Grindstone', 'cwfcia', 36, 2, 0.3),
  pattern('False Retreat', 'iwfaiw', 39, 4, 0.28),
  pattern('Lattice Break', 'accwiff', 40, 3, 0.28),
  pattern('Siege Line', 'cfiwacf', 44, 3, 0.3),
  pattern('The Harbinger', 'cawfi', 36, 3, 0.28, 'Capital ship inbound. Target its armour plates before burning down the core.', undefined, 'harbinger'),
  pattern('Broken Orbit', 'wipcf', 42, 3, 0.24, 'Fragment traffic detected. Missile batteries now available.', 'asteroids'),
  pattern('Wake Signature', 'pwiwap', 46, 4, 0.24, 'Phantoms on approach. Tesla, EMP, and gravity can reveal them.'),
  pattern('Hot Front', 'iawpcf', 49, 3, 0.25, 'Flare front inbound. Energy fire benefits while shield recovery slows.', 'flare'),
  pattern('Debris Wake', 'fpcicw', 52, 3, 0.25, undefined, 'asteroids'),
  pattern('Lens Crossing', 'wppiaci', 56, 4, 0.23, 'Gravitational anomaly detected outside the station.', 'anomaly'),
  pattern('Cold Relay', 'pcfaip', 60, 3, 0.25),
  pattern('Needle Storm', 'iwwpwiwp', 69, 4, 0.16, undefined, 'flare'),
  pattern('Graveyard Shift', 'ccfaipw', 65, 4, 0.24),
  pattern('Line of Shadow', 'ppaccif', 70, 4, 0.21, undefined, 'anomaly'),
  pattern('The Dark Passage', 'fpiwcaac', 76, 4, 0.22, undefined, 'asteroids'),
  pattern('Into the Abyss', 'dawcwp', 72, 3, 0.24, 'Siege batteries are charging. Singularity weapons are now authorised.'),
  pattern('Long Knives', 'piiwcda', 76, 4, 0.22, undefined, 'flare'),
  pattern('Outer Bombardment', 'dccaiwp', 80, 3, 0.24, undefined, 'anomaly'),
  pattern('Hive Screen', 'aawiwpc', 83, 4, 0.19),
  pattern('The Hive Sovereign', 'wwiaipc', 78, 3, 0.21, 'Destroy launch bays to stop the Sovereign flooding the grid.', 'asteroids', 'sovereign'),
  pattern('Crown of Shards', 'dfpwai', 88, 4, 0.21),
  pattern('Solar Knell', 'daiwdpc', 92, 4, 0.22, undefined, 'flare'),
  pattern('Full Encirclement', 'spcfiwad', 99, 5, 0.2, undefined, 'anomaly'),
  pattern('Sable Transit', 'pcddiafw', 95, 4, 0.2),
  pattern('Black Banner', 'cdadcwpi', 108, 4, 0.18, undefined, 'asteroids'),
  pattern('The Last Light', 'dpcwafii', 105, 4, 0.19, 'Station to all platforms. Hold the grid. We are the last signal left.'),
  pattern('Needle and Hammer', 'diwipcad', 111, 4, 0.19, undefined, 'anomaly'),
  pattern('Red Orbit', 'cdaippwa', 116, 5, 0.19, undefined, 'flare'),
  pattern('Riven Sky', 'ddcfapwi', 120, 4, 0.21),
  pattern('The Narrow Ring', 'paaddcwi', 124, 5, 0.17, undefined, 'asteroids'),
  pattern('Heavy Silence', 'dcdaawpi', 128, 4, 0.21, undefined, 'anomaly'),
  pattern('Blind Arc', 'ipwwaccd', 134, 5, 0.16),
  pattern('The Final Approach', 'ddddcaipw', 135, 4, 0.21, undefined, 'flare'),
  pattern('Terminal Front', 'adpdiwca', 148, 5, 0.18, undefined, 'asteroids'),
  pattern('The Event Horizon', 'dcaipdww', 145, 5, 0.17, 'Its gravity pylons are destabilising the grid. Focus them before the final pulse.', 'anomaly', 'horizon'),
];

const COST: Record<EnemyKind, number> = { scout: 2, swarmer: 1, frigate: 4, interceptor: 3, cruiser: 7, carrier: 7, phantom: 5, dreadnought: 15 };
const ENDLESS_MIX: EnemyKind[] = ['scout', 'swarmer', 'frigate', 'interceptor', 'cruiser', 'carrier', 'phantom', 'dreadnought'];
const ENDLESS_BOSSES: BossKind[] = ['harbinger', 'sovereign', 'horizon'];
const ENDLESS_HAZARDS: HazardKind[] = ['asteroids', 'flare', 'anomaly'];

export function wavePlan(wave: number, difficulty: Difficulty, rng: Random, mode: Mode = 'campaign'): WavePlan {
  const campaign = CAMPAIGN[wave - 1] ?? CAMPAIGN[0];
  if (!campaign) throw new Error('Missing first campaign pattern');
  const endless = mode === 'endless';
  const heading = wave === 1 ? -Math.PI / 2 + 0.38 : rng.next() * TAU;
  const directions = endless ? Math.min(6, 1 + Math.floor(wave / 6)) : campaign.directions;
  const vectors = Array.from({ length: directions }, (_, i) => heading + i * (directions === 2 ? 2.35 : TAU / directions));
  const orders: SpawnOrder[] = [];
  const hazard = endless && wave >= 7 && wave % 3 === 1 ? ENDLESS_HAZARDS[rng.index(ENDLESS_HAZARDS.length)] : endless ? undefined : campaign.hazard;
  const boss = endless && wave % 15 === 0 ? ENDLESS_BOSSES[(wave / 15 - 1) % ENDLESS_BOSSES.length] : endless ? undefined : campaign.boss;
  const scale = DIFFICULTIES[difficulty].count;
  const add = (kind: EnemyKind, i: number, spacing: number): void => {
    const angle = vectors[i % vectors.length] ?? heading;
    const wing = Math.floor(i / directions) % 7;
    orders.push({ kind, at: (i - (kind === 'swarmer' ? wing % 3 * 0.7 : 0)) * spacing,
      angle: angle + rng.between(-0.09, 0.09) + (wing - 3) * 0.039,
      offset: rng.between(-16, 16) + (kind === 'swarmer' ? Math.abs(wing - 3) * 5 : 0),
      elite: wave >= (endless ? 7 : 31) && rng.next() < Math.min(0.24, 0.045 + (wave - 25) * 0.004) });
  };
  if (endless) {
    let budget = Math.min(2800, Math.round((10 + wave * 4.1 + wave ** 1.44 * 0.57) * scale));
    const pool = ENDLESS_MIX.slice(0, Math.min(8, 2 + Math.floor(wave / 3)));
    while (budget > 0) {
      const allowed = pool.filter((kind) => COST[kind] <= budget);
      const kind = allowed[rng.index(allowed.length)] ?? 'swarmer';
      add(kind, orders.length, Math.max(0.085, 0.48 - wave * 0.009));
      budget -= COST[kind];
    }
  } else {
    const count = Math.round(campaign.count * scale);
    for (let i = 0; i < count; i++) add(FLEETS[campaign.mix[i % campaign.mix.length] as Symbol], i, campaign.spacing);
  }
  if (boss) orders.push({ kind: 'dreadnought', at: 2.8, angle: heading, offset: 45, elite: true, boss });
  orders.sort((a, b) => a.at - b.at);
  return { name: endless ? `Survival wave ${wave}` : campaign.name,
    transmission: endless ? (boss ? 'Capital signature detected. Prepare for a prolonged engagement.' : 'Sector scans uplinked. Review the inbound vectors.')
      : campaign.note ?? 'Multiple fleet signatures detected. Keep overlapping fields of fire.', vectors, orders,
    ...(hazard ? { hazard } : {}), ...(boss ? { boss } : {}) };
}
