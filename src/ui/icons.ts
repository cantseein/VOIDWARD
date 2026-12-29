import type { Ability } from '../data/strategy';
import type { TowerKind } from '../data/combatConfig';

const TOWER: Record<TowerKind, string> = {
  pulse: 'M5 15h5l4-4h6M5 9h5l4 4h6M9 6h2m-2 12h2', rail: 'M3 8h10l3 2h5v4h-5l-3 2H3m3-4h13',
  plasma: 'M3 12l4-6h8l5 6-5 6H7zM8 12h9m-5-3 4 3-4 3', tesla: 'M12 2 6 13h5l-1 9 8-12h-6z',
  gravity: 'M3 12a9 9 0 1 0 18 0 9 9 0 1 0-18 0m4 0a5 5 0 1 0 10 0 5 5 0 1 0-10 0m5-10v4m0 12v4',
  missile: 'M6 16 3 21l5-2m0-2 8-6 3-7-7 3-6 8m8-4 2-1m-4 7-2 4m-4-9-4 2',
  drone: 'M12 3 3 15l6-2 3 7 3-7 6 2zM12 6v7', singularity: 'M5 5c-9 10 14 21 14 9m0 5C28 9 5-2 5 10m4 2a3 3 0 1 0 6 0 3 3 0 1 0-6 0',
};
const TOOL: Record<Ability, string> = { emp: TOWER.tesla, strike: 'M5 19h14m-7-1V3m-4 8 4 4 4-4M4 7h3m10 0h3',
  repair: 'M9 4h6v5h5v6h-5v5H9v-5H4V9h5z', overdrive: 'M4 17a9 9 0 1 1 16 0m-8-4 4-6m-4 6v5' };

export function icon(name: TowerKind | Ability | 'brand' | 'settings' | 'research', size = 24): string {
  const path = name === 'brand' ? 'm12 2 9 5v10l-9 5-9-5V7zM12 5l5 7-5 7-5-7zM3 7l4 5-4 5m18-10-4 5 4 5'
    : name === 'settings' ? 'M4 7h16M4 12h16M4 17h16M8 5v4m8 1v4m-6 1v4'
    : name === 'research' ? 'M5 6h5v5H5zm9 7h5v5h-5zM7 11v5h7m0-10h5v4h-5zM10 8h4' : TOWER[name as TowerKind] ?? TOOL[name as Ability];
  return `<svg width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.45" stroke-linejoin="round" stroke-linecap="round" aria-hidden="true"><path d="${path}"/></svg>`;
}
