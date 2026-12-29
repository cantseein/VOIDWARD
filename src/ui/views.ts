import type { Speed } from '../core/clock';
import { BRANCHES, DAMAGE_TYPES, ENEMIES, ENEMY_KINDS, SECTORS, TOWERS, TOWER_KINDS } from '../data/combatConfig';
import type { Difficulty, Sector } from '../data/combatConfig';
import { ABILITIES, ABILITY_KEYS, BOSSES, RESEARCH, RESEARCH_KEYS } from '../data/strategy';
import type { Ability } from '../data/strategy';
import { PRIORITIES } from '../game/model';
import type { Mode } from '../game/model';
import type { Simulation } from '../game/simulation';
import { HAZARDS, STAGES } from '../game/waves';
import { difficultyAvailable, PRESETS } from '../persistence/storage';
import type { Checkpoints, Profile, Settings } from '../persistence/storage';
import type { SceneState } from '../rendering/scene';
import { icon } from './icons';

export type Modal = 'settings' | 'research' | 'codex' | 'statistics' | 'choose' | 'pause' | 'reset' | null;
export const fmt = (value: number): string => Math.ceil(Math.max(0, value)).toLocaleString('en-GB');
export const ACHIEVEMENTS = {
  'first-contact': ['First Contact', 'Complete the opening campaign stage.'],
  'capital-killer': ['Capital Killer', 'Destroy a capital ship.'],
  'last-light': ['The Last Light', 'Win the 50-wave campaign.'],
  'night-watch': ['Night Watch', 'Win the campaign on Nightmare.'],
  'long-watch': ['The Long Watch', 'Complete 30 Endless waves.'],
  'arsenal': ['Full Arsenal', 'Deploy all eight tower classes.'],
  'one-thousand': ['A Thousand Lights', 'Destroy a thousand hostile craft.'],
} as const;

const resourceBar = (ratio: number, name: string): string => `<span class="bar ${name}"><i style="width:${Math.max(0, Math.min(ratio, 1)) * 100}%"></i></span>`;
const button = (action: string, label: string, classes = ''): string => `<button class="${classes}" data-action="${action}">${label}</button>`;
const brand = (): string => `<div class="brand"><span class="brand-mark">${icon('brand', 24)}</span><div><strong>VOIDWARD</strong><small>ORBITAL DEFENCE</small></div></div>`;

export function menuView(checkpoints: Checkpoints): string {
  return `<header class="menu-top"><div class="menu-identity">${icon('brand', 32)}<span>ORBITAL DEFENCE COMMAND</span></div>
    <nav aria-label="Main menu tools">${button('codex', 'Codex &amp; Archive')}${button('statistics', 'Statistics &amp; Achievements')}${button('settings', `${icon('settings', 18)} Settings`)}</nav></header>
  <main class="menu-body"><div class="menu-copy"><p class="eyebrow"><span></span> ORBITAL COMMAND RELAY</p><h1>VOID<span>WARD</span></h1>
    <p class="tagline">The last light in an endless void.</p><div class="menu-actions">
      ${checkpoints.campaign ? button('resume:campaign', 'Continue Campaign <span>↗</span>', 'primary menu-action') : ''}
      ${button('choose:campaign', 'New Campaign <span>↗</span>', `${checkpoints.campaign ? '' : 'primary '}menu-action`)}
      ${button('choose:endless', 'Endless Survival <span>↗</span>', 'menu-action')}
      ${checkpoints.endless ? button('resume:endless', 'Resume Endless <span>↗</span>', 'menu-action') : ''}
    </div></div><div class="menu-caption"><span class="signal"></span> STATION SIGNAL ACQUIRED</div></main>
    <footer class="menu-footer"><span>SECTOR 07 / OUTER ORBIT</span><span><i></i> LOCAL OPERATIONS</span></footer>`;
}

interface HudInput {
  game: Simulation; state: SceneState; speed: Speed; ability: Ability | null; tutorial: boolean;
  telemetry: string; settings: Settings;
}

function minimap(game: Simulation): string {
  let dots = '';
  let capitals = '';
  for (const enemy of game.enemies) {
    const x = Math.round(enemy.x);
    const y = Math.round(enemy.y);
    if (enemy.boss) capitals += `M${x} ${y - 20}l17 20-17 20-17-20z`;
    else dots += `M${x} ${y - 14}l12 23h-24z`;
  }
  const towers = game.towers.map((tower) => `M${Math.round(tower.x - 8)} ${Math.round(tower.y - 8)}h16v16h-16z`).join('');
  return `<button class="minimap panel" data-action="recenter" aria-label="Tactical minimap, recenter camera" title="Recenter camera"><small>TACTICAL MAP</small><svg viewBox="-590 -590 1180 1180" aria-hidden="true"><circle r="560" fill="#111025" stroke="#393657" stroke-width="9"/><path d="M-560 0H560M0-560V560" stroke="#2b2949" stroke-width="7"/><circle r="322" fill="none" stroke="#7f629b" stroke-width="8"/><path d="M0-61 50-30v60L0 61-50 30v-60z" fill="#65e6ed"/><path d="${towers}" fill="#bda0ff"/><path d="${dots}" fill="#ff788d"/><path d="${capitals}" fill="#ffd1ff"/></svg></button>`;
}

export function hudView({ game, state, speed, ability, tutorial, telemetry, settings }: HudInput): string {
  const station = game.station;
  const tower = game.towers.find((item) => item.id === state.selected);
  const stats = tower ? game.stats(tower) : null;
  const boss = game.activeBoss;
  const phase = game.phase;
  const target = game.enemies.find((enemy) => enemy.id === game.focus);
  const tip = game.wave === 1 ? 'Select Pulse or Railgun and place platforms in the ring along the inbound arrows. Call the wave when ready.'
    : game.wave === 2 ? 'Waves can attack from several directions. Expand your crossfire and divert shields toward the heaviest approach.'
    : 'Railgun rounds pierce armour. Unlock Plasma for clusters and open Research when points become available.';
  return `<header class="topbar interactive">${brand()}
    <div class="status"><div><small>CREDITS</small><b>${fmt(game.credits)}</b></div><div><small>RESEARCH</small><b>${fmt(game.researchPoints)}</b></div>
    <div><small>REACTOR</small><b>${game.powerUsed} <i>/ ${station.power}</i></b>${resourceBar(game.powerUsed / station.power, 'power')}</div>
    <div><small>HULL</small><b>${fmt(station.hull)} <i>/ ${station.maxHull}</i></b>${resourceBar(station.hull / station.maxHull, 'hull')}</div></div>
    <div class="top-actions"><div class="speeds">${([0, 1, 2, 4] as const).map((rate) => `<button data-action="speed:${rate}" aria-pressed="${speed === rate}">${rate ? `${rate}×` : 'Pause'}</button>`).join('')}</div>${button('pause', `${icon('settings', 19)}<span class="sr-only">Pause menu</span>`, 'icon-button')}</div></header>
  <aside class="brief panel interactive"><small>${game.mode === 'endless' ? 'ENDLESS' : STAGES[game.stage]?.toUpperCase()} • <span>WAVE ${String(game.wave).padStart(2, '0')}</span></small>
    <h1>${game.plan.name}</h1><p>${phase === 'combat' ? `${fmt(game.enemiesRemaining)} hostile contacts remaining` : game.plan.transmission}</p>
    ${phase === 'prep' ? `<div class="wave-preview"><span>${game.plan.orders.length} contacts</span><span>${game.plan.vectors.length} ${game.plan.vectors.length === 1 ? 'vector' : 'vectors'}</span>${game.wave > 1 ? `<span>${fmt(game.prepRemaining)} s</span>` : ''}</div>${button('wave', 'Call wave <span>↗</span>', 'primary wide')}` : ''}
    ${game.hazard ? `<div class="hazard" role="status">${HAZARDS[game.hazard.kind]} · ${game.hazard.warning > 0 ? `in ${fmt(game.hazard.warning)} s` : `${fmt(game.hazard.remaining)} s`}</div>` : ''}
    ${target ? `<div class="focus-label">FOCUS: ${target.module ?? (target.boss ? BOSSES[target.boss].name : ENEMIES[target.kind].name)} ${button('clear-focus', 'Clear')}</div>` : ''}</aside>
  <aside class="shield-panel panel interactive"><small>DIRECTIONAL SHIELDS</small><div class="sectors">${SECTORS.map((name, i) => `<button data-action="shield:${i}" aria-label="Divert to ${name}" aria-pressed="${station.reinforced === i}"><b>${name[0]}</b><span>${fmt(station.shields[i as Sector].charge)}</span>${resourceBar(station.shields[i as Sector].charge / game.shieldMax(i as Sector), 'shield')}</button>`).join('')}</div>
    <div class="station-actions">${button('reactor', `Reactor +5 · ${game.reactorCost}`)}<button data-action="repair" ${phase !== 'prep' || station.hull >= station.maxHull ? 'disabled' : ''}>Repair · ${game.repairCost}</button>${button('research', `${icon('research', 14)} Research`, 'research-link')}</div></aside>
  ${tower && stats ? `<aside class="inspector panel interactive"><small>PLATFORM / LEVEL ${tower.level}</small><h2>${TOWERS[tower.kind].name}</h2>
    <p>${fmt(stats.damage)} DMG · ${stats.range} RNG · ${stats.interval.toFixed(2)} s · ${stats.power} PWR</p><p>${fmt(tower.damage)} damage dealt · ${tower.kills} kills</p>
    <label>Target priority<select data-action="priority">${Object.entries(PRIORITIES).map(([key, value]) => `<option value="${key}" ${tower.priority === key ? 'selected' : ''}>${value}</option>`).join('')}</select></label>
    ${tower.branch !== null ? `<p class="branch-label">${BRANCHES[tower.kind][tower.branch][0]}</p>` : ''}
    <div class="station-actions">${tower.level === 2 ? BRANCHES[tower.kind].map(([name, description], i) => `<button class="branch" data-action="upgrade:${i}" title="${description}">${name} · ${game.upgradeCost(tower)}</button>`).join('') : `<button data-action="upgrade" ${tower.level >= 5 ? 'disabled' : ''}>${tower.level >= 5 ? 'Fully upgraded' : `Upgrade · ${game.upgradeCost(tower)}`}</button>`}${button('sell', `Sell · ${game.sellValue(tower)}`)}</div></aside>` : ''}
  ${boss && boss.boss ? `<div class="boss-hud"><small>CAPITAL CONTACT · PHASE ${boss.bossPhase}/3</small><h2>${BOSSES[boss.boss].name}</h2><div class="boss-health"><i style="width:${boss.hp / boss.maxHp * 100}%"></i><span></span><span></span></div></div>` : ''}
  ${tutorial && game.wave < 4 ? `<aside class="tutorial panel interactive"><small>FLIGHT TRAINING / ${game.wave} OF 3</small><p>${tip}</p>${button('skip-tutorial', 'Skip training')}</aside>` : ''}
  <footer class="bottom"><div class="abilities interactive" aria-label="Tactical abilities">${ABILITY_KEYS.map((key) => {
    const def = ABILITIES[key];
    const cooldown = game.abilityCooldown(key);
    return `<button title="${def.description}" aria-label="${def.name}" aria-pressed="${ability === key}" data-action="ability:${key}" ${cooldown > 0 ? 'disabled' : ''} style="--cooldown:${Math.min(360, cooldown / game.abilityDuration(key) * 360)}deg;--ability:#${def.color.toString(16)}"><span class="cooldown-icon">${icon(key, 21)}</span><span>${def.name}</span><kbd>${def.key}</kbd>${cooldown > 0 ? `<b>${fmt(cooldown)}</b>` : ''}</button>`;
  }).join('')}</div><div class="build panel interactive"><small>CONSTRUCTION</small><div class="build-list">${TOWER_KINDS.map((kind, i) => {
    const data = TOWERS[kind];
    const locked = game.mode === 'campaign' && game.wave < data.unlock;
    return `<button data-action="build:${kind}" aria-pressed="${state.build === kind}" ${locked ? 'disabled' : ''} title="${data.description}" style="--tower:#${data.color.toString(16)}"><span class="build-icon">${icon(kind, 22)}</span><kbd>${i + 1}</kbd><strong>${data.name}</strong><span>${locked ? `WAVE ${data.unlock}` : `${data.cost} CR · ${data.power} PWR`}</span></button>`;
  }).join('')}</div></div><div class="keyline">WASD / drag to pan <span>·</span> Scroll to zoom <span>·</span> Space to recenter <span>·</span> F to focus</div></footer>
  <div class="map-wrap interactive">${minimap(game)}</div>${settings.performance ? `<output class="performance">${telemetry}</output>` : ''}`;
}

function settingsView(settings: Settings): string {
  const options = (key: keyof Settings, label: string, values: readonly (string | number)[]): string => `<label>${label}<select data-setting="${key}">${values.map((v) => `<option value="${v}" ${settings[key] === v ? 'selected' : ''}>${v === 'native' ? 'Native (VSync)' : v}</option>`).join('')}</select></label>`;
  const range = (key: keyof Settings, label: string): string => `<label>${label}<input data-setting="${key}" type="range" min="0" max="1" step="0.05" value="${settings[key]}"></label>`;
  const toggle = (key: keyof Settings, label: string): string => `<label class="toggle"><input data-setting="${key}" type="checkbox" ${settings[key] ? 'checked' : ''}>${label}</label>`;
  return `<div class="settings-grid"><section><h3>Display</h3>${options('preset', 'Graphics preset', PRESETS)}${options('fps', 'Frame rate', [30, 60, 'native'])}${options('resolution', 'Maximum pixel ratio', [1, 1.5, 2])}${toggle('nebula', 'Animated nebula')}${toggle('bloom', 'Bloom')}${toggle('distortion', 'Distortion effects')}${toggle('performance', 'Performance overlay')}</section>
    <section><h3>Audio</h3>${range('master', 'Master volume')}${range('music', 'Music volume')}${range('sfx', 'Effects volume')}${toggle('mute', 'Mute')}</section>
    <section><h3>Accessibility</h3>${toggle('reducedMotion', 'Reduced motion')}${toggle('contrast', 'High-contrast indicators')}${toggle('damageNumbers', 'Damage numbers')}${range('shake', 'Screen shake')}${range('particles', 'Particle density')}${range('flashes', 'Flash intensity')}</section></div>`;
}

function researchView(game: Simulation): string {
  return `<p class="modal-subtitle">${game.researchPoints} research points available</p><div class="research-tree">${RESEARCH_KEYS.filter((key) => !('requires' in RESEARCH[key])).map((root) => {
    const keys = [root, ...RESEARCH_KEYS.filter((key) => { const node = RESEARCH[key]; return 'requires' in node && node.requires === root; })];
    return `<section><h3>${RESEARCH[root].branch}</h3>${keys.map((key) => {
      const node = RESEARCH[key];
      const acquired = game.research.has(key);
      const locked = 'requires' in node && !game.research.has(node.requires);
      return `<button data-action="research-node:${key}" ${acquired || locked || game.researchPoints < node.cost ? 'disabled' : ''}><strong>${node.name}</strong><span>${node.description}</span><small>${acquired ? 'INSTALLED' : locked ? 'REQUIRES PREVIOUS NODE' : `${node.cost} RP`}</small></button>`;
    }).join('')}</section>`;
  }).join('')}</div>`;
}

function codexView(profile: Profile, tab: string): string {
  const tabs = ['Fleet', 'Platforms', 'Lore'];
  let cards = '';
  if (tab === 'Fleet') cards = ENEMY_KINDS.map((kind) => {
    const def = ENEMIES[kind];
    return profile.encounters.includes(kind) ? `<article><h3>${def.name}</h3><p>${def.description}</p><small>${def.hp} HULL · ${def.shield} SHIELD</small></article>` : '<article class="unseen"><h3>Unidentified contact</h3><p>Encounter this craft to unlock its archive entry.</p></article>';
  }).join('');
  if (tab === 'Platforms') cards = TOWER_KINDS.map((kind) => {
    const def = TOWERS[kind];
    return profile.towers.includes(kind) ? `<article>${icon(kind)}<h3>${def.name}</h3><p>${def.description}</p><small>${BRANCHES[kind].map(([name]) => name).join(' / ')}</small></article>` : '<article class="unseen"><h3>Classified platform</h3><p>Deploy this platform to unlock its archive entry.</p></article>';
  }).join('');
  if (tab === 'Lore') cards = STAGES.map((name, i) => `<article><small>CAMPAIGN STAGE ${i + 1}</small><h3>${name}</h3><p>${i <= profile.stages ? ['The defence relay at Outer Orbit is the last human signal still broadcasting.', 'The first capital ship confirmed the outer siege was a coordinated fleet action.', 'Wreckage from the old defence line has drifted into the station’s path.', 'The station authorised experimental gravity weapons as siege fleets closed in.', 'The last defence grid went dark everywhere except at VOIDWARD.'][i] : 'Clear the previous stage to recover this transmission.'}</p></article>`).join('');
  return `<div class="tabs">${tabs.map((item) => `<button data-action="codex-tab:${item}" aria-pressed="${item === tab}">${item}</button>`).join('')}</div><div class="codex-grid">${cards}</div>`;
}

function statisticsView(profile: Profile): string {
  return `<div class="summary-stats"><div><small>RUNS</small><b>${profile.runs}</b></div><div><small>VICTORIES</small><b>${profile.wins}</b></div><div><small>HOSTILES DESTROYED</small><b>${fmt(profile.kills)}</b></div><div><small>STAGES CLEARED</small><b>${profile.stages}/5</b></div></div>
    <h3>Achievements</h3><div class="achievement-list">${Object.entries(ACHIEVEMENTS).map(([key, [name, description]]) => `<article class="${profile.achievements.includes(key) ? 'unlocked' : ''}"><strong>${name}</strong><p>${description}</p></article>`).join('')}</div>
    <h3>Endless records</h3>${profile.scores.length ? `<ol class="leaderboard">${profile.scores.map((score) => `<li><strong>Wave ${score.wave}</strong><span>${score.difficulty} · ${score.kills} kills · seed ${score.seed}</span></li>`).join('')}</ol>` : '<p>Complete an Endless run to record your score.</p>'}`;
}

export function modalView(modal: Exclude<Modal, null>, game: Simulation, settings: Settings, profile: Profile, checkpoints: Checkpoints,
  mode: Mode, selectedDifficulty: Difficulty, tab: string, inGame: boolean): string {
  const titles: Record<Exclude<Modal, null>, string> = { settings: 'Settings', research: 'In-run research', codex: 'Codex & Archive',
    statistics: 'Statistics & Achievements', choose: mode === 'campaign' ? 'New Campaign' : 'Endless Survival', pause: 'Operation paused', reset: 'Reset saved data' };
  let content = '';
  if (modal === 'settings') content = `${settingsView(settings)}${!inGame ? `<div class="modal-footer">${button('reset', 'Reset saved data', 'danger')}</div>` : ''}`;
  if (modal === 'research') content = researchView(game);
  if (modal === 'codex') content = codexView(profile, tab);
  if (modal === 'statistics') content = statisticsView(profile);
  if (modal === 'choose') content = `<p class="modal-subtitle">${mode === 'campaign' ? 'Defend the station through 50 waves across five stages.' : 'Defend against seeded fleets. Every tower is available from wave one.'}</p>
    <div class="difficulty-list">${(['Cadet', 'Commander', 'Nightmare'] as const).map((difficulty) => {
      const available = difficultyAvailable(profile, difficulty);
      const description = !available ? 'Clear Broken Orbit to unlock.' : difficulty === 'Cadet' ? 'More starting credits and lighter enemy fleets.'
        : difficulty === 'Commander' ? 'Standard economy and fleet strength.' : 'Faster fleets, harder bosses, and fewer starting credits.';
      return `<button data-action="difficulty:${difficulty}" aria-pressed="${selectedDifficulty === difficulty}" ${available ? '' : 'disabled'}><strong>${difficulty}</strong><span>${description}</span></button>`;
    }).join('')}</div>
    ${mode === 'endless' ? '<label class="seed-label">Seed (optional)<input inputmode="numeric" type="number" min="0" max="4294967295" data-seed placeholder="Random seed"></label>' : ''}
    ${checkpoints[mode] ? '<p class="hazard">Launching a new run will replace the existing checkpoint.</p>' : ''}<div class="modal-footer">${button('launch', checkpoints[mode] ? 'Replace checkpoint and launch' : 'Launch operation', 'primary')}</div>`;
  if (modal === 'pause') content = `<p>Camera and placement remain available when you use the speed controls.</p><div class="pause-list">${button('close', 'Resume operation', 'primary')}${button('settings', 'Settings')}${button('return-menu', 'Return to main menu')}</div>`;
  if (modal === 'reset') content = `<p>Clear campaign and Endless checkpoints, achievements, statistics, and settings on this browser.</p><div class="modal-footer">${button('settings', 'Cancel')}${button('confirm-reset', 'Reset saved data', 'danger')}</div>`;
  return `<div class="veil interactive"><section class="panel modal ${modal === 'choose' || modal === 'pause' || modal === 'reset' ? 'compact' : ''}" role="dialog" aria-modal="true" aria-labelledby="dialog-title"><div class="modal-top"><h2 id="dialog-title">${titles[modal]}</h2><button data-action="close" aria-label="Close dialog">×</button></div>${content}</section></div>`;
}

export function resultView(game: Simulation): string {
  const total = DAMAGE_TYPES.reduce((sum, key) => sum + game.damageByType[key], 0);
  const victory = game.phase === 'victory';
  return `<div class="veil interactive"><section class="panel result" role="dialog" aria-modal="true" aria-label="Run summary"><small>${victory ? 'CAMPAIGN COMPLETE' : 'OPERATION ENDED'}</small><h1>${victory ? 'Signal secured' : 'Station lost'}</h1>
    <p>Wave ${game.wave} · ${fmt(game.kills)} hostile craft destroyed · ${game.bossesDefeated} capital ships destroyed</p>
    <div class="report-chart" aria-label="Damage breakdown">${DAMAGE_TYPES.map((key) => `<div><span>${key}</span><svg viewBox="0 0 100 5" preserveAspectRatio="none" aria-hidden="true"><rect width="100" height="5" rx="1" fill="#241d39"/><rect width="${total ? game.damageByType[key] / total * 100 : 0}" height="5" rx="1" fill="${{ kinetic: '#bb92ff', energy: '#65e6ed', explosive: '#ffb86b', gravity: '#f1afff' }[key]}"/></svg><b>${fmt(game.damageByType[key])}</b></div>`).join('')}</div>
    ${button('return-menu', 'Return to main menu', 'primary')}</section></div>`;
}
