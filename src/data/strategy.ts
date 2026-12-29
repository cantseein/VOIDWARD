import type { BossKind } from '../game/waves';

export const ABILITIES = {
  emp: { name: 'EMP Burst', key: 'Q', cooldown: 22, radius: 155, color: 0x65e6ed, description: 'Strips shields, decloaks Phantoms, and disrupts weapons.' },
  strike: { name: 'Orbital Strike', key: 'W', cooldown: 30, radius: 136, color: 0xffb86b, description: 'Marks a target for a delayed high-damage blast.' },
  repair: { name: 'Emergency Repair', key: 'E', cooldown: 40, radius: 0, color: 0x8de3ba, description: 'Restores hull over three seconds.' },
  overdrive: { name: 'Reactor Overdrive', key: 'R', cooldown: 37, radius: 0, color: 0xc997ff, description: 'Boosts tower firing and shield regeneration for eight seconds.' },
} as const;
export type Ability = keyof typeof ABILITIES;
export const ABILITY_KEYS = Object.keys(ABILITIES) as Ability[];

export const RESEARCH = {
  rifling: { branch: 'Kinetic', name: 'Phase Rifling', cost: 2, description: 'Pulse and Railgun rounds bypass 18% more armour.' },
  firingLine: { branch: 'Kinetic', name: 'Firing Line', cost: 3, requires: 'rifling', description: 'Pulse, Railgun and Plasma range increases by 36.' },
  resonator: { branch: 'Energy', name: 'Resonance Lattice', cost: 2, description: 'Tesla shield damage rises by 25%.' },
  inversion: { branch: 'Energy', name: 'Counterphase Inversion', cost: 3, requires: 'resonator', description: 'EMP affects a wider radius and disables enemy weapons for 50% longer.' },
  guidance: { branch: 'Missile', name: 'Predictive Guidance', cost: 2, description: 'Missile steering is 45% faster.' },
  payload: { branch: 'Missile', name: 'Fragmenting Payload', cost: 3, requires: 'guidance', description: 'Missile blast radius grows 30%.' },
  ballast: { branch: 'Gravitational', name: 'Tidal Ballast', cost: 2, description: 'Gravity Well pulls 30% harder without changing the movement floor.' },
  horizon: { branch: 'Gravitational', name: 'Horizon Lattice', cost: 3, requires: 'ballast', description: 'Singularity fields persist for 1.4 additional seconds.' },
  sortie: { branch: 'Drone', name: 'Extended Sortie', cost: 2, description: 'Drones fly for 3 more seconds before docking.' },
  vector: { branch: 'Drone', name: 'Vector Link', cost: 3, requires: 'sortie', description: 'Drones fire at enemies up to 35 units farther away.' },
  emitters: { branch: 'Shield Engineering', name: 'Distributed Emitters', cost: 2, description: 'Add 26 capacity to each directional shield.' },
  recharge: { branch: 'Shield Engineering', name: 'Rapid Recharge', cost: 3, requires: 'emitters', description: 'Shields begin recharging after 3 seconds.' },
  capacitors: { branch: 'Reactor Engineering', name: 'Cascade Capacitors', cost: 2, description: 'Increase reactor capacity by 8.' },
  flux: { branch: 'Reactor Engineering', name: 'Regenerative Flux', cost: 3, requires: 'capacitors', description: 'Overdrive recharges 8 seconds sooner.' },
  plating: { branch: 'Station Infrastructure', name: 'Ablative Keel', cost: 2, description: 'Increase maximum hull by 120 and repair that amount immediately.' },
  medbay: { branch: 'Station Infrastructure', name: 'Auxiliary Repair Grid', cost: 3, requires: 'plating', description: 'Emergency Repair restores up to 230 hull.' },
} as const;
export type ResearchId = keyof typeof RESEARCH;
export const RESEARCH_KEYS = Object.keys(RESEARCH) as ResearchId[];
export const BOSSES = {
  harbinger: { name: 'The Harbinger', hp: 5100, shield: 750, range: 242, damage: 69, interval: 5.1, subsystems: ['Armour plate', 'Armour plate', 'Flank turret', 'Flank turret'], bounty: 550, color: 0xff756a },
  sovereign: { name: 'The Hive Sovereign', hp: 10000, shield: 1850, range: 250, damage: 88, interval: 5.4, subsystems: ['Launch bay', 'Launch bay', 'Launch bay', 'Launch bay'], bounty: 910, color: 0xff78aa },
  horizon: { name: 'The Event Horizon', hp: 22400, shield: 4500, range: 264, damage: 107, interval: 5.7, subsystems: ['Gravity pylon', 'Gravity pylon', 'Gravity pylon', 'Gravity pylon'], bounty: 1400, color: 0xe3a6ff },
} as const satisfies Record<BossKind, { name: string; hp: number; shield: number; range: number; damage: number; interval: number; subsystems: readonly string[]; bounty: number; color: number }>;
