export const DAMAGE_TYPES = ['kinetic', 'energy', 'explosive', 'gravity'] as const;
export type DamageType = typeof DAMAGE_TYPES[number];
export const SHIELD_MULTIPLIER: Record<DamageType, number> = { kinetic: 0.85, energy: 1.35, explosive: 1, gravity: 1 };
export const SECTORS = ['North', 'East', 'South', 'West'] as const;
export type Sector = 0 | 1 | 2 | 3;
export const ORIGIN = { x: 0, y: 0 } as const;
export const INNER_RADIUS = 95;
export const OUTER_RADIUS = 322;
export const SPAWN_RADIUS = 565;
export const MAX_ENEMIES = 260;
export const MAX_PROJECTILES = 560;
export const MAX_TOWERS = 72;
export const TOWER_RADIUS = 17;
export const BASE_SHIELD = 115;
export const BASE_HULL = 460;

export const TOWERS = {
  pulse: { name: 'Pulse Cannon', short: 'Pulse', type: 'kinetic', color: 0xc297ff, cost: 105, power: 2, range: 190, damage: 20, interval: 0.39, penetration: 0.08, unlock: 1, description: 'Rapid kinetic fire for the first line of defence.' },
  rail: { name: 'Railgun', short: 'Railgun', type: 'kinetic', color: 0x8be4fc, cost: 190, power: 3, range: 345, damage: 86, interval: 1.45, penetration: 0.66, unlock: 1, description: 'Long-range hitscan with high armour penetration.' },
  plasma: { name: 'Plasma Launcher', short: 'Plasma', type: 'explosive', color: 0xffb86b, cost: 160, power: 3, range: 240, damage: 67, interval: 1.38, penetration: 0.1, unlock: 3, description: 'Lobs volatile plasma into tight formations.' },
  tesla: { name: 'Tesla Array', short: 'Tesla', type: 'energy', color: 0x65e6ed, cost: 220, power: 4, range: 218, damage: 45, interval: 0.88, penetration: 0.35, unlock: 11, description: 'Chaining arcs strip shields, interrupt weapons, and reveal cloaked ships.' },
  gravity: { name: 'Gravity Well', short: 'Gravity', type: 'gravity', color: 0xbb87ff, cost: 195, power: 3, range: 210, damage: 11, interval: 1.15, penetration: 1, unlock: 12, description: 'Pulls ships into a compact cluster and reveals Phantoms inside its core.' },
  missile: { name: 'Missile Battery', short: 'Missile', type: 'explosive', color: 0xff916e, cost: 270, power: 5, range: 358, damage: 111, interval: 1.85, penetration: 0.27, unlock: 21, description: 'Long-range homing missiles with explosive terminal payloads.' },
  drone: { name: 'Drone Hangar', short: 'Hangar', type: 'kinetic', color: 0x8de3ba, cost: 275, power: 5, range: 279, damage: 24, interval: 0.58, penetration: 0.22, unlock: 22, description: 'Launches autonomous craft that fire independently inside a flight leash.' },
  singularity: { name: 'Singularity Cannon', short: 'Singularity', type: 'gravity', color: 0xe4a7ff, cost: 675, power: 10, range: 336, damage: 64, interval: 12, penetration: 1, unlock: 31, description: 'Deploys a short-lived black hole that draws in and crushes enemy ships.' },
} as const satisfies Record<string, { name: string; short: string; type: DamageType; color: number; cost: number; power: number; range: number; damage: number; interval: number; penetration: number; unlock: number; description: string }>;
export type TowerKind = keyof typeof TOWERS;
export const TOWER_KINDS = Object.keys(TOWERS) as TowerKind[];

export const BRANCHES: Record<TowerKind, readonly [readonly [string, string], readonly [string, string]]> = {
  pulse: [['Overclocked Repeater', 'Faster firing and sustained-target spin-up.'], ['Piercing Autocannon', 'Slower, heavy armour-piercing rounds.']],
  rail: [['Mass Accelerator', 'Shreds armour and inflicts extra damage on capital hulls.'], ['Linear Annihilator', 'Extends the beam through up to four hulls.']],
  plasma: [['Thermonuclear Plasma', 'Larger blast and heavier splash damage.'], ['Residual Inferno', 'Leaves a lingering plasma field at the point of impact.']],
  tesla: [['Arc Network', 'Electricity chains across longer gaps to more targets.'], ['Neural Disruptor', 'Extends weapon disruption, slow, and decloak.']],
  gravity: [['Gravitational Anchor', 'Stronger movement suppression and short thruster stalls.'], ['Compression Field', 'Concentrates the field and pulls formations tighter.']],
  missile: [['Swarm Arsenal', 'Launches seeking salvos that prioritise agile craft.'], ['Siege Warhead', 'Extra damage against heavy hulls and shields.']],
  drone: [['Interceptor Wing', 'More agile drones with longer reach and fast-fighter priority.'], ['Assault Squadron', 'Heavy drones fire paired greaves at capital hulls.']],
  singularity: [['Event Horizon', 'Extends the field, duration, and crushing damage.'], ['Hawking Cascade', 'A brief field collapses into a massive shockwave.']],
};

export const ENEMIES = {
  scout: { name: 'Scout', hp: 47, shield: 0, armour: 0.04, speed: 104, radius: 9, range: 70, damage: 13, interval: 1.45, bounty: 22, color: 0xff596d, description: 'Fast vanguard craft that close to point-blank range.' },
  swarmer: { name: 'Swarmer', hp: 25, shield: 0, armour: 0, speed: 125, radius: 6, range: 64, damage: 8, interval: 1.1, bounty: 12, color: 0xff9a77, description: 'Compact formation fighters with fragile hulls.' },
  frigate: { name: 'Frigate', hp: 143, shield: 30, armour: 0.19, speed: 64, radius: 14, range: 141, damage: 22, interval: 1.95, bounty: 42, color: 0xff667f, description: 'An armoured warship with a short-range blaster.' },
  interceptor: { name: 'Interceptor', hp: 68, shield: 14, armour: 0.08, speed: 156, radius: 9, range: 102, damage: 18, interval: 1.18, bounty: 33, color: 0xff7c61, description: 'A fast flanker that makes periodic lateral jinks.' },
  cruiser: { name: 'Armoured Cruiser', hp: 420, shield: 42, armour: 0.54, speed: 45, radius: 21, range: 174, damage: 39, interval: 2.7, bounty: 84, color: 0xe88571, description: 'Layered armour deflects conventional kinetics.' },
  carrier: { name: 'Shield Carrier', hp: 235, shield: 184, armour: 0.21, speed: 51, radius: 18, range: 198, damage: 14, interval: 2.5, bounty: 82, color: 0xfa6f96, description: 'Restores shields on nearby fleet hulls.' },
  phantom: { name: 'Phantom', hp: 119, shield: 34, armour: 0.15, speed: 119, radius: 11, range: 116, damage: 28, interval: 1.6, bounty: 55, color: 0xff71b0, description: 'Cycles through cloak. EMP, Tesla, splash, and gravity reveal it.' },
  dreadnought: { name: 'Siege Dreadnought', hp: 1150, shield: 240, armour: 0.56, speed: 34, radius: 28, range: 289, damage: 81, interval: 4.6, bounty: 164, color: 0xff533d, description: 'Telegraphs heavy siege fire from inside the long-range defence ring.' },
} as const;
export type EnemyKind = keyof typeof ENEMIES;
export const ENEMY_KINDS = Object.keys(ENEMIES) as EnemyKind[];

export const DIFFICULTIES = {
  Cadet: { credits: 570, hp: 0.78, speed: 0.9, count: 0.85, threat: 0.8, bounty: 1.14 },
  Commander: { credits: 470, hp: 1, speed: 1, count: 1, threat: 1, bounty: 1 },
  Nightmare: { credits: 415, hp: 1.19, speed: 1.12, count: 1.2, threat: 1.22, bounty: 0.95 },
} as const;
export type Difficulty = keyof typeof DIFFICULTIES;
