# VOIDWARD development progress

## Phase 1 — Foundation and dual clock

- Passed `tsc --noEmit`, `npm run build` (Vite 8.4.1), and `npm run test` (4 passed).
- Fixed render cap phase drift discovered by the 120 Hz timing test.
- Added npm lockfile, strict TypeScript, PixiJS v8, Playwright configuration, fixed-step timing, independent seeded randomness, spatial queries, camera, and cached stars.

## Phase 2 — Core playable loop

- Passed strict type checking, `npm run build`, 8 Vitest tests, and the Playwright starter operation (1 passed). The browser test built, upgraded, sold, and won all three starter waves using normal controls with zero page or console errors.
- Playwright supports a local Chromium executable through `VOIDWARD_BROWSER_PATH` and a separate test port through `VOIDWARD_TEST_PORT`.
- Implemented orbital placement, directional shields, diversion, station repairs, reactor capacity, swept collision, hitscan, targeting, staged contacts, and victory/defeat.

## Phase 3 — Full combat roster

- Passed strict type checking and `npm run build`, with 18 Vitest tests passing. The roster suite fires all eight classes through both level-five branches and verifies cloaking, focus, drone caps, and the siege firing ring.
- Added homing, orbital drones, chaining Tesla arcs, impact falloff, lingering plasma, gravity and singularity fields, armour shredding, enemy variants and carrier shielding.

## Phase 4 — Campaign and strategy

- Passed `tsc --noEmit` and 23 Vitest tests. The normal-action Commander strategy cleared Campaign 1–50 and Endless 1–30, including the scheduled capital encounters.
- Added 50 authored fleet patterns, seeded Endless threat budgets, three difficulties, boss modules and phases, three hazards, four abilities, and 16 in-run research nodes.

## Phase 5 — Interface and persistence

- Passed `tsc --noEmit`, 25 Vitest tests, and 2 Playwright tests. Verified checkpoint/research/ability reload, quota and corruption recovery, normal campaign controls, archive, settings and seeded Endless launch.
- Added the full menu, contextual HUD, shield and power readouts, ability controls, research and branch selectors, minimap, tutorial, archive, achievements, charted results and separate Campaign/Endless checkpoints.
- Browser testing caught the invisible ability-tray area intercepting inspector clicks at 1280×720. Its pointer surface now matches its actual buttons.

## Phase 6 — Audiovisual polish

- Passed `npm run build`, 25 Vitest tests, and 2 focused Playwright tests. The browser switched all four presets and rendered an active local shockwave with zero shader warnings or page errors. Offline audio stress mix peaked at 0.6230 full scale.
- Added WebGL2 preflight with standard-rendering fallback, animated nebula, half-resolution bloom, bounded back-buffer distortion, batched particles, arrival banners, damage numbers, directional contacts, and procedural music and sound.

## Phase 7 — Release validation

- Passed `npm run build`, `npm run test` (25 tests in five files), and `npm run test:e2e` (9 tests). Browser coverage included five menus, construction and upgrades, research, persistence, focus targeting, victory, defeat, and 720p, 1080p, 1440p and 4K layouts.
- Production preview entered combat with no external requests or application errors. The release asset scan and browser runtime check found zero test-hook exposure, including with `?testMode=1`.
- The 1440p stress test reached 256 craft, 20 drones and five concurrent singularities. Both High and Ultra met the 60 FPS frame budget at p95.
- Added the reproducible benchmark, README, and implementation report. The report records unverified browser and soak coverage and the remaining secondary cosmetic details.
