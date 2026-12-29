import { Application, Container, Graphics, Sprite, Text, Texture, WebGLRenderer } from 'pixi.js';
import { clamp, distanceTo, polar, TAU } from '../core/geometry';
import type { Point } from '../core/geometry';
import { Random } from '../core/random';
import { ENEMIES, INNER_RADIUS, ORIGIN, OUTER_RADIUS, SPAWN_RADIUS, TOWERS } from '../data/combatConfig';
import type { Sector, TowerKind } from '../data/combatConfig';
import { ABILITIES, BOSSES } from '../data/strategy';
import type { Ability } from '../data/strategy';
import type { Effect } from '../game/model';
import { isCloaked } from '../game/simulation';
import type { Simulation } from '../game/simulation';
import { DEFAULT_SETTINGS } from '../persistence/storage';
import type { Settings } from '../persistence/storage';
import { Camera } from './camera';
import { orbitalPlanet, starfield } from './backdrop';
import { enemyArt, stationArt, towerBase, towerHead } from './art';
import { Particles } from './particles';
import { PostEffects } from './post';
import type { Distortion } from './post';

interface Flash extends Effect { age: number; life: number; spin: number }
export interface SceneState { build: TowerKind | null; selected: number | null; pointer: Point | null; ability: Ability | null; menu: boolean }

export class BattleScene {
  readonly camera = new Camera();
  private readonly app = new Application();
  private readonly world = new Container();
  private readonly guides = new Graphics();
  private readonly detail = new Graphics();
  private readonly fx = new Graphics();
  private readonly glow = new Graphics();
  private readonly indicators = new Graphics();
  private readonly ships = new Map<number, Graphics>();
  private readonly platforms = new Map<number, { base: Graphics; head: Graphics; level: number }>();
  private readonly random = new Random(0x76abce);
  private readonly particles = new Particles(this.random);
  private readonly text: { art: Text; age: number }[] = [];
  private readonly flashes: Flash[] = [];
  private backdrop?: Sprite;
  private planet?: Sprite;
  private settings = DEFAULT_SETTINGS;
  private post?: PostEffects;
  private ticker = 0;
  private shake = 0;

  constructor(private readonly mount: HTMLElement) {}

  async init(): Promise<void> {
    await this.app.init({ resizeTo: this.mount, preference: 'webgl', autoStart: false, autoDensity: true,
      resolution: Math.min(devicePixelRatio, 2), backgroundColor: 0x090a12, antialias: false, powerPreference: 'high-performance' });
    this.mount.append(this.app.canvas);
    this.backdrop = new Sprite(Texture.from(starfield(0xa923)));
    this.planet = new Sprite(Texture.from(orbitalPlanet(0x193c7f)));
    this.planet.anchor.set(0.573, 0.51);
    this.app.stage.addChild(this.backdrop, this.planet, this.world, this.indicators);
    this.world.addChild(this.guides, this.detail, this.glow, this.particles.layer, this.fx);
    const gl = this.app.renderer instanceof WebGLRenderer ? this.app.renderer.gl : null;
    this.post = new PostEffects(gl, this.app.stage, this.world, this.glow);
    this.makeGuides();
  }

  configure(settings: Settings): void {
    this.settings = settings;
    if (settings.reducedMotion || settings.particles === 0) this.particles.reset();
    if (!settings.damageNumbers) for (const label of this.text) { label.age = 1; label.art.visible = false; }
    const resolution = settings.preset === 'Low' ? 1 : Math.min(devicePixelRatio, settings.resolution);
    const renderer = this.app.renderer;
    if (renderer.resolution !== resolution) { renderer.resolution = resolution; this.app.resize(); }
  }

  reset(): void {
    for (const graphic of this.ships.values()) graphic.destroy();
    for (const graphic of this.platforms.values()) { graphic.base.destroy(); graphic.head.destroy(); }
    this.ships.clear(); this.platforms.clear(); this.flashes.length = 0;
    this.particles.reset();
    for (const label of this.text) { label.age = 1; label.art.visible = false; }
    this.shake = 0;
  }

  private makeGuides(): void {
    for (const radius of [INNER_RADIUS, 157, 222, OUTER_RADIUS, 430, SPAWN_RADIUS]) {
      this.guides.circle(0, 0, radius).stroke({ color: radius === OUTER_RADIUS ? 0x8c6abf : 0x7477ad,
        alpha: radius === OUTER_RADIUS ? 0.48 : 0.19, width: radius === OUTER_RADIUS ? 1.3 : 0.8 });
    }
    for (let i = 0; i < 72; i++) {
      const angle = i * TAU / 72;
      const from = polar(OUTER_RADIUS + 4, angle);
      const to = polar(OUTER_RADIUS + (i % 6 === 0 ? 14 : 8), angle);
      this.guides.moveTo(from.x, from.y).lineTo(to.x, to.y);
    }
    this.guides.stroke({ color: 0xa195d5, alpha: 0.5, width: 0.8 });
    for (let i = 0; i < 8; i++) {
      const angle = i * TAU / 8;
      const from = polar(90, angle);
      const to = polar(437, angle);
      this.guides.moveTo(from.x, from.y).lineTo(to.x, to.y);
    }
    this.guides.stroke({ color: 0x7f80b8, alpha: 0.14, width: 0.8 });
  }

  consume(events: Effect[]): void {
    for (const event of events) {
      const life = event.kind === 'destroy' ? ((event.size ?? 0) > 100 ? 1.78 : 0.77) : event.kind === 'defeat' ? 2.4 : event.kind === 'telegraph' ? 1.4
        : event.kind === 'beam' || event.kind === 'arc' ? 0.23 : 0.48;
      if (this.flashes.length >= 240) this.flashes.shift();
      this.flashes.push({ ...event, age: 0, life, spin: this.random.between(0, TAU) });
      if (event.kind === 'destroy' || event.kind === 'blast' || event.kind === 'defeat' || event.kind === 'singularity') {
        this.particles.scatter(event, this.settings);
        this.shake = Math.max(this.shake, Math.min(14, (event.size ?? 12) * 0.052));
      } else if (event.kind === 'shield' && (event.amount ?? 0) >= 22) this.shake = Math.max(this.shake, 3);
      if (this.settings.damageNumbers && event.kind === 'impact' && event.amount && event.amount >= 3) this.damageLabel(event);
    }
  }

  private damageLabel(event: Effect): void {
    let label = this.text.find((item) => item.age >= 0.72);
    if (!label) {
      if (this.text.length >= 24) return;
      label = { art: new Text({ style: { fontFamily: 'Consolas, monospace', fontSize: 14, fontWeight: 'bold',
        stroke: { color: 0x110d1b, width: 2 } } }), age: 1 };
      label.art.anchor.set(0.5);
      this.text.push(label);
      this.world.addChild(label.art);
    }
    label.age = 0;
    label.art.position.set(event.x + this.random.between(-8, 8), event.y - 11);
    label.art.text = `${Math.round(event.amount ?? 0)}`;
    label.art.style.fill = event.color;
    label.art.alpha = 1;
    label.art.visible = true;
  }

  draw(game: Simulation, state: SceneState, dt: number, alpha: number): void {
    if (!this.settings.reducedMotion) this.ticker += dt;
    const camera = this.camera;
    camera.menu = state.menu;
    camera.width = this.mount.clientWidth;
    camera.height = this.mount.clientHeight;
    if (this.backdrop) {
      this.backdrop.width = camera.width + 80;
      this.backdrop.height = camera.height + 80;
      this.backdrop.position.set(-40 - clamp(camera.x * 0.03, -35, 35), -40 - clamp(camera.y * 0.03, -35, 35));
    }
    const center = camera.screen(ORIGIN);
    const backdropSize = Math.max(camera.width * 0.72, camera.height * 0.91);
    if (this.planet) {
      this.planet.width = backdropSize;
      this.planet.height = backdropSize * 790 / 1100;
      this.planet.alpha = state.menu ? 0.97 : 0.23;
      this.planet.position.set(state.menu ? center.x + backdropSize * 0.035 : camera.width * 0.76 - camera.x * 0.026,
        state.menu ? center.y + backdropSize * 0.02 : camera.height * 0.36 - camera.y * 0.026);
    }
    this.shake *= Math.exp(-dt * 7.2);
    const shake = state.menu || this.settings.reducedMotion ? 0 : this.shake * this.settings.shake;
    this.world.position.set(center.x + Math.sin(this.ticker * 77) * shake, center.y + Math.cos(this.ticker * 62) * shake);
    this.world.scale.set(camera.scale * (state.menu ? 1.45 : 1));
    this.guides.alpha = state.menu ? 0.59 : 1;
    this.detail.clear();
    this.fx.clear();
    this.glow.clear();
    this.indicators.clear();
    stationArt(this.detail, this.ticker, game.station.hull / game.station.maxHull);
    this.shields(game);
    if (!state.menu) this.approaches(game);
    this.drawFields(game);
    this.drawActors(game, alpha);
    this.drawSelection(game, state);
    this.drawEffects(dt);
    this.drawEmissive(game);
    this.particles.draw(dt);
    for (const label of this.text) {
      if (label.age >= 0.72) continue;
      label.age += dt;
      label.art.y -= dt * 22;
      label.art.alpha = Math.max(0, 1 - label.age / 0.72);
      if (label.age >= 0.72) label.art.visible = false;
    }
    if (!state.menu) this.drawThreatIndicators(game);
    this.post?.update(camera.width, camera.height, this.ticker, game.stage, this.settings, this.distortion(game));
    const renderer = this.app.renderer;
    if (renderer instanceof WebGLRenderer) renderer.backBuffer.useBackBuffer = Boolean(this.post?.needsBackBuffer);
    try { this.app.render(); } catch (error) {
      if (!this.post?.enabled) throw error;
      this.post.fallback(error);
      if (renderer instanceof WebGLRenderer) renderer.backBuffer.useBackBuffer = false;
      this.app.render();
    }
  }

  private drawEmissive(game: Simulation): void {
    if (this.settings.preset === 'Low') return;
    this.glow.circle(0, 0, 27).fill({ color: 0xb581ff, alpha: 0.23 }).circle(0, 0, 12).fill({ color: 0xcf8aff, alpha: 0.55 });
    for (const field of game.fields) if (field.kind === 'singularity') {
      this.glow.circle(field.x, field.y, 31).fill({ color: 0xb960ff, alpha: 0.56 });
    }
    for (const flash of this.flashes) if (flash.kind === 'destroy' || flash.kind === 'blast' || flash.kind === 'shield') {
      const t = flash.age / flash.life;
      this.glow.circle(flash.x, flash.y, (flash.size ?? 18) * (0.24 + t * 0.35)).fill({ color: flash.color, alpha: (1 - t) * this.settings.flashes * 0.49 });
    }
  }

  private distortion(game: Simulation): Distortion | null {
    const field = game.fields.find((item) => item.kind === 'singularity');
    if (field) return { ...this.camera.screen(field), radius: Math.max(36, field.radius * this.camera.scale), age: this.ticker, strength: 0.8, mode: 1 };
    const impact = this.flashes.find((flash) => flash.kind === 'shield' || flash.kind === 'blast' || flash.kind === 'phase'
      || flash.kind === 'destroy' && (flash.size ?? 0) > 96);
    if (impact) {
      const heavy = impact.kind === 'destroy' || impact.kind === 'phase';
      if (this.settings.preset === 'High' && impact.kind === 'shield') return null;
      return { ...this.camera.screen(impact), radius: Math.max(42, (impact.size ?? 35) * this.camera.scale * (heavy ? 1.6 : 1.05)),
        age: impact.age, strength: this.settings.flashes * (1 - impact.age / impact.life) * (heavy ? 1.5 : 0.94), mode: 0 };
    }
    return null;
  }

  private drawThreatIndicators(game: Simulation): void {
    const { width, height, center } = this.camera;
    const revealed = new Set<number>();
    for (const enemy of game.enemies) {
      if (enemy.parentId !== undefined) continue;
      const point = this.camera.screen(enemy);
      if (point.x > 22 && point.x < width - 22 && point.y > 82 && point.y < height - 142) continue;
      const dx = point.x - center.x;
      const dy = point.y - center.y;
      const angle = Math.atan2(dy, dx);
      const slot = Math.round((angle + Math.PI) * 12 / TAU) % 12;
      if (revealed.has(slot)) continue;
      revealed.add(slot);
      const t = Math.min(dx >= 0 ? (width - 22 - center.x) / (dx || 1) : (22 - center.x) / dx,
        dy >= 0 ? (height - 145 - center.y) / (dy || 1) : (81 - center.y) / dy);
      const x = center.x + dx * t;
      const y = center.y + dy * t;
      const shape = [0, 2.54, 3.74].flatMap((a) => { const p = polar(10, a + angle); return [x + p.x, y + p.y]; });
      this.indicators.poly(shape).fill({ color: enemy.boss ? 0xf0b5ff : 0x9b3e62, alpha: 0.78 })
        .stroke({ color: this.settings.contrast ? 0xffd29e : 0xff8097, width: 1.2 });
    }
  }

  private drawFields(game: Simulation): void {
    if (game.hazard) {
      const hazard = game.hazard;
      const color = hazard.kind === 'flare' ? 0xffb86b : hazard.kind === 'asteroids' ? 0xffa8a8 : 0xc092ff;
      const radius = hazard.kind === 'flare' ? 530 : hazard.radius;
      const x = hazard.kind === 'flare' ? 0 : hazard.x;
      const y = hazard.kind === 'flare' ? 0 : hazard.y;
      this.detail.circle(x, y, radius).fill({ color, alpha: hazard.warning > 0 ? 0.026 : 0.055 }).stroke({ color, alpha: 0.48, width: 1.35 });
    }
    if (game.strikeTarget) {
      const { x, y } = game.strikeTarget;
      this.fx.circle(x, y, ABILITIES.strike.radius).fill({ color: ABILITIES.strike.color, alpha: 0.08 })
        .stroke({ color: ABILITIES.strike.color, alpha: 0.78, width: 2 });
      this.fx.moveTo(x - 24, y).lineTo(x + 24, y).moveTo(x, y - 24).lineTo(x, y + 24).stroke({ color: 0xffedba, width: 2 });
    }
    if (game.overdrive || game.repairUntil > game.time) {
      for (let i = 0; i < 4; i++) this.detail.arc(0, 0, 83 + (i % 2) * 7, this.ticker * 2 + i * TAU / 4, this.ticker * 2 + i * TAU / 4 + 1)
        .stroke({ color: game.overdrive ? 0xe6bcff : 0x8de3ba, alpha: 0.8, width: 2 });
    }
    for (const field of game.fields) {
      const color = field.kind === 'inferno' ? 0xffa366 : field.kind === 'singularity' ? 0xd598ff : 0x9772fa;
      const time = this.ticker * (field.kind === 'singularity' ? 2.5 : 1.5);
      this.detail.circle(field.x, field.y, field.radius).fill({ color, alpha: 0.065 }).stroke({ color, alpha: 0.34, width: 1 });
      for (let i = 0; i < 3; i++) {
        const start = time + i * TAU / 3;
        this.detail.arc(field.x, field.y, field.radius * (0.5 + i * 0.15), start, start + 1.2)
          .stroke({ color, alpha: 0.63 - i * 0.13, width: 2.5 - i * 0.6 });
      }
      if (field.kind === 'singularity') {
        this.fx.circle(field.x, field.y, 19 + Math.sin(time * 2) * 3).fill(0x080512).stroke({ color, width: 5, alpha: 0.55 });
        this.fx.ellipse(field.x, field.y, 34, 12).stroke({ color: 0xfae8ff, width: 2, alpha: 0.85 });
      }
    }
  }

  private shields(game: Simulation): void {
    game.station.shields.forEach((shield, index) => {
      const charge = shield.charge / game.shieldMax(index as Sector);
      const start = -Math.PI * 0.75 + index * Math.PI / 2 + 0.11;
      this.detail.arc(0, 0, 78, start, start + 1.35).stroke({ color: 0x35445f, width: 2.5 });
      if (charge > 0) this.detail.arc(0, 0, 78, start, start + charge * 1.35)
        .stroke({ color: game.station.reinforced === index ? 0xc9a1ff : 0x65e6ed, alpha: 0.82, width: 2.8 });
    });
  }

  private approaches(game: Simulation): void {
    if (game.phase !== 'prep') return;
    for (const angle of game.plan.vectors) {
      for (let i = 0; i < 3; i++) {
        const radius = 352 + i * 19;
        const head = polar(radius, angle);
        const sideA = polar(radius + 11, angle - 0.024);
        const sideB = polar(radius + 11, angle + 0.024);
        this.detail.moveTo(sideA.x, sideA.y).lineTo(head.x, head.y).lineTo(sideB.x, sideB.y)
          .stroke({ color: 0xff7187, width: 1.5, alpha: 0.43 + Math.sin(this.ticker * 3 - i * 0.8) * 0.22 });
      }
    }
  }

  private drawActors(game: Simulation, alpha: number): void {
    const activeShips = new Set<number>();
    for (const enemy of game.enemies) {
      activeShips.add(enemy.id);
      let art = this.ships.get(enemy.id);
      if (!art) {
        art = new Graphics();
        if (enemy.parentId !== undefined) {
          art.poly([11, 0, 5, 10, -8, 8, -8, -8, 5, -10]).fill(0x492341).stroke({ color: 0xffbbb7, width: 1.4 });
          art.poly([7, 0, 0, 4, -4, 0, 0, -4]).fill(enemy.module === 'Gravity pylon' ? 0xe3a6ff : 0xffb86b);
        } else if (enemy.asteroid) {
          art.poly([-12, -3, -5, -12, 7, -10, 13, 0, 6, 11, -8, 9]).fill(0x4a3c58).stroke({ color: 0xbda8c7, width: 1 });
          art.moveTo(-5, -12).lineTo(0, -1).lineTo(13, 0).moveTo(0, -1).lineTo(6, 11).stroke({ color: 0x9f89a8, width: 0.7 });
        } else {
          enemyArt(art, enemy.kind, enemy.boss ? BOSSES[enemy.boss].color : ENEMIES[enemy.kind].color, enemy.radius);
          if (enemy.boss) {
            const color = BOSSES[enemy.boss].color;
            const type = enemy.boss === 'harbinger' ? 1 : enemy.boss === 'sovereign' ? 2 : 3;
            for (const side of [-1, 1]) {
              art.poly([-53, side * 17, -22, side * (38 + type * 6), 36, side * (35 + type * 3), 11, side * 18, 47, side * 10])
                .fill(0x472e50).stroke({ color, width: 1.7 });
              art.moveTo(-34, side * 20).lineTo(-16, side * 31).lineTo(18, side * 25).stroke({ color, alpha: 0.75, width: 2.2 });
            }
          }
        }
        this.ships.set(enemy.id, art);
        this.world.addChildAt(art, this.world.children.length - 1);
      }
      const x = enemy.px + (enemy.x - enemy.px) * alpha;
      const y = enemy.py + (enemy.y - enemy.py) * alpha;
      art.position.set(x, y);
      art.rotation = enemy.angle;
      const cloaked = isCloaked(enemy, game.time);
      art.alpha = cloaked ? 0.21 + Math.sin(this.ticker * 8 + enemy.id) * 0.08 : 1;
      if (cloaked) this.fx.circle(x, y, enemy.radius + 3).stroke({ color: 0xcebcff, alpha: this.settings.contrast ? 0.82 : 0.34, width: 0.9 });
      if (enemy.kind === 'carrier') this.detail.circle(x, y, 106).fill({ color: 0x65e6ed, alpha: 0.028 }).stroke({ color: 0x65e6ed, width: 0.75, alpha: 0.42 });
      if (enemy.elite) this.fx.poly([x, y - enemy.radius - 14, x + 4, y - enemy.radius - 10, x, y - enemy.radius - 6, x - 4, y - enemy.radius - 10]).fill(0xffc68a);
      if (game.focus === enemy.id) {
        const r = enemy.radius + 13;
        for (let i = 0; i < 4; i++) {
          const a = i * Math.PI / 2 + Math.PI / 7;
          this.fx.arc(x, y, r, a, a + 0.78).stroke({ color: 0xffd6dd, width: 2 });
        }
      }
      if (enemy.shield > 0) this.detail.circle(x, y, enemy.radius + 4).stroke({ color: 0x65e6ed, alpha: 0.5, width: 1 });
      if (enemy.hp < enemy.maxHp) this.fx.rect(x - enemy.radius, y - enemy.radius - 6, enemy.radius * 2 * enemy.hp / enemy.maxHp, 1.4).fill(0xff6e8d);
    }
    for (const [id, art] of this.ships) if (!activeShips.has(id)) { art.destroy(); this.ships.delete(id); }
    const activeTowers = new Set<number>();
    for (const tower of game.towers) {
      activeTowers.add(tower.id);
      let art = this.platforms.get(tower.id);
      if (!art) {
        art = { base: new Graphics(), head: new Graphics(), level: 0 };
        this.platforms.set(tower.id, art);
        this.world.addChildAt(art.base, this.world.children.length - 1);
        this.world.addChildAt(art.head, this.world.children.length - 1);
        art.base.position.set(tower.x, tower.y);
        art.head.position.set(tower.x, tower.y);
      }
      const color = TOWERS[tower.kind].color;
      if (art.level !== tower.level) {
        towerBase(art.base.clear(), color, tower.level, tower.branch);
        art.level = tower.level;
      }
      art.head.rotation = tower.angle;
      const sinceShot = game.stats(tower).interval - tower.cooldown;
      towerHead(art.head.clear(), tower.kind, color, Math.max(0, 1 - sinceShot * 17) * 4, tower.branch);
      art.head.alpha = tower.disabledUntil > game.time ? 0.42 : 1;
    }
    for (const [id, art] of this.platforms) if (!activeTowers.has(id)) { art.base.destroy(); art.head.destroy(); this.platforms.delete(id); }
    for (const shot of game.projectiles) {
      const x = shot.px + (shot.x - shot.px) * alpha;
      const y = shot.py + (shot.y - shot.py) * alpha;
      this.fx.moveTo(x - shot.vx * (shot.targetId === undefined ? 0.026 : 0.055), y - shot.vy * (shot.targetId === undefined ? 0.026 : 0.055))
        .lineTo(x, y).stroke({ color: shot.color, alpha: 0.85, width: shot.splash ? 3 : 2 });
    }
    for (const drone of game.drones) {
      const x = drone.px + (drone.x - drone.px) * alpha;
      const y = drone.py + (drone.y - drone.py) * alpha;
      const vertices = [0, 2.4, 3.9].flatMap((a) => {
        const p = polar(6, drone.angle + a);
        return [x + p.x, y + p.y];
      });
      this.fx.poly(vertices).fill(0x8de3ba).stroke({ color: 0xe0fff3, width: 0.8 });
    }
  }

  private drawSelection(game: Simulation, state: SceneState): void {
    const selected = game.towers.find((tower) => tower.id === state.selected);
    if (selected) {
      this.fx.circle(selected.x, selected.y, game.stats(selected).range).fill({ color: 0xa985ff, alpha: 0.05 })
        .stroke({ color: 0xbf9bff, alpha: 0.45, width: 1 });
      this.fx.circle(selected.x, selected.y, 23).stroke({ color: 0xe4c5ff, width: 1 });
    }
    if (state.pointer && state.ability) {
      const def = ABILITIES[state.ability];
      this.fx.circle(state.pointer.x, state.pointer.y, def.radius).fill({ color: def.color, alpha: 0.06 }).stroke({ color: def.color, alpha: 0.67, width: 1.4 });
    }
    if (!state.pointer || !state.build) return;
    const bad = game.placementProblem(state.build, state.pointer);
    const tint = bad ? 0xff596d : 0xb693ff;
    const { x, y } = state.pointer;
    this.fx.circle(x, y, TOWERS[state.build].range).fill({ color: tint, alpha: 0.06 }).stroke({ color: tint, alpha: 0.4, width: 1 });
    this.fx.poly([x, y - 21, x + 18, y - 10, x + 18, y + 10, x, y + 21, x - 18, y + 10, x - 18, y - 10])
      .fill({ color: tint, alpha: 0.28 }).stroke({ color: tint, width: 1.7 });
  }

  private drawEffects(dt: number): void {
    for (let i = this.flashes.length - 1; i >= 0; i--) {
      const flash = this.flashes[i];
      if (!flash) continue;
      flash.age += dt;
      if (flash.age >= flash.life) { this.flashes.splice(i, 1); continue; }
      const t = flash.age / flash.life;
      const size = flash.size ?? 26;
      if ((flash.kind === 'beam' || flash.kind === 'telegraph' || flash.kind === 'arc') && flash.x2 !== undefined && flash.y2 !== undefined) {
        if (flash.kind === 'arc') {
          this.fx.moveTo(flash.x, flash.y);
          for (let segment = 1; segment < 7; segment++) {
            const f = segment / 7;
            const jitter = Math.sin(segment * 5 + flash.spin + this.ticker * 26) * 7;
            this.fx.lineTo(flash.x + (flash.x2 - flash.x) * f + jitter, flash.y + (flash.y2 - flash.y) * f - jitter);
          }
          this.fx.lineTo(flash.x2, flash.y2).stroke({ color: flash.color, alpha: (1 - t) * 0.9, width: 2 });
          continue;
        }
        if (flash.kind === 'telegraph') {
          this.fx.moveTo(flash.x, flash.y).lineTo(flash.x2, flash.y2).stroke({ color: flash.color, width: size, alpha: 0.24 + Math.sin(this.ticker * 18) * 0.18 });
          continue;
        }
        this.fx.moveTo(flash.x, flash.y).lineTo(flash.x2, flash.y2)
          .stroke({ color: flash.color, width: size * (2.2 - t), alpha: (1 - t) * 0.31 });
        this.fx.moveTo(flash.x, flash.y).lineTo(flash.x2, flash.y2)
          .stroke({ color: 0xfff3f6, width: size * 0.52, alpha: (1 - t) * 0.94 });
        continue;
      }
      const opacity = (1 - t) * (0.27 + this.settings.flashes * 0.58);
      this.fx.circle(flash.x, flash.y, size * (0.18 + t * 1.4)).stroke({ color: flash.color, alpha: opacity, width: 1.4 });
      if ((flash.kind === 'destroy' || flash.kind === 'defeat') && size >= 50) {
        this.fx.circle(flash.x, flash.y, size * (0.12 + t * 0.61)).fill({ color: flash.color, alpha: opacity * 0.22 });
        if (t > 0.2) this.fx.circle(flash.x, flash.y, size * (t - 0.14)).stroke({ color: 0xffe8d8, alpha: opacity, width: 2.2 });
      }
    }
  }

  closestTower(game: Simulation, point: Point): number | null {
    return game.towers.find((tower) => distanceTo(tower, point) <= 21)?.id ?? null;
  }

  closestEnemy(game: Simulation, point: Point): number | null {
    let best = Infinity;
    let id: number | null = null;
    for (const enemy of game.enemies) {
      const distance = distanceTo(point, enemy);
      if (distance <= enemy.radius + 6 && distance < best && !isCloaked(enemy, game.time)) { best = distance; id = enemy.id; }
    }
    return id;
  }

  destroy(): void {
    this.post?.destroy();
    this.app.destroy({ removeView: true }, { children: true, texture: true, textureSource: true });
    this.ships.clear();
    this.platforms.clear();
    this.flashes.length = 0;
  }
}
