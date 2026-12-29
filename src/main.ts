import { DualClock } from './core/clock';
import { VoidAudio } from './audio/engine';
import type { Speed } from './core/clock';
import type { Point } from './core/geometry';
import { TOWERS, TOWER_KINDS } from './data/combatConfig';
import type { Difficulty, Sector, TowerKind } from './data/combatConfig';
import { ABILITIES, BOSSES } from './data/strategy';
import type { Ability, ResearchId } from './data/strategy';
import type { Mode, Priority } from './game/model';
import { Simulation } from './game/simulation';
import { DEFAULT_SETTINGS, difficultyAvailable, emptyProfile, isCheckpoints, isProfile, isSettings, KEYS, readSave, writeSave } from './persistence/storage';
import type { Checkpoints, Settings } from './persistence/storage';
import { BattleScene } from './rendering/scene';
import type { SceneState } from './rendering/scene';
import { hudView, menuView, modalView, resultView } from './ui/views';
import type { Modal } from './ui/views';
import { patchMarkup } from './ui/patch';
import './style.css';

const storage = { getItem: (key: string) => localStorage.getItem(key), setItem: (key: string, value: string) => localStorage.setItem(key, value) };

function seedValue(): number {
  return crypto.getRandomValues(new Uint32Array(1))[0] ?? 0x4b7661;
}

async function boot(): Promise<void> {
  const mount = document.querySelector<HTMLElement>('#battlefield');
  const ui = document.querySelector<HTMLElement>('#interface');
  if (!mount || !ui) return;
  ui.innerHTML = '<div id="page-content"></div><div id="modal-content"></div><div class="toast" role="status" hidden></div><div class="arrival" role="status" hidden><small>CAPITAL SIGNATURE ACQUIRED</small><strong></strong></div>';
  const page = ui.querySelector<HTMLElement>('#page-content');
  const overlay = ui.querySelector<HTMLElement>('#modal-content');
  const toast = ui.querySelector<HTMLElement>('.toast');
  const arrival = ui.querySelector<HTMLElement>('.arrival');
  const arrivalName = arrival?.querySelector('strong');
  if (!page || !overlay || !toast || !arrival || !arrivalName) return;
  const settingsLoad = readSave(storage, KEYS.settings, isSettings, DEFAULT_SETTINGS);
  const profileLoad = readSave(storage, KEYS.profile, isProfile, emptyProfile());
  const checkpointsLoad = readSave(storage, KEYS.checkpoint, isCheckpoints, {});
  let settings = { ...settingsLoad.value };
  let profile = profileLoad.value;
  let checkpoints: Checkpoints = checkpointsLoad.value;
  const scene = new BattleScene(mount);
  await scene.init();
  let game = new Simulation();
  let inGame = false;
  let modal: Modal = null;
  let modalPreviousSpeed: Speed = 1;
  let mode: Mode = 'campaign';
  let difficulty: Difficulty = 'Commander';
  let archive = 'Fleet';
  let tutorial = false;
  let ability: Ability | null = null;
  let operationRecorded = false;
  const clock = new DualClock();
  const state: SceneState = { build: null, selected: null, pointer: null, ability: null, menu: true };
  const listeners = new AbortController();
  const hudParser = document.createElement('template');
  const { signal } = listeners;
  const keys = new Set<string>();
  let frame = 0;
  let lastUi = '';
  let lastOverlay = '';
  let noticeTime = 0;
  let telemetry = '';
  let frameSimMs = 0;
  let testSession = false;
  let hovered: Point | null = null;
  let wDown = 0;
  let audio: VoidAudio | null = null;
  let audioContext: AudioContext | null = null;
  let audioUnavailable = false;
  let arrivalTime = 0;
  let announcedBoss: number | null = null;
  let resultDelay = 0;
  let renderUnavailable = false;

  const notify = (message: string): void => { if (message) { toast.textContent = message; toast.hidden = false; noticeTime = 4.5; } };
  notify(settingsLoad.warning || profileLoad.warning || checkpointsLoad.warning);

  function applySettings(): void {
    clock.rate = settings.fps;
    document.documentElement.classList.toggle('contrast', settings.contrast);
    document.documentElement.classList.toggle('reduced-motion', settings.reducedMotion);
    scene.configure(settings);
    audio?.configure(settings);
  }
  applySettings();

  function unlockAudio(): void {
    if (audioUnavailable) return;
    try {
      if (!audioContext) {
        audioContext = new AudioContext();
        audio = new VoidAudio(audioContext);
        audio.configure(settings);
        audio.startMusic();
      }
      if (audioContext.state === 'suspended') void audioContext.resume().catch(() => undefined);
    } catch { audioUnavailable = true; }
  }
  window.addEventListener('pointerdown', unlockAudio, { signal, capture: true });
  window.addEventListener('keydown', unlockAudio, { signal, capture: true });
  function playAudio(play: (engine: VoidAudio) => void): void {
    if (!audio) return;
    try { play(audio); } catch { audio = null; audioUnavailable = true; }
  }

  function saveCheckpoints(): void { notify(writeSave(storage, KEYS.checkpoint, isCheckpoints, checkpoints)); }
  function saveProfile(): void { notify(writeSave(storage, KEYS.profile, isProfile, profile)); }
  function saveRun(): void {
    const snapshot = game.checkpoint();
    if (!inGame || !snapshot || testSession) return;
    checkpoints[game.mode] = snapshot;
    saveCheckpoints();
  }

  function updateProfile(): void {
    if (testSession) return;
    let changed = false;
    for (const kind of game.encountered) if (!profile.encounters.includes(kind)) { profile.encounters.push(kind); changed = true; }
    for (const kind of game.deployed) if (!profile.towers.includes(kind)) { profile.towers.push(kind); changed = true; }
    const completed = game.phase === 'victory' ? 50 : game.wave - 1;
    if (game.mode === 'campaign' && Math.floor(completed / 10) > profile.stages) { profile.stages = Math.floor(completed / 10); changed = true; }
    const award = (key: string, earned: boolean): void => { if (earned && !profile.achievements.includes(key)) { profile.achievements.push(key); changed = true; } };
    award('first-contact', profile.stages > 0);
    award('capital-killer', game.bossesDefeated > 0);
    award('arsenal', profile.towers.length === TOWER_KINDS.length);
    if ((game.phase === 'victory' || game.phase === 'defeat') && !operationRecorded) {
      operationRecorded = true;
      profile.runs++;
      profile.kills += game.kills;
      profile.income += game.income;
      profile.bosses += game.bossesDefeated;
      if (game.phase === 'victory') profile.wins++;
      if (game.mode === 'endless' && game.peakWave > 0) {
        profile.scores.push({ wave: game.peakWave, kills: game.kills, seed: game.seed, difficulty: game.difficulty });
        profile.scores.sort((a, b) => b.wave - a.wave || b.kills - a.kills);
        profile.scores.splice(10);
      }
      award('last-light', game.phase === 'victory');
      award('night-watch', game.phase === 'victory' && game.difficulty === 'Nightmare');
      award('long-watch', game.mode === 'endless' && completed >= 30);
      award('one-thousand', profile.kills >= 1000);
      delete checkpoints[game.mode];
      saveCheckpoints();
      changed = true;
    }
    if (changed) saveProfile();
  }

  function open(next: Modal): void {
    if (inGame && !modal && next) { modalPreviousSpeed = clock.speed; clock.speed = 0; }
    if (inGame && modal && !next) clock.speed = modalPreviousSpeed;
    modal = next;
    keys.clear();
  }

  function launch(next: Simulation, isolated = false): void {
    game = next;
    testSession = isolated;
    inGame = true;
    modal = null;
    clock.speed = 1;
    state.build = null;
    state.selected = null;
    state.pointer = null;
    ability = null;
    scene.camera.reset();
    scene.reset();
    tutorial = game.mode === 'campaign' && game.wave < 4 && !profile.tutorialSeen;
    operationRecorded = false;
    arrivalTime = resultDelay = 0;
    announcedBoss = null;
    saveRun();
  }

  function menu(): void {
    saveRun();
    updateProfile();
    inGame = false;
    modal = null;
    clock.speed = 0;
    state.build = null;
    state.selected = null;
    ability = null;
    scene.reset();
    scene.camera.reset();
    arrivalTime = resultDelay = 0;
    game = new Simulation();
  }

  function chooseBuild(kind: TowerKind): void {
    if (game.mode === 'campaign' && game.wave < TOWERS[kind].unlock) { notify(`Unlocks at wave ${TOWERS[kind].unlock}`); return; }
    state.build = state.build === kind ? null : kind;
    state.selected = null;
    ability = null;
    if (state.build) notify('Choose a position in the construction orbit. Hold Shift to place several.');
  }

  function chooseAbility(key: Ability): void {
    if (game.abilityCooldown(key) > 0) return;
    if (key === 'emp' || key === 'strike') {
      ability = ability === key ? null : key;
      state.build = null;
      if (ability) notify(`Choose a target for ${ABILITIES[key].name}.`);
    } else if (game.useAbility(key)) saveRun();
    else notify('Emergency Repair requires hull damage.');
  }

  function dismissTraining(): void { tutorial = false; profile.tutorialSeen = true; saveProfile(); }

  function paint(): void {
    if (!page || !overlay) return;
    const view = inGame ? hudView({ game, state, speed: clock.speed, ability, tutorial, telemetry, settings }) : menuView(checkpoints);
    if (lastUi !== view) {
      patchMarkup(page, view, hudParser);
      lastUi = view;
    }
    const popup = modal ? modalView(modal, game, settings, profile, checkpoints, mode, difficulty, archive, inGame)
      : inGame && resultDelay <= 0 && (game.phase === 'victory' || game.phase === 'defeat') ? resultView(game) : '';
    if (popup !== lastOverlay) {
      const active = document.activeElement instanceof HTMLElement && overlay.contains(document.activeElement) ? document.activeElement : null;
      const action = active?.dataset.action;
      const setting = active?.dataset.setting;
      const seed = overlay.querySelector<HTMLInputElement>('[data-seed]')?.value;
      const scroll = overlay.querySelector('.modal')?.scrollTop ?? 0;
      overlay.innerHTML = popup;
      const seedInput = overlay.querySelector<HTMLInputElement>('[data-seed]');
      if (seedInput && seed) seedInput.value = seed;
      const panel = overlay.querySelector<HTMLElement>('.modal');
      if (panel) panel.scrollTop = scroll;
      if (active?.hasAttribute('data-seed')) seedInput?.focus();
      else if (action) overlay.querySelector<HTMLElement>(`[data-action="${action}"]`)?.focus();
      else if (setting) overlay.querySelector<HTMLElement>(`[data-setting="${setting}"]`)?.focus();
      else if (popup) overlay.querySelector<HTMLElement>('button')?.focus({ preventScroll: true });
      lastOverlay = popup;
    }
    page.inert = Boolean(popup);
  }

  ui.addEventListener('click', (event) => {
    if (!(event.target instanceof Element)) return;
    const command = event.target.closest<HTMLButtonElement>('button[data-action]')?.dataset.action;
    if (!command) return;
    playAudio((engine) => engine.click());
    const [action, argument] = command.split(':');
    if (action === 'choose') { mode = argument as Mode; open('choose'); }
    if (action === 'difficulty' && difficultyAvailable(profile, argument as Difficulty)) difficulty = argument as Difficulty;
    if (action === 'launch') {
      const seedInput = overlay.querySelector<HTMLInputElement>('[data-seed]');
      if (seedInput?.value && !seedInput.reportValidity()) return;
      const seed = mode === 'endless' ? (seedInput?.value ? Number(seedInput.value) : seedValue()) : 0x4b7661;
      launch(new Simulation(difficulty, mode, seed));
    }
    if (action === 'resume') {
      const snapshot = checkpoints[argument as Mode];
      if (snapshot) launch(Simulation.fromCheckpoint(snapshot));
    }
    if (action === 'return-menu') menu();
    if (action === 'settings' || action === 'research' || action === 'codex' || action === 'statistics' || action === 'pause' || action === 'reset') open(action);
    if (action === 'close') open(null);
    if (action === 'codex-tab' && argument) archive = argument;
    if (action === 'confirm-reset') {
      try {
        for (const key of Object.values(KEYS)) { localStorage.removeItem(key); localStorage.removeItem(`${key}.bak`); }
        profile = emptyProfile(); checkpoints = {}; difficulty = 'Commander'; settings = { ...DEFAULT_SETTINGS }; applySettings(); open(null); notify('Saved data cleared.');
      } catch { notify('Saved data could not be cleared.'); }
    }
    if (action === 'build' && argument) chooseBuild(argument as TowerKind);
    if (action === 'ability' && argument) chooseAbility(argument as Ability);
    if (action === 'speed') clock.speed = Number(argument) as Speed;
    if (action === 'shield') { if (game.divert(Number(argument) as Sector)) saveRun(); else notify('Shield divert is recharging.'); }
    if (action === 'wave') { saveRun(); game.startWave(); if (!clock.speed) clock.speed = 1; }
    if (action === 'upgrade' && state.selected !== null) {
      if (game.upgrade(state.selected, argument === undefined ? undefined : Number(argument) as 0 | 1)) saveRun();
      else notify('Upgrade requires more credits or reactor power.');
    }
    if (action === 'sell' && state.selected !== null && game.sell(state.selected)) { state.selected = null; saveRun(); }
    if (action === 'repair') { if (game.repair()) saveRun(); else notify('Repairs require credits and a preparation window.'); }
    if (action === 'reactor') { if (game.expandReactor()) saveRun(); else notify('Reactor expansion requires more credits.'); }
    if (action === 'research-node' && game.buyResearch(argument as ResearchId)) saveRun();
    if (action === 'skip-tutorial') dismissTraining();
    if (action === 'recenter') scene.camera.reset();
    if (action === 'clear-focus') game.setFocus(null);
    paint();
  }, { signal });

  ui.addEventListener('change', (event) => {
    const target = event.target;
    if (!(target instanceof HTMLSelectElement) && !(target instanceof HTMLInputElement)) return;
    if (target.dataset.action === 'priority' && state.selected !== null) { game.targetPriority(state.selected, target.value as Priority); saveRun(); return; }
    const key = target.dataset.setting as keyof Settings | undefined;
    if (!key) return;
    let value: string | boolean | number = target.value;
    if (target instanceof HTMLInputElement) value = target.type === 'checkbox' ? target.checked : Number(target.value);
    else if ((key === 'fps' && value !== 'native') || key === 'resolution') value = Number(value);
    const next = { ...settings, [key]: value };
    if (!isSettings(next)) return;
    settings = next;
    applySettings();
    notify(writeSave(storage, KEYS.settings, isSettings, settings));
    paint();
  }, { signal });

  let drag: { x: number; y: number; moved: boolean } | null = null;
  mount.addEventListener('contextmenu', (event) => event.preventDefault(), { signal });
  mount.addEventListener('pointerdown', (event) => {
    if (!inGame || modal) return;
    if (game.phase === 'victory' || game.phase === 'defeat') return;
    if (event.button !== 0) {
      drag = { x: event.clientX, y: event.clientY, moved: false };
      mount.setPointerCapture(event.pointerId);
      return;
    }
    mount.focus({ preventScroll: true });
    const world = scene.camera.world({ x: event.clientX, y: event.clientY });
    if (ability) {
      if (game.useAbility(ability, world)) { ability = null; saveRun(); }
      else notify('Choose a target inside the tactical field.');
    } else if (state.build) {
      const problem = game.placementProblem(state.build, world);
      if (problem) notify(problem);
      else {
        state.selected = game.build(state.build, world)?.id ?? null;
        if (!event.shiftKey) state.build = null;
        saveRun();
        updateProfile();
      }
    } else {
      const enemy = scene.closestEnemy(game, world);
      if (enemy !== null) { game.setFocus(enemy); state.selected = null; }
      else state.selected = scene.closestTower(game, world);
    }
    paint();
  }, { signal });
  mount.addEventListener('pointermove', (event) => {
    if (!inGame) return;
    if (drag) {
      const dx = event.clientX - drag.x;
      const dy = event.clientY - drag.y;
      scene.camera.pan(-dx / scene.camera.scale, -dy / scene.camera.scale);
      drag = { x: event.clientX, y: event.clientY, moved: drag.moved || Math.abs(dx) + Math.abs(dy) > 2 };
    }
    hovered = { x: event.clientX, y: event.clientY };
    state.pointer = scene.camera.world(hovered);
  }, { signal });
  mount.addEventListener('pointerup', (event) => {
    if (event.button !== 0 && drag && !drag.moved) { state.build = null; state.selected = null; ability = null; game.setFocus(null); }
    drag = null;
  }, { signal });
  mount.addEventListener('pointercancel', () => { drag = null; }, { signal });
  mount.addEventListener('pointerleave', () => { hovered = null; state.pointer = null; }, { signal });
  mount.addEventListener('wheel', (event) => {
    if (!inGame || modal) return;
    event.preventDefault();
    scene.camera.zoomAt({ x: event.clientX, y: event.clientY }, -event.deltaY * 0.0013);
    if (hovered) state.pointer = scene.camera.world(hovered);
  }, { signal, passive: false });

  window.addEventListener('keydown', (event) => {
    if (event.code === 'Escape' && !event.repeat) {
      if (modal) open(null);
      else if (state.build || state.selected || ability) { state.build = null; state.selected = null; ability = null; }
      else if (inGame && game.phase !== 'victory' && game.phase !== 'defeat') open('pause');
      paint();
      return;
    }
    if (!inGame || modal || event.target instanceof HTMLSelectElement || event.target instanceof HTMLInputElement) return;
    if (event.code === 'Space' && event.target instanceof HTMLButtonElement) return;
    keys.add(event.code);
    if (event.repeat) return;
    if (event.code === 'KeyW') wDown = event.shiftKey ? performance.now() - 200 : performance.now();
    const digit = /^Digit([1-8])$/.exec(event.code)?.[1];
    if (digit) {
      const index = Number(digit) - 1;
      const kind = TOWER_KINDS[index];
      if (event.shiftKey && index < 4) { if (game.divert(index as Sector)) saveRun(); }
      else if (kind) chooseBuild(kind);
    }
    if (event.code === 'KeyQ') chooseAbility('emp');
    if (event.code === 'KeyE') chooseAbility('repair');
    if (event.code === 'KeyR') chooseAbility('overdrive');
    if (event.code === 'KeyF') game.setFocus(game.focus === null && state.pointer ? scene.closestEnemy(game, state.pointer) : null);
    if (event.code === 'Space' || event.code === 'Home' || event.code.startsWith('Arrow')) event.preventDefault();
    if (event.code === 'Space' || event.code === 'Home') scene.camera.reset();
    paint();
  }, { signal });
  window.addEventListener('keyup', (event) => {
    if (keys.delete(event.code) && event.code === 'KeyW' && performance.now() - wDown < 170) chooseAbility('strike');
  }, { signal });
  window.addEventListener('blur', () => keys.clear(), { signal });

  let uiClock = 0;
  let phase = game.phase;
  let wave = game.wave;
  let simulationMs = 0;
  let metricsRequested = false;
  let frames: number[] = [];
  let telemetryTime = 0;
  const tick = (now: number): void => {
    frameSimMs = 0;
    clock.advance(now, (dt) => {
      if (!inGame) return;
      const timings = settings.performance || metricsRequested;
      const start = timings ? performance.now() : 0;
      game.step(dt);
      if (timings) frameSimMs += performance.now() - start;
    }, (dt, alpha) => {
      if (inGame && !modal) {
        const dx = Number(keys.has('KeyD') || keys.has('ArrowRight')) - Number(keys.has('KeyA') || keys.has('ArrowLeft'));
        const dy = Number(keys.has('KeyS') || keys.has('ArrowDown')) - Number(keys.has('ArrowUp') || (keys.has('KeyW') && now - wDown >= 170));
        scene.camera.pan(dx * dt * 330, dy * dt * 330);
      }
      state.menu = !inGame;
      state.ability = ability;
      if (hovered) state.pointer = scene.camera.world(hovered);
      if (inGame) {
        const effects = game.drainEffects();
        scene.consume(effects);
        if (effects.length) playAudio((engine) => engine.play(effects));
        const boss = game.activeBoss;
        if (boss?.boss && boss.id !== announcedBoss) {
          announcedBoss = boss.id;
          arrivalTime = 3.1;
          arrivalName.textContent = BOSSES[boss.boss].name;
          arrival.hidden = false;
        }
        if (phase !== game.phase || wave !== game.wave) {
          if (game.phase === 'prep') saveRun();
          if (game.phase === 'victory' || game.phase === 'defeat') resultDelay = settings.reducedMotion ? 0 : game.phase === 'defeat' ? 2 : 1.15;
          updateProfile();
          if (tutorial && game.wave >= 4) dismissTraining();
          wave = game.wave;
          phase = game.phase;
        }
      }
      playAudio((engine) => engine.update(inGame && game.phase === 'combat' && clock.speed ? Math.min(1, 0.26 + game.enemies.length / 62) : 0));
      if (!renderUnavailable) {
        try { scene.draw(game, state, dt, alpha); }
        catch (error) { renderUnavailable = true; notify('Renderer unavailable. Reload the saved operation to restore the display.'); console.warn('VOIDWARD rendering stopped.', error); }
      }
      arrivalTime -= dt;
      resultDelay -= dt;
      if (arrivalTime <= 0) arrival.hidden = true;
      noticeTime -= dt;
      if (noticeTime <= 0) toast.hidden = true;
      if (settings.performance && dt > 0) {
        simulationMs += frameSimMs;
        frames.push(dt * 1000);
        telemetryTime += dt;
        if (telemetryTime >= 0.9) {
          const sorted = [...frames].sort((a, b) => a - b);
          const percentile = (p: number): string => (sorted[Math.floor((sorted.length - 1) * p)] ?? 0).toFixed(1);
          telemetry = `${Math.round(frames.length / telemetryTime)} FPS · p50 ${percentile(0.5)} / p95 ${percentile(0.95)} ms · sim ${(simulationMs / frames.length).toFixed(2)} ms · ${game.enemies.length} craft / ${game.projectiles.length} shots`;
          frames = []; telemetryTime = 0; simulationMs = 0;
        }
      }
      uiClock += dt;
      if (uiClock >= 0.12) { paint(); uiClock = 0; }
    });
    frame = requestAnimationFrame(tick);
  };
  paint();
  frame = requestAnimationFrame(tick);
  if ((import.meta.env.DEV || import.meta.env.VITE_ENABLE_TEST_HOOKS === 'true') && new URLSearchParams(location.search).get('testMode') === '1') {
    const { testControls } = await import('./testing/hooks');
    metricsRequested = true;
    window.__VOIDWARD_TEST__ = testControls({ game: () => game, enter: (next) => launch(next, true), paint,
      screen: (point) => scene.camera.screen(point), metrics: () => ({ simMs: frameSimMs }) });
  }
  import.meta.hot?.dispose(() => { cancelAnimationFrame(frame); listeners.abort(); scene.destroy(); audio?.destroy(); void audioContext?.close().catch(() => undefined); });
}

void boot().catch((error: unknown) => {
  const mount = document.querySelector('#interface');
  if (mount) mount.innerHTML = '<div class="veil"><section class="panel result"><h1>Renderer unavailable</h1><p>Enable WebGL in your browser and reload VOIDWARD.</p></section></div>';
  console.error(error);
});
