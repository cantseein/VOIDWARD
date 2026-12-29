import { clamp, TAU } from '../core/geometry';
import { SHIELD_MULTIPLIER } from '../data/combatConfig';
import type { DamageType, Sector } from '../data/combatConfig';

export interface Durability { hp: number; shield: number; armour: number }

export function applyDamage(target: Durability, amount: number, type: DamageType, penetration = 0): number {
  const boost = SHIELD_MULTIPLIER[type];
  const shield = Math.min(target.shield, amount * boost);
  target.shield -= shield;
  const protection = type === 'gravity' ? 0 : clamp(target.armour * (1 - penetration), 0, 0.9);
  const hull = Math.min(target.hp, Math.max(0, amount - shield / boost) * (1 - protection));
  target.hp -= hull;
  return hull + shield;
}

/** Each exact boundary belongs to the sector clockwise of the boundary. */
export function sectorForAngle(angle: number): Sector {
  const normalized = ((angle + 3 * Math.PI / 4) % TAU + TAU) % TAU;
  return Math.floor(normalized / (Math.PI / 2)) as Sector;
}
