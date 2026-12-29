import { angleTo, clamp, distanceTo, polar, sweptCircle } from '../core/geometry';
import type { Point } from '../core/geometry';
import { Random } from '../core/random';
import { SpatialHash } from '../core/spatial';
import { BASE_HULL, BASE_SHIELD, DIFFICULTIES, ENEMIES, INNER_RADIUS, MAX_ENEMIES, MAX_PROJECTILES,
  MAX_TOWERS, ORIGIN, OUTER_RADIUS, SPAWN_RADIUS, TOWERS, TOWER_RADIUS } from '../data/combatConfig';
import type { DamageType, Difficulty, Sector, TowerKind } from '../data/combatConfig';
import { ABILITIES, BOSSES, RESEARCH } from '../data/strategy';
import type { Ability, ResearchId } from '../data/strategy';
import { applyDamage, sectorForAngle } from '../systems/damage';
import type { Checkpoint, Drone, Effect, Enemy, Field, Hazard, Mode, Phase, Priority, Projectile, Station, Tower } from './model';
import { CAMPAIGN_LENGTH, stageForWave, wavePlan } from './waves';
import type { SpawnOrder, WavePlan } from './waves';

export interface TowerStats { damage: number; interval: number; range: number; power: number; penetration: number }

export function towerStats(tower: Pick<Tower, 'kind' | 'level' | 'branch'>): TowerStats {
  const def = TOWERS[tower.kind];
  const stats: TowerStats = { damage: def.damage * 1.38 ** (tower.level - 1), interval: def.interval * 0.93 ** (tower.level - 1),
    range: def.range + (tower.level - 1) * 12, power: def.power + tower.level - 1, penetration: def.penetration };
  if (tower.branch === null) return stats;
  if (tower.kind === 'pulse' && tower.branch === 0) { stats.interval *= 0.69; stats.damage *= 0.92; }
  if (tower.kind === 'pulse' && tower.branch === 1) { stats.interval *= 1.63; stats.damage *= 1.85; stats.penetration = 0.82; }
  if (tower.kind === 'rail' && tower.branch === 0) { stats.damage *= 1.53; stats.penetration = 0.91; }
  if (tower.kind === 'rail' && tower.branch === 1) { stats.damage *= 0.85; stats.range += 31; }
  if (tower.kind === 'plasma' && tower.branch === 0) { stats.damage *= 1.21; stats.interval *= 1.13; }
  if (tower.kind === 'tesla' && tower.branch === 1) stats.damage *= 1.13;
  if (tower.kind === 'missile' && tower.branch === 0) stats.damage *= 0.62;
  if (tower.kind === 'missile' && tower.branch === 1) { stats.damage *= 1.63; stats.interval *= 1.22; }
  if (tower.kind === 'drone' && tower.branch === 0) { stats.interval *= 0.76; stats.range += 28; }
  if (tower.kind === 'drone' && tower.branch === 1) stats.damage *= 1.17;
  return stats;
}

export function isCloaked(enemy: Enemy, time: number): boolean {
  return enemy.kind === 'phantom' && enemy.age % 8 < 3 && enemy.revealUntil <= time;
}

export class Simulation {
  readonly rng: Random;
  readonly station: Station = { hull: BASE_HULL, maxHull: BASE_HULL, power: 14, reactorLevel: 0,
    shields: [{ charge: BASE_SHIELD, lastHit: -10 }, { charge: BASE_SHIELD, lastHit: -10 },
      { charge: BASE_SHIELD, lastHit: -10 }, { charge: BASE_SHIELD, lastHit: -10 }], reinforced: null, lastDivert: -10 };
  readonly towers: Tower[] = [];
  readonly enemies: Enemy[] = [];
  readonly projectiles: Projectile[] = [];
  readonly fields: Field[] = [];
  readonly drones: Drone[] = [];
  readonly research = new Set<ResearchId>();
  readonly readyAt: Record<Ability, number> = { emp: 0, strike: 0, repair: 0, overdrive: 0 };
  readonly damageByType: Record<DamageType, number> = { kinetic: 0, energy: 0, explosive: 0, gravity: 0 };
  readonly encountered = new Set<Enemy['kind']>();
  readonly deployed = new Set<TowerKind>();
  researchPoints = 0;
  hazard: Hazard | null = null;
  prepRemaining = 40;
  overdriveUntil = 0;
  repairUntil = 0;
  private strike: (Point & { until: number }) | null = null;
  private effects: Effect[] = [];
  private readonly grid = new SpatialHash<Enemy>();
  private nextId = 1;
  private planSeed: number;
  private spawnCursor = 0;
  private combatTime = 0;
  time = 0;
  phase: Phase = 'prep';
  wave = 1;
  credits: number;
  plan: WavePlan;
  focus: number | null = null;
  kills = 0;
  income = 0;
  bossesDefeated = 0;
  peakWave = 0;

  constructor(readonly difficulty: Difficulty = 'Commander', readonly mode: Mode = 'campaign', readonly seed = 0x4b7661) {
    this.rng = new Random(seed);
    this.planSeed = this.rng.state;
    this.credits = DIFFICULTIES[difficulty].credits;
    this.plan = wavePlan(1, difficulty, this.rng, mode);
  }

  get powerUsed(): number { return this.towers.reduce((total, tower) => total + towerStats(tower).power, 0); }
  get enemiesRemaining(): number { return this.enemies.length + (this.phase === 'combat' ? this.plan.orders.length - this.spawnCursor : 0); }
  get reactorCost(): number { return 135 + this.station.reactorLevel * 65; }
  get repairCost(): number { return 55; }
  get stage(): number { return stageForWave(this.wave); }
  get activeBoss(): Enemy | undefined { return this.enemies.find((enemy) => enemy.boss && enemy.hp > 0); }
  get strikeTarget(): (Point & { until: number }) | null { return this.strike; }
  get overdrive(): boolean { return this.overdriveUntil > this.time; }
  get solarFlare(): boolean { return this.hazard?.kind === 'flare' && this.hazard.warning <= 0; }

  shieldMax(sector: Sector): number { return (BASE_SHIELD + (this.research.has('emitters') ? 26 : 0)) * this.shieldMultiplier(sector); }

  stats(tower: Tower): TowerStats {
    const stats = towerStats(tower);
    if ((tower.kind === 'pulse' || tower.kind === 'rail' || tower.kind === 'plasma') && this.research.has('firingLine')) stats.range += 36;
    if ((tower.kind === 'pulse' || tower.kind === 'rail') && this.research.has('rifling')) stats.penetration = Math.min(1, stats.penetration + 0.18);
    if (tower.kind === 'tesla' && this.solarFlare) stats.damage *= 1.2;
    return stats;
  }

  buyResearch(id: ResearchId): boolean {
    const node = RESEARCH[id];
    if (!node || this.research.has(id) || this.researchPoints < node.cost || this.phase === 'victory' || this.phase === 'defeat') return false;
    if ('requires' in node && !this.research.has(node.requires)) return false;
    this.researchPoints -= node.cost;
    this.research.add(id);
    if (id === 'capacitors') this.station.power += 8;
    if (id === 'plating') { this.station.maxHull += 120; this.station.hull += 120; }
    this.emit({ ...ORIGIN, kind: 'upgrade', color: 0xc9a1ff, size: 80 });
    return true;
  }

  abilityCooldown(ability: Ability): number { return Math.max(0, this.readyAt[ability] - this.time); }
  abilityDuration(ability: Ability): number { return ABILITIES[ability].cooldown - (ability === 'overdrive' && this.research.has('flux') ? 8 : 0); }

  useAbility(ability: Ability, point?: Point): boolean {
    if (this.phase === 'victory' || this.phase === 'defeat' || this.abilityCooldown(ability) > 0) return false;
    if (ability === 'emp' || ability === 'strike') {
      if (!point || !Number.isFinite(point.x) || !Number.isFinite(point.y) || Math.hypot(point.x, point.y) > 785) return false;
      if (ability === 'strike') {
        this.strike = { x: point.x, y: point.y, until: this.time + 1.15 };
        this.emit({ ...point, kind: 'telegraph', color: ABILITIES.strike.color, size: 136 });
      } else {
        const inversion = this.research.has('inversion');
        const radius = ABILITIES.emp.radius * (inversion ? 1.28 : 1);
        for (const enemy of this.enemies) {
          if (distanceTo(enemy, point) > radius) continue;
          this.reveal(enemy, inversion ? 6 : 4);
          this.slow(enemy, 0.51, 2.8);
          enemy.disruptedUntil = Math.max(enemy.disruptedUntil, this.time + (inversion ? 5.4 : 3.6));
          enemy.shield = Math.max(0, enemy.shield * 0.25 - 95);
        }
        this.emit({ ...point, kind: 'blast', color: ABILITIES.emp.color, size: radius });
      }
    } else if (ability === 'repair') {
      if (this.station.hull === this.station.maxHull) return false;
      this.repairUntil = this.time + 3;
      this.emit({ ...ORIGIN, kind: 'repair', color: ABILITIES.repair.color, size: 85 });
    } else {
      this.overdriveUntil = this.time + 8;
      this.emit({ ...ORIGIN, kind: 'overdrive', color: ABILITIES.overdrive.color, size: 106 });
    }
    this.readyAt[ability] = this.time + this.abilityDuration(ability);
    return true;
  }

  private shieldMultiplier(sector: Sector): number {
    if (sector === this.station.reinforced) return 1.5;
    return this.station.reinforced !== null && (this.station.reinforced + 2) % 4 === sector ? 0.75 : 1;
  }

  divert(sector: Sector | null): boolean {
    if (this.time - this.station.lastDivert < 5 || this.phase === 'defeat' || this.phase === 'victory') return false;
    const next = this.station.reinforced === sector ? null : sector;
    if (this.station.reinforced === next) return false;
    this.station.reinforced = next;
    this.station.lastDivert = this.time;
    this.station.shields.forEach((shield, index) => { shield.charge = Math.min(shield.charge, this.shieldMax(index as Sector)); });
    return true;
  }

  damageStation(angle: number, damage: number): void {
    const sector = sectorForAngle(angle);
    const shield = this.station.shields[sector];
    const absorbed = Math.min(shield.charge, damage);
    shield.charge -= absorbed;
    shield.lastHit = this.time;
    this.station.hull = Math.max(0, this.station.hull - damage + absorbed);
    const impact = polar(65, angle);
    this.emit({ ...impact, kind: 'shield', color: absorbed > 0 ? 0x65e6ed : 0xff596d, size: 24, amount: damage });
    if (this.station.hull === 0 && this.phase !== 'defeat') {
      this.phase = 'defeat';
      this.emit({ ...ORIGIN, kind: 'defeat', color: 0xff596d, size: 170 });
    }
  }

  placementProblem(kind: TowerKind, point: Point): string | null {
    if (!Number.isFinite(point.x) || !Number.isFinite(point.y)) return 'Invalid coordinates';
    if (this.phase !== 'prep' && this.phase !== 'combat') return 'Run is complete';
    const def = TOWERS[kind];
    if (this.mode === 'campaign' && this.wave < def.unlock) return `Unlocks at wave ${def.unlock}`;
    const distance = Math.hypot(point.x, point.y);
    if (distance < INNER_RADIUS || distance > OUTER_RADIUS) return 'Outside construction orbit';
    if (this.towers.some((tower) => distanceTo(point, tower) < TOWER_RADIUS * 2 + 3)) return 'Platform overlap';
    if (this.towers.length >= MAX_TOWERS) return 'Platform limit reached';
    if (this.credits < def.cost) return 'Insufficient credits';
    if (this.powerUsed + def.power > this.station.power) return 'Insufficient reactor power';
    return null;
  }

  build(kind: TowerKind, point: Point): Tower | null {
    if (this.placementProblem(kind, point)) return null;
    const def = TOWERS[kind];
    const tower: Tower = { x: point.x, y: point.y, kind, id: this.nextId++, level: 1, branch: null,
      angle: Math.atan2(point.y, point.x), cooldown: 0, priority: 'nearest', spent: def.cost,
      fresh: this.phase === 'prep', damage: 0, kills: 0, spin: 0, disabledUntil: 0 };
    this.credits -= def.cost;
    this.towers.push(tower);
    this.deployed.add(kind);
    this.emit({ ...point, kind: 'build', color: def.color, size: 27 });
    return tower;
  }

  upgradeCost(tower: Tower): number { return Math.round(TOWERS[tower.kind].cost * (0.58 + tower.level * 0.24)); }

  upgrade(id: number, branch?: 0 | 1): boolean {
    const tower = this.towers.find((item) => item.id === id);
    if (!tower || tower.level >= 5 || this.phase === 'defeat' || this.phase === 'victory') return false;
    if (tower.level === 2 ? branch !== 0 && branch !== 1 : branch !== undefined) return false;
    const cost = this.upgradeCost(tower);
    const proposed = towerStats({ ...tower, level: tower.level + 1, branch: branch ?? tower.branch });
    if (this.credits < cost || this.powerUsed + proposed.power - towerStats(tower).power > this.station.power) return false;
    this.credits -= cost;
    tower.level++;
    tower.branch = branch ?? tower.branch;
    tower.spent += cost;
    this.emit({ ...tower, kind: 'upgrade', color: TOWERS[tower.kind].color, size: 32 });
    return true;
  }

  sellValue(tower: Tower): number { return Math.floor(tower.spent * (tower.fresh ? 1 : 0.75)); }

  sell(id: number): boolean {
    const index = this.towers.findIndex((item) => item.id === id);
    const tower = this.towers[index];
    if (!tower || this.phase === 'defeat' || this.phase === 'victory') return false;
    this.credits += this.sellValue(tower);
    this.towers.splice(index, 1);
    return true;
  }

  targetPriority(id: number, priority: Priority): void {
    const tower = this.towers.find((item) => item.id === id);
    if (tower) tower.priority = priority;
  }

  setFocus(id: number | null): boolean {
    if (id !== null && !this.enemies.some((enemy) => enemy.id === id && !isCloaked(enemy, this.time))) return false;
    this.focus = id;
    return true;
  }

  repair(): boolean {
    if (this.phase !== 'prep' || this.credits < this.repairCost || this.station.hull >= this.station.maxHull) return false;
    this.credits -= this.repairCost;
    this.station.hull = Math.min(this.station.maxHull, this.station.hull + 118);
    this.emit({ ...ORIGIN, kind: 'upgrade', color: 0x65e6ed, size: 70 });
    return true;
  }

  expandReactor(): boolean {
    if (this.credits < this.reactorCost || this.phase === 'defeat' || this.phase === 'victory' || this.station.reactorLevel >= 42) return false;
    this.credits -= this.reactorCost;
    this.station.reactorLevel++;
    this.station.power += 5;
    return true;
  }

  startWave(early = true): boolean {
    if (this.phase !== 'prep') return false;
    if (early) this.earn(20 + Math.min(50, this.wave * 3));
    this.phase = 'combat';
    this.peakWave = Math.max(this.peakWave, this.wave);
    this.spawnCursor = 0;
    this.combatTime = 0;
    if (this.plan.hazard) {
      const point = polar(this.plan.hazard === 'asteroids' ? SPAWN_RADIUS : 232, this.plan.vectors[0] ?? 0);
      this.hazard = { ...point, kind: this.plan.hazard, warning: 5, remaining: this.plan.hazard === 'anomaly' ? 13 : 10,
        radius: this.plan.hazard === 'asteroids' ? 115 : 132, triggered: false };
    }
    for (const tower of this.towers) tower.fresh = false;
    this.emit({ ...ORIGIN, kind: 'wave', color: 0xc094ff });
    return true;
  }

  private earn(amount: number): void { this.credits += amount; this.income += amount; }

  private spawn(order: SpawnOrder): Enemy {
    const stats = ENEMIES[order.kind];
    const difficulty = DIFFICULTIES[this.difficulty];
    const point = polar(SPAWN_RADIUS + order.offset, order.angle);
    const scale = 1 + (this.wave - 1) * (this.mode === 'endless' ? 0.035 : 0.016);
    const elite = Boolean(order.elite);
    const boss = order.boss ? BOSSES[order.boss] : undefined;
    const bossScale = this.mode === 'endless' ? 0.72 + this.wave * 0.023 : 1;
    const hp = (boss ? boss.hp * bossScale : order.asteroid ? 95 : stats.hp * scale * (elite ? 1.6 : 1)) * difficulty.hp;
    const shield = (boss ? boss.shield * bossScale : order.asteroid ? 0 : stats.shield * scale * (elite ? 1.4 : 1)) * difficulty.hp;
    const enemy: Enemy = { ...point, px: point.x, py: point.y, heading: order.angle, angle: order.angle + Math.PI,
      id: this.nextId++, kind: order.kind, age: 0, hp, maxHp: hp, shield, maxShield: shield, armour: stats.armour,
      radius: stats.radius, speed: stats.speed * difficulty.speed, cooldown: stats.interval * 0.72, elite,
      revealUntil: 0, slowedUntil: 0, slow: 0, disruptedUntil: 0, telegraph: false };
    this.enemies.push(enemy);
    if (order.asteroid) {
      enemy.asteroid = true;
      enemy.radius = 12;
      enemy.armour = 0.12;
      enemy.speed = 52;
    } else if (boss && order.boss) {
      enemy.boss = order.boss;
      enemy.bossPhase = 1;
      enemy.nextSpecial = 2;
      enemy.radius = 49;
      enemy.speed = 39;
      this.emit({ ...point, kind: 'boss', color: boss.color, size: 85 });
      boss.subsystems.forEach((module, slot) => {
        const moduleHp = hp * (order.boss === 'sovereign' ? 0.074 : 0.048);
        this.enemies.push({ ...enemy, id: this.nextId++, hp: moduleHp, maxHp: moduleHp, shield: 0, maxShield: 0,
          boss: undefined, parentId: enemy.id, module, slot, radius: 11, armour: 0.27, cooldown: 1.5 + slot * 0.58 });
      });
    } else this.encountered.add(enemy.kind);
    return enemy;
  }

  step(dt: number): void {
    if (this.phase === 'victory' || this.phase === 'defeat') return;
    this.time += dt;
    if (this.repairUntil > this.time - dt) {
      const active = Math.min(dt, Math.max(0, this.repairUntil - this.time + dt));
      this.station.hull = Math.min(this.station.maxHull, this.station.hull + active * (this.research.has('medbay') ? 230 : 155) / 3);
    }
    this.station.shields.forEach((shield, index) => {
      if (this.time - shield.lastHit >= (this.research.has('recharge') ? 3 : 4)) {
        shield.charge = Math.min(this.shieldMax(index as Sector), shield.charge + dt * 21 * this.shieldMultiplier(index as Sector)
          * (this.overdrive ? 1.5 : 1) * (this.solarFlare ? 0.5 : 1));
      }
    });
    if (this.phase === 'prep') {
      if (this.wave > 1) {
        this.prepRemaining -= dt;
        if (this.prepRemaining <= 0) this.startWave(false);
      }
      return;
    }
    this.combatTime += dt;
    this.updateHazard(dt);
    while (this.enemies.length < MAX_ENEMIES - 4) {
      const order = this.plan.orders[this.spawnCursor];
      if (!order || order.at > this.combatTime) break;
      this.spawn(order);
      this.spawnCursor++;
    }
    this.grid.clear();
    for (const enemy of this.enemies) {
      this.moveEnemy(enemy, dt);
      this.grid.insert(enemy);
    }
    if (this.station.hull <= 0) return;
    if (this.strike && this.strike.until <= this.time) {
      this.blast(this.strike, ABILITIES.strike.radius, 270 + this.wave * 4, 'explosive', 0.65);
      this.strike = null;
    }
    for (const enemy of this.enemies) {
      if (enemy.kind === 'carrier') this.grid.around(enemy, 106, (ally) => {
        if (ally !== enemy && ally.hp > 0 && !ally.asteroid && ally.parentId === undefined) {
          ally.shield = Math.min(Math.max(ally.maxShield, 32), ally.shield + dt * (this.solarFlare ? 7.5 : 15));
        }
      });
    }
    for (const tower of this.towers) this.updateTower(tower, dt);
    this.updateDrones(dt);
    this.updateProjectiles(dt);
    this.updateFields(dt);
    if (this.fields.length) for (const enemy of this.enemies) {
      const previous = Math.hypot(enemy.px, enemy.py);
      const current = Math.hypot(enemy.x, enemy.y);
      if (enemy.parentId !== undefined) continue;
      const firingRing = this.firingRing(enemy);
      const maximum = Math.max(firingRing - 3, previous - enemy.speed * dt * 0.25);
      if (previous > firingRing && current > maximum) {
        enemy.x *= maximum / current;
        enemy.y *= maximum / current;
      }
    }
    for (let i = this.enemies.length - 1; i >= 0; i--) {
      const enemy = this.enemies[i];
      if (enemy && enemy.hp <= 0) {
        if (this.focus === enemy.id) this.focus = null;
        this.enemies.splice(i, 1);
      }
    }
    if (this.enemiesRemaining === 0 && !(this.hazard?.kind === 'asteroids' && !this.hazard.triggered)) this.completeWave();
  }

  private moveEnemy(enemy: Enemy, dt: number): void {
    const stats = ENEMIES[enemy.kind];
    if (enemy.hp <= 0) return;
    const distance = Math.hypot(enemy.x, enemy.y);
    enemy.px = enemy.x;
    enemy.py = enemy.y;
    enemy.age += dt;
    enemy.cooldown -= dt * (enemy.disruptedUntil > this.time ? 0.35 : 1);
    const inward = Math.atan2(-enemy.y, -enemy.x);
    if (enemy.parentId !== undefined) {
      this.moveModule(enemy);
      return;
    }
    if (enemy.boss) this.updateBoss(enemy, dt);
    if (distance > this.firingRing(enemy)) {
      let steer = Math.sin(enemy.age * (enemy.kind === 'interceptor' ? 4.7 : 2) + enemy.heading * 2)
        * (enemy.kind === 'interceptor' ? 0.58 : enemy.kind === 'swarmer' ? 0.25 : 0.1);
      for (const tower of this.towers) {
        const separation = distanceTo(tower, enemy);
        if (separation < 37) steer += Math.sin(angleTo(tower, enemy) - inward) * (37 - separation) / 61;
      }
      enemy.angle = inward + clamp(steer, -0.64, 0.64);
      const anomaly = this.hazard?.kind === 'anomaly' && this.hazard.warning <= 0 && distanceTo(enemy, this.hazard) < this.hazard.radius;
      const speed = enemy.speed * Math.max(0.25, (enemy.slowedUntil > this.time ? 1 - enemy.slow : 1) * (anomaly ? 0.67 : 1));
      enemy.x += Math.cos(enemy.angle) * speed * dt;
      enemy.y += Math.sin(enemy.angle) * speed * dt;
    } else {
      enemy.angle = inward;
      if (enemy.asteroid) {
        enemy.hp = 0;
        this.damageStation(inward + Math.PI, 15);
        this.emit({ ...enemy, kind: 'destroy', color: 0xa597b9, size: 20 });
        return;
      }
      if (enemy.boss) { this.bossAttack(enemy, inward); return; }
      if (enemy.kind === 'dreadnought' && !enemy.telegraph && enemy.cooldown <= 1.4) {
        const impact = polar(56, inward + Math.PI);
        enemy.telegraph = true;
        this.emit({ ...enemy, kind: 'telegraph', x2: impact.x, y2: impact.y, color: 0xff533d, size: 2 });
      }
      if (enemy.cooldown <= 0) {
        enemy.cooldown = stats.interval;
        enemy.telegraph = false;
        this.reveal(enemy, 1.15);
        const impact = polar(56, inward + Math.PI);
        this.emit({ ...enemy, kind: 'beam', x2: impact.x, y2: impact.y, color: 0xff596d, size: 1.6 });
        this.damageStation(inward + Math.PI, stats.damage * DIFFICULTIES[this.difficulty].threat * (enemy.elite ? 1.3 : 1));
      }
    }
  }

  private firingRing(enemy: Enemy): number { return enemy.boss ? BOSSES[enemy.boss].range : enemy.asteroid ? 70 : ENEMIES[enemy.kind].range; }

  private updateHazard(dt: number): void {
    const hazard = this.hazard;
    if (!hazard) return;
    hazard.warning -= dt;
    if (hazard.warning > 0) return;
    if (!hazard.triggered) {
      hazard.triggered = true;
      this.emit({ ...hazard, kind: 'hazard', color: hazard.kind === 'flare' ? 0xffb86b : 0xc894ff, size: hazard.radius });
      if (hazard.kind === 'asteroids') {
        const heading = Math.atan2(hazard.y, hazard.x);
        const count = Math.min(MAX_ENEMIES - this.enemies.length, 5 + Math.floor(this.wave / 13));
        for (let i = 0; i < count; i++) this.spawn({ kind: 'scout', at: 0, angle: heading + (i - (count - 1) / 2) * 0.12, offset: i * 10, asteroid: true });
      }
    }
    hazard.remaining -= dt;
    if (hazard.remaining <= 0) this.hazard = null;
  }

  private moveModule(enemy: Enemy): void {
    const parent = this.enemies.find((ship) => ship.id === enemy.parentId);
    if (!parent || parent.hp <= 0) { enemy.hp = 0; return; }
    const direction = parent.angle + (enemy.slot ?? 0) * Math.PI / 2 + parent.age * (enemy.module === 'Flank turret' ? 0.36 : 0.13);
    const placement = polar(parent.radius + 5, direction);
    enemy.x = parent.x + placement.x;
    enemy.y = parent.y + placement.y;
    enemy.angle = direction;
    if (enemy.module === 'Flank turret' && enemy.cooldown <= 0 && Math.hypot(enemy.x, enemy.y) < 285) {
      enemy.cooldown = 3.1;
      const impact = polar(63, Math.atan2(enemy.y, enemy.x));
      this.emit({ ...enemy, kind: 'beam', x2: impact.x, y2: impact.y, color: 0xff8268, size: 2 });
      this.damageStation(Math.atan2(enemy.y, enemy.x), 16 * DIFFICULTIES[this.difficulty].threat);
    }
  }

  private updateBoss(enemy: Enemy, dt: number): void {
    if (!enemy.boss) return;
    const phase = enemy.hp / enemy.maxHp > 0.67 ? 1 : enemy.hp / enemy.maxHp > 0.33 ? 2 : 3;
    const config = BOSSES[enemy.boss];
    if (enemy.bossPhase !== phase) {
      enemy.bossPhase = phase;
      this.emit({ ...enemy, kind: 'phase', color: config.color, size: 116 });
      if (enemy.boss === 'sovereign') {
        enemy.shieldUntil = this.time + 3.6;
        enemy.shield = Math.min(enemy.maxShield, enemy.shield + enemy.maxShield * 0.47);
      }
    }
    const modules = this.enemies.filter((item) => item.parentId === enemy.id && item.hp > 0);
    if (enemy.boss === 'horizon' && (enemy.shieldUntil ?? 0) > this.time) {
      const strength = 19 + 13 * modules.length;
      const bend = (point: Point): Point => polar(strength * dt, angleTo(point, enemy));
      for (const drone of this.drones) {
        if (distanceTo(drone, enemy) > 330) continue;
        const tug = bend(drone);
        drone.x += tug.x;
        drone.y += tug.y;
      }
      for (const projectile of this.projectiles) {
        if (distanceTo(projectile, enemy) > 365) continue;
        const tug = bend(projectile);
        projectile.vx += tug.x * 2.25;
        projectile.vy += tug.y * 2.25;
      }
    }
    if (Math.hypot(enemy.x, enemy.y) > config.range + 48 || enemy.age < (enemy.nextSpecial ?? 0)) return;
    enemy.nextSpecial = enemy.age + (enemy.boss === 'sovereign' ? 5.8 - phase * 0.5 : 8 - phase * 0.6) / DIFFICULTIES[this.difficulty].threat;
    if (enemy.boss === 'sovereign') {
      const heading = Math.atan2(enemy.y, enemy.x);
      for (const [index, part] of modules.entries()) {
        if (this.enemies.length >= MAX_ENEMIES) break;
        const escort = this.spawn({ kind: index % 2 === 0 ? 'swarmer' : 'interceptor', at: 0, angle: heading, offset: 0 });
        escort.x = escort.px = part.x;
        escort.y = escort.py = part.y;
      }
      if (phase > 1 && this.enemies.length < MAX_ENEMIES) {
        this.spawn({ kind: 'carrier', at: 0, angle: heading + (phase - 2.5) * 0.5, offset: -40 });
      }
      if (this.hazard?.kind !== 'flare') {
        enemy.shieldUntil = this.time + 2.6;
        enemy.shield = Math.min(enemy.maxShield, enemy.shield + enemy.maxShield * 0.17);
      }
    } else if (enemy.boss === 'horizon') {
      const duration = 1.4 + phase * 0.28 + modules.length * 0.15;
      enemy.shieldUntil = this.time + duration;
      for (const tower of this.towers) {
        if (distanceTo(tower, enemy) < 145 + modules.length * 20) tower.disabledUntil = this.time + duration * 0.62;
      }
      this.emit({ ...enemy, kind: 'singularity', color: config.color, size: 170 });
    } else {
      const angle = Math.atan2(enemy.y, enemy.x);
      this.emit({ ...enemy, kind: 'telegraph', x2: 0, y2: 0, color: config.color, size: 3 });
      this.emit({ ...polar(82, angle + 0.8), kind: 'blast', color: config.color, size: 40 });
    }
  }

  private bossAttack(enemy: Enemy, inward: number): void {
    if (!enemy.boss) return;
    const config = BOSSES[enemy.boss];
    const phase = enemy.bossPhase ?? 1;
    const angle = inward + Math.PI;
    const impact = polar(56, angle);
    if (!enemy.telegraph && enemy.cooldown <= 1.7) {
      enemy.telegraph = true;
      this.emit({ ...enemy, kind: 'telegraph', x2: impact.x, y2: impact.y, color: config.color, size: 4 });
    }
    if (enemy.cooldown > 0) return;
    const threat = DIFFICULTIES[this.difficulty].threat;
    enemy.cooldown = config.interval / (1 + (phase - 1) * 0.25) / threat;
    enemy.telegraph = false;
    this.emit({ ...enemy, kind: 'beam', x2: impact.x, y2: impact.y, color: config.color, size: 8 });
    this.damageStation(angle, config.damage * threat * (1 + (phase - 1) * 0.25));
    if (phase === 3 && enemy.boss !== 'sovereign') this.damageStation(angle + Math.PI / 2, config.damage * threat * 0.38);
  }

  private target(tower: Tower, range: number, origin: Point = tower): Enemy | undefined {
    let chosen: Enemy | undefined;
    let best = Infinity;
    this.grid.around(origin, range, (enemy, dist) => {
      if (enemy.hp <= 0 || (origin !== tower && distanceTo(tower, enemy) > this.stats(tower).range)) return;
      if (isCloaked(enemy, this.time) && tower.kind !== 'tesla' && tower.kind !== 'gravity') return;
      let score = dist;
      if (enemy.id === this.focus) score = -Infinity;
      else if (tower.priority === 'station') score = enemy.x ** 2 + enemy.y ** 2;
      else if (tower.priority === 'strongest') score = -(enemy.hp + enemy.shield);
      else if (tower.priority === 'weakest') score = enemy.hp + enemy.shield;
      else if (tower.priority === 'fastest') score = -enemy.speed;
      else if (tower.priority === 'elite') score = (enemy.boss ? -2e8 : enemy.elite ? -1e8 : 0) + dist;
      else if (tower.priority === 'support') score = (enemy.kind === 'carrier' ? -1e8 : 0) + dist;
      else if ((tower.kind === 'missile' || tower.kind === 'drone') && tower.branch === 0) score = dist - enemy.speed * 300;
      else if (tower.kind === 'drone' && tower.branch === 1) score = dist - enemy.radius * 500;
      if (score < best) { best = score; chosen = enemy; }
    });
    return chosen;
  }

  private updateTower(tower: Tower, dt: number): void {
    tower.cooldown = Math.max(0, tower.cooldown - dt * (this.overdrive ? 1.4 : 1));
    tower.spin = Math.max(0, tower.spin - dt * 0.25);
    if (tower.cooldown > 0 || tower.disabledUntil > this.time) return;
    const stats = this.stats(tower);
    const target = this.target(tower, stats.range);
    if (!target) return;
    const def = TOWERS[tower.kind];
    tower.angle = angleTo(tower, target);
    tower.cooldown = stats.interval;
    if (tower.kind === 'rail') {
      const length = tower.branch === 1 ? stats.range : distanceTo(tower, target);
      const vector = polar(length, tower.angle);
      const endpoint = { x: tower.x + vector.x, y: tower.y + vector.y };
      this.emit({ ...tower, kind: 'beam', x2: endpoint.x, y2: endpoint.y, color: def.color, size: 3, tower: tower.kind });
      const capital = Boolean(target.boss) || target.kind === 'dreadnought' || target.kind === 'cruiser';
      if (tower.branch === 0 && capital) target.armour = Math.max(0, target.armour - 0.065);
      this.hit(target, stats.damage * (tower.branch === 0 && capital ? 1.38 : 1), def.type, stats.penetration, tower);
      if (tower.branch === 1) {
        const line: { enemy: Enemy; hitAt: number }[] = [];
        this.grid.visit(Math.min(tower.x, endpoint.x) - 60, Math.min(tower.y, endpoint.y) - 60,
          Math.max(tower.x, endpoint.x) + 60, Math.max(tower.y, endpoint.y) + 60, (enemy) => {
            const hitAt = sweptCircle(tower, endpoint, enemy, enemy.radius);
            if (enemy !== target && enemy.hp > 0 && hitAt < Infinity) line.push({ enemy, hitAt });
          });
        line.sort((a, b) => a.hitAt - b.hitAt);
        line.slice(0, 3).forEach(({ enemy }, i) => this.hit(enemy, stats.damage * (0.82 - i * 0.12), def.type, stats.penetration, tower));
      }
      return;
    }
    if (tower.kind === 'tesla') { this.chain(tower, target, stats); return; }
    if (tower.kind === 'gravity' || tower.kind === 'singularity') {
      const singularity = tower.kind === 'singularity';
      const branch = tower.branch;
      const radius = singularity ? (branch === 0 ? 137 : 105) : (branch === 1 ? 66 : 95);
      const duration = singularity ? (branch === 0 ? 6 : branch === 1 ? 2.6 : 4.4) + (this.research.has('horizon') ? 1.4 : 0) : 1.25;
      if (this.fields.length < 120) this.fields.push({ x: target.x, y: target.y, id: this.nextId++, kind: tower.kind,
        towerId: tower.id, radius, duration, damage: stats.damage * (singularity ? 1 : 0.58),
        pull: singularity ? 137 : (branch === 1 ? 105 : 69) * (this.research.has('ballast') ? 1.3 : 1), branch, tick: 0 });
      this.emit({ x: target.x, y: target.y, kind: singularity ? 'singularity' : 'shot', color: def.color, size: radius, tower: tower.kind });
      return;
    }
    if (tower.kind === 'drone') {
      const count = this.drones.filter((drone) => drone.towerId === tower.id).length;
      tower.cooldown = count === 0 ? 0.72 : 1.3;
      if (count < (tower.branch === 0 ? 4 : 3) && this.drones.length < 110) {
        this.drones.push({ id: this.nextId++, towerId: tower.id, x: tower.x, y: tower.y, px: tower.x, py: tower.y,
          angle: tower.angle, cooldown: 0, fuel: (tower.branch === 1 ? 11 : 8.5) + (this.research.has('sortie') ? 3 : 0), returning: false });
        this.emit({ ...tower, kind: 'shot', color: def.color, size: 12, tower: tower.kind });
      }
      return;
    }
    if (tower.kind === 'pulse' && tower.branch === 0) {
      tower.spin = Math.min(1, tower.spin + 0.2);
      tower.cooldown *= 1 - tower.spin * 0.38;
    }
    const count = tower.kind === 'missile' && tower.branch === 0 ? 3 : 1;
    for (let i = 0; i < count; i++) this.launch(tower, target, stats, (i - (count - 1) / 2) * 0.22);
  }

  private launch(tower: Tower, target: Enemy, stats: TowerStats, spread: number): void {
    if (this.projectiles.length >= MAX_PROJECTILES) return;
    const def = TOWERS[tower.kind];
    const speed = tower.kind === 'plasma' ? 374 : tower.kind === 'missile' ? (tower.branch === 1 ? 300 : 435) : 550;
    const travel = distanceTo(tower, target) / speed;
    const angle = angleTo(tower, { x: target.x + (target.x - target.px) * travel * 60,
      y: target.y + (target.y - target.py) * travel * 60 }) + spread;
    const splash = tower.kind === 'plasma' ? (tower.branch === 0 ? 108 : 73) : tower.kind === 'missile'
      ? (tower.branch === 1 ? 67 : 34) * (this.research.has('payload') ? 1.3 : 1) : 0;
    this.projectiles.push({ id: this.nextId++, x: tower.x, y: tower.y, px: tower.x, py: tower.y,
      vx: Math.cos(angle) * speed, vy: Math.sin(angle) * speed, life: stats.range / speed + 0.35,
      towerId: tower.id, damage: stats.damage, type: def.type, penetration: stats.penetration, color: def.color,
      ...(tower.kind === 'missile' ? { targetId: target.id, warhead: tower.branch === 1 } : {}),
      ...(splash ? { splash, inferno: tower.kind === 'plasma' && tower.branch === 1 } : {}) });
    this.emit({ ...tower, kind: 'shot', color: def.color, size: 9, tower: tower.kind });
  }

  private chain(tower: Tower, first: Enemy, stats: TowerStats): void {
    const seen = new Set<number>();
    const max = tower.branch === 0 ? 8 : 4;
    let current: Enemy | undefined = first;
    let previous: Point = tower;
    for (let i = 0; current && i < max; i++) {
      const target: Enemy = current;
      seen.add(target.id);
      this.reveal(target, tower.branch === 1 ? 5 : 2.4);
      this.slow(target, tower.branch === 1 ? 0.42 : 0.19, 1.7);
      target.disruptedUntil = Math.max(target.disruptedUntil, this.time + (tower.branch === 1 ? 2.7 : 0.95));
      this.hit(target, stats.damage * 0.83 ** i * (target.shield > 0 && this.research.has('resonator') ? 1.25 : 1), 'energy', stats.penetration, tower);
      this.emit({ x: previous.x, y: previous.y, kind: 'arc', x2: target.x, y2: target.y, color: 0x65e6ed, size: 3, tower: tower.kind });
      let next: Enemy | undefined;
      let best = Infinity;
      this.grid.around(target, tower.branch === 0 ? 145 : 90, (enemy, distance) => {
        if (enemy.hp > 0 && !seen.has(enemy.id) && distance < best) { next = enemy; best = distance; }
      });
      previous = target;
      current = next;
    }
  }

  private updateDrones(dt: number): void {
    for (let i = this.drones.length - 1; i >= 0; i--) {
      const drone = this.drones[i];
      if (!drone) continue;
      const tower = this.towers.find((platform) => platform.id === drone.towerId);
      if (!tower) { this.drones.splice(i, 1); continue; }
      const stats = this.stats(tower);
      drone.fuel -= dt;
      drone.cooldown = Math.max(0, drone.cooldown - dt * (this.overdrive ? 1.4 : 1));
      if (drone.fuel <= 0 || distanceTo(drone, tower) > stats.range) drone.returning = true;
      const target = drone.returning ? undefined : this.target(tower, stats.range, drone);
      const destination = target ?? tower;
      const distance = distanceTo(drone, destination);
      drone.angle = angleTo(drone, destination);
      drone.px = drone.x;
      drone.py = drone.y;
      if (drone.returning && distance < 14) { this.drones.splice(i, 1); continue; }
      const speed = tower.branch === 0 ? 270 : tower.branch === 1 ? 164 : 215;
      const vector = polar(Math.min(speed * dt, distance), drone.angle + (target && distance < 58 ? 1.2 : 0));
      drone.x += vector.x;
      drone.y += vector.y;
      if (target && distance < (this.research.has('vector') ? 143 : 108) && drone.cooldown === 0 && tower.disabledUntil <= this.time) {
        drone.cooldown = stats.interval;
        const heavy = tower.branch === 1 && target.radius >= 16;
        this.hit(target, stats.damage * (heavy ? 1.55 : 1) * 0.65, 'kinetic', stats.penetration, tower);
        this.hit(target, stats.damage * 0.35, 'energy', stats.penetration, tower);
        this.emit({ x: drone.x, y: drone.y, kind: 'beam', x2: target.x, y2: target.y, color: 0x8de3ba, size: heavy ? 2.5 : 1.6, tower: 'drone' });
      }
    }
  }

  private slow(enemy: Enemy, strength: number, duration: number): void {
    const prior = enemy.slowedUntil > this.time ? enemy.slow : 0;
    enemy.slow = Math.min(0.75, Math.max(prior, strength) + Math.min(prior, strength) * 0.12);
    enemy.slowedUntil = Math.max(enemy.slowedUntil, this.time + duration);
  }

  private reveal(enemy: Enemy, duration: number): void {
    if (enemy.kind !== 'phantom') return;
    if (isCloaked(enemy, this.time)) this.emit({ ...enemy, kind: 'decloak', color: 0x65e6ed, size: 23 });
    enemy.revealUntil = Math.max(enemy.revealUntil, this.time + duration);
  }

  private blast(point: Point, radius: number, amount: number, type: DamageType, penetration: number, source?: Tower): void {
    this.grid.around(point, radius, (enemy, squared) => {
      this.reveal(enemy, 2.5);
      this.hit(enemy, amount * (1 - Math.sqrt(squared) / radius * 0.67), type, penetration, source);
    });
    this.emit({ ...point, kind: 'blast', color: type === 'gravity' ? 0xdcb1ff : 0xffb86b, size: radius });
  }

  private updateFields(dt: number): void {
    for (let i = this.fields.length - 1; i >= 0; i--) {
      const field = this.fields[i];
      if (!field) continue;
      const tower = this.towers.find((platform) => platform.id === field.towerId);
      field.duration -= dt;
      field.tick -= dt;
      if (field.duration <= 0) {
        if (field.kind === 'singularity') this.blast(field, field.radius * 1.24, field.damage * (field.branch === 1 ? 3.8 : 0.8), 'gravity', 1, tower);
        this.fields.splice(i, 1);
        continue;
      }
      const tick = field.tick <= 0;
      if (tick) field.tick += 0.35;
      this.grid.around(field, field.radius, (enemy, squared) => {
        if (enemy.hp <= 0) return;
        if (field.pull > 0 && enemy.parentId === undefined) {
          if (squared < field.radius ** 2 * 0.55) this.reveal(enemy, 0.9);
          const distance = Math.sqrt(squared);
          const resistance = enemy.radius >= 25 ? 0.23 : enemy.elite ? 0.65 : 1;
          const movement = Math.min(distance * 0.25, field.pull * dt * resistance * (1 - distance / field.radius * 0.65));
          const direction = angleTo(enemy, field);
          enemy.x += Math.cos(direction) * movement;
          enemy.y += Math.sin(direction) * movement;
          this.slow(enemy, (field.branch === 0 ? 0.68 : 0.44) * resistance, 0.21);
        }
        if (tick) this.hit(enemy, field.damage, field.kind === 'inferno' ? 'explosive' : 'gravity', 1, tower);
      });
    }
  }

  private updateProjectiles(dt: number): void {
    for (let i = this.projectiles.length - 1; i >= 0; i--) {
      const projectile = this.projectiles[i];
      if (!projectile) continue;
      if (projectile.targetId !== undefined) {
        const target = this.enemies.find((enemy) => enemy.id === projectile.targetId && enemy.hp > 0);
        if (target) {
          const speed = Math.hypot(projectile.vx, projectile.vy);
          const aim = polar(speed, angleTo(projectile, target));
          const turn = Math.min(1, dt * (projectile.warhead ? 5 : 10) * (this.research.has('guidance') ? 1.45 : 1));
          projectile.vx += (aim.x - projectile.vx) * turn;
          projectile.vy += (aim.y - projectile.vy) * turn;
          const magnitude = Math.hypot(projectile.vx, projectile.vy) || speed;
          projectile.vx *= speed / magnitude;
          projectile.vy *= speed / magnitude;
        }
      }
      if (this.hazard?.kind === 'anomaly' && this.hazard.warning <= 0 && distanceTo(projectile, this.hazard) < this.hazard.radius) {
        const curve = polar(270 * dt, angleTo(projectile, this.hazard));
        projectile.vx += curve.x;
        projectile.vy += curve.y;
      }
      const next = { x: projectile.x + projectile.vx * dt, y: projectile.y + projectile.vy * dt };
      let collision: Enemy | undefined;
      let earliest = Infinity;
      this.grid.visit(Math.min(projectile.x, next.x) - 60, Math.min(projectile.y, next.y) - 60,
        Math.max(projectile.x, next.x) + 60, Math.max(projectile.y, next.y) + 60, (enemy) => {
          if (enemy.hp <= 0) return;
          const fraction = sweptCircle(projectile, next, enemy, enemy.radius + 2);
          if (fraction < earliest) { earliest = fraction; collision = enemy; }
        });
      if (collision) {
        const source = this.towers.find((tower) => tower.id === projectile.towerId);
        if (projectile.splash) {
          const point = { x: collision.x, y: collision.y };
          const boost = projectile.warhead && (collision.radius >= 17 || collision.shield > 0) ? 1.43 : 1;
          this.blast(point, projectile.splash, projectile.damage * boost, projectile.type, projectile.penetration, source);
          if (projectile.inferno && this.fields.length < 120) this.fields.push({ ...point, id: this.nextId++, kind: 'inferno',
            towerId: projectile.towerId, radius: projectile.splash, duration: 3.4, damage: projectile.damage * 0.18, pull: 0, branch: null, tick: 0 });
        } else this.hit(collision, projectile.damage, projectile.type, projectile.penetration, source);
        this.projectiles.splice(i, 1);
      } else {
        projectile.px = projectile.x;
        projectile.py = projectile.y;
        projectile.x = next.x;
        projectile.y = next.y;
        projectile.life -= dt;
        if (projectile.life <= 0) this.projectiles.splice(i, 1);
      }
    }
  }

  private hit(enemy: Enemy, damage: number, type: DamageType, penetration: number, source?: Tower): void {
    if (enemy.hp <= 0) return;
    const shielded = enemy.shield > 0;
    const plates = enemy.boss === 'harbinger' ? this.enemies.filter((part) => part.parentId === enemy.id && part.module === 'Armour plate' && part.hp > 0).length : 0;
    const multiplier = enemy.boss === 'harbinger' ? (plates ? 0.3 + (2 - plates) * 0.22 : 1.27)
      : enemy.boss === 'sovereign' && (enemy.shieldUntil ?? 0) > this.time ? 0.48 : 1;
    const amount = applyDamage(enemy, damage * multiplier, type, penetration);
    this.damageByType[type] += amount;
    if (source) source.damage += amount;
    this.emit({ ...enemy, kind: 'impact', color: shielded ? 0x65e6ed : 0xffad88, size: 8, amount });
    if (enemy.hp > 0) return;
    this.kills++;
    if (source) source.kills++;
    const bounty = enemy.boss ? BOSSES[enemy.boss].bounty : enemy.parentId !== undefined ? 45 : enemy.asteroid ? 16 : ENEMIES[enemy.kind].bounty;
    this.earn(Math.round(bounty * DIFFICULTIES[this.difficulty].bounty));
    if (enemy.boss) {
      this.researchPoints += 5;
      this.bossesDefeated++;
      for (const part of this.enemies) if (part.parentId === enemy.id) part.hp = 0;
    } else if (enemy.elite && enemy.parentId === undefined) this.researchPoints++;
    this.emit({ ...enemy, kind: 'destroy', color: enemy.boss ? BOSSES[enemy.boss].color : ENEMIES[enemy.kind].color, size: enemy.radius * (enemy.boss ? 3.3 : 2.1) });
  }

  private completeWave(): void {
    this.earn(65 + this.wave * 13);
    this.projectiles.length = 0;
    this.fields.length = 0;
    this.drones.length = 0;
    this.hazard = null;
    this.strike = null;
    if (this.mode === 'endless' || this.wave % 3 === 0 || this.wave % 10 === 0) this.researchPoints += this.mode === 'endless' ? 2 : 3;
    if (this.mode === 'campaign' && this.wave === CAMPAIGN_LENGTH) {
      this.phase = 'victory';
      this.emit({ ...ORIGIN, kind: 'victory', color: 0x65e6ed, size: 130 });
      return;
    }
    this.phase = 'prep';
    this.prepRemaining = 35;
    this.planSeed = this.rng.state;
    this.plan = wavePlan(++this.wave, this.difficulty, this.rng, this.mode);
  }

  checkpoint(): Checkpoint | null {
    if (this.phase !== 'prep') return null;
    return { mode: this.mode, difficulty: this.difficulty, seed: this.seed, wave: this.wave, time: this.time,
      planSeed: this.planSeed, rng: this.rng.state, nextId: this.nextId,
      station: { ...this.station, shields: [{ ...this.station.shields[0] }, { ...this.station.shields[1] },
        { ...this.station.shields[2] }, { ...this.station.shields[3] }] },
      towers: this.towers.map((tower) => ({ ...tower })), credits: this.credits, researchPoints: this.researchPoints,
      research: [...this.research], readyAt: { ...this.readyAt }, overdriveUntil: this.overdriveUntil, repairUntil: this.repairUntil,
      strike: this.strike ? { ...this.strike } : null, prepRemaining: this.prepRemaining, kills: this.kills, income: this.income,
      damageByType: { ...this.damageByType }, encountered: [...this.encountered], deployed: [...this.deployed],
      bossesDefeated: this.bossesDefeated, peakWave: this.peakWave };
  }

  static fromCheckpoint(snapshot: Checkpoint): Simulation {
    const game = new Simulation(snapshot.difficulty, snapshot.mode, snapshot.seed);
    game.wave = snapshot.wave;
    game.time = snapshot.time;
    game.planSeed = snapshot.planSeed;
    game.plan = wavePlan(snapshot.wave, snapshot.difficulty, new Random(snapshot.planSeed), snapshot.mode);
    game.rng.state = snapshot.rng;
    game.nextId = snapshot.nextId;
    Object.assign(game.station, snapshot.station);
    game.station.shields = [{ ...snapshot.station.shields[0] }, { ...snapshot.station.shields[1] },
      { ...snapshot.station.shields[2] }, { ...snapshot.station.shields[3] }];
    game.towers.push(...snapshot.towers.map((tower) => ({ ...tower })));
    game.credits = snapshot.credits;
    game.researchPoints = snapshot.researchPoints;
    for (const id of snapshot.research) game.research.add(id);
    Object.assign(game.readyAt, snapshot.readyAt);
    game.overdriveUntil = snapshot.overdriveUntil;
    game.repairUntil = snapshot.repairUntil;
    game.strike = snapshot.strike ? { ...snapshot.strike } : null;
    game.prepRemaining = snapshot.prepRemaining;
    game.kills = snapshot.kills;
    game.income = snapshot.income;
    Object.assign(game.damageByType, snapshot.damageByType);
    for (const kind of snapshot.encountered) game.encountered.add(kind);
    for (const kind of snapshot.deployed) game.deployed.add(kind);
    game.bossesDefeated = snapshot.bossesDefeated;
    game.peakWave = snapshot.peakWave;
    return game;
  }

  private emit(effect: Effect): void { if (this.effects.length < 384) this.effects.push(effect); }
  drainEffects(): Effect[] { const events = this.effects; this.effects = []; return events; }
}
