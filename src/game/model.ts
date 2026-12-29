import type { Point } from '../core/geometry';
import type { DamageType, Difficulty, EnemyKind, Sector, TowerKind } from '../data/combatConfig';
import type { Ability, ResearchId } from '../data/strategy';
import type { BossKind, HazardKind } from './waves';

export type Phase = 'prep' | 'combat' | 'victory' | 'defeat';
export type Mode = 'campaign' | 'endless';
export type Priority = 'nearest' | 'station' | 'strongest' | 'weakest' | 'fastest' | 'elite' | 'support';
export const PRIORITIES: Record<Priority, string> = {
  nearest: 'Nearest', station: 'Closest to station', strongest: 'Highest HP', weakest: 'Lowest HP',
  fastest: 'Fastest', elite: 'Bosses / elites', support: 'Support',
};
export interface Shield { charge: number; lastHit: number }
export interface Station {
  hull: number; maxHull: number; power: number; reactorLevel: number;
  shields: [Shield, Shield, Shield, Shield]; reinforced: Sector | null; lastDivert: number;
}
export interface Tower extends Point {
  id: number; kind: TowerKind; level: number; branch: 0 | 1 | null; angle: number;
  cooldown: number; priority: Priority; spent: number; fresh: boolean; damage: number; kills: number;
  spin: number; disabledUntil: number;
}
export interface Enemy extends Point {
  id: number; kind: EnemyKind; px: number; py: number; angle: number; heading: number; age: number;
  hp: number; maxHp: number; shield: number; maxShield: number; armour: number; speed: number;
  radius: number; cooldown: number; elite: boolean;
  revealUntil: number; slowedUntil: number; slow: number; disruptedUntil: number; telegraph: boolean;
  boss?: BossKind; bossPhase?: number; nextSpecial?: number; shieldUntil?: number;
  parentId?: number; module?: string; slot?: number; asteroid?: boolean;
}
export interface Projectile extends Point {
  id: number; px: number; py: number; vx: number; vy: number; life: number;
  towerId: number; damage: number; type: DamageType; penetration: number; color: number;
  targetId?: number; splash?: number; inferno?: boolean; warhead?: boolean;
}
export interface Field extends Point {
  id: number; kind: 'gravity' | 'singularity' | 'inferno'; towerId: number; radius: number; duration: number;
  damage: number; pull: number; branch: 0 | 1 | null; tick: number;
}
export interface Drone extends Point {
  id: number; towerId: number; px: number; py: number; angle: number; cooldown: number; fuel: number; returning: boolean;
}
export interface Hazard extends Point { kind: HazardKind; warning: number; remaining: number; radius: number; triggered: boolean }
export type EffectKind = 'shot' | 'beam' | 'impact' | 'destroy' | 'shield' | 'build' | 'upgrade' | 'wave' | 'defeat' | 'victory'
  | 'arc' | 'blast' | 'decloak' | 'singularity' | 'telegraph' | 'boss' | 'phase' | 'hazard' | 'repair' | 'overdrive';
export interface Effect extends Point {
  kind: EffectKind; color: number; x2?: number; y2?: number; size?: number; amount?: number; tower?: TowerKind;
}

export interface Checkpoint {
  mode: Mode; difficulty: Difficulty; seed: number; wave: number; time: number; planSeed: number; rng: number;
  nextId: number; station: Station; towers: Tower[]; credits: number; researchPoints: number; research: ResearchId[];
  readyAt: Record<Ability, number>; overdriveUntil: number; repairUntil: number; strike: (Point & { until: number }) | null;
  prepRemaining: number; kills: number; income: number; damageByType: Record<DamageType, number>;
  encountered: EnemyKind[]; deployed: TowerKind[]; bossesDefeated: number; peakWave: number;
}
