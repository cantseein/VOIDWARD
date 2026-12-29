# VOIDWARD implementation report

## Delivery

VOIDWARD runs locally in a desktop browser. The release uses TypeScript strict mode, Vite 8.4.1, PixiJS 8.23.0, WebGL2, procedural Web Audio, and versioned browser storage. The npm lockfile records the installed dependency graph.

| Area | Delivered | Verification and limits |
| --- | --- | --- |
| Simulation | Fixed 60 Hz gameplay, render interpolation, pause and speed controls, independent random streams, spatial hash, swept collision, hitscan, and capped spawn queues | Unit tests cover timing, PRNG, spatial queries, and combat invariants. |
| Economy and defence | Free orbital placement, reactor limits, four shields, reinforcement, credits, repairs, upgrades, and phase-dependent resale | Verified through both headless and browser controls. |
| Combat roster | Eight tower classes, five levels, 16 branch paths, eight hostile hulls, drones, cloaking, chaining, gravity fields, and tactical focus | Each tower damages enemies with both paths. Browser coverage includes focusing a boss module through the battlefield. |
| Campaign and Endless | Fifty authored wave patterns, three multi-phase capital ships, three hazards, three difficulties, 16 research nodes, and four abilities | Normal-action Commander clears Campaign 1–50 and Endless 1–30. The campaign and Endless balance tests each use one deterministic seed. |
| UI and persistence | Menu, tutorial, HUD, inspector, Codex, achievements, research, settings, results, and separate campaign and Endless checkpoints | Checked four sizes through 4K. Save tests cover schema validation, quota failure, backup recovery, and exact checkpoint round-trip. |
| Graphics and audio | Cached stars and planet, evolving nebula, half-resolution bloom, local lensing and ripples, pooled particles, procedural music, and voice-limited SFX | Chromium exercised all presets and an active shockwave. Lens rendering shares a single local back-buffer region per frame. |

Cadet and Commander open immediately. Nightmare unlocks after clearing Broken Orbit on the profile. Clicking the same reinforced sector toggles back to Balanced. A tap of `W` selects Orbital Strike while holding it pans the camera.

## Automated checks

- `tsc --noEmit` and `npm run build` passed. Vite produced the standard release in `dist/`, and the asset scan found zero test-hook markers.
- `npm run test` passed **25 tests in 5 files**. The full Commander strategy uses the same placement, research, upgrades, focus and ability methods available to the UI.
- `npm run test:e2e` passed **9 tests** in Chromium via ANGLE SwiftShader. Playwright writes viewport screenshots under `test-results/e2e/`.
- The local Vite production preview entered combat with zero application errors, zero external requests, and no test API exposed when opened with `?testMode=1`.
- Browser audio rendered a two-second offline stress mix with all volume controls at maximum. The measured sample peak was **0.6230 full scale**.

## Native 1440p benchmark

The 2560×1440 benchmark used a hardware-accelerated Chromium browser at DPR 1. After a five-second warm-up, the harness sampled frame intervals for 45 seconds per preset. The scenario included 45 platforms across all eight classes, up to 256 hostile craft, 20 drones and five overlapping singularities.

High and Ultra both stayed within the 16.67 ms frame budget at p95 on the test system. Results depend on hardware and browser configuration. See [the browser guide](WEB.md) for reproduction commands. Add `--seconds=120` to repeat the sustained run. Keep raw reports local because they include hardware and browser details.

## Verification limits

- Browser automation and the hardware benchmark covered one Chromium configuration. Firefox, other driver stacks and physical 120/144 Hz displays remain unverified.
- The two-minute single-wave soak measures JavaScript heap under sustained load. Longer real-session soaks and VRAM behaviour remain unverified.
- The automated Commander clears establish viability for the recorded strategies and seeds. Difficulty tuning across an exhaustive seed set and independent human playtesting remain unverified.
- Additional cosmetic details from the specification, including shooting stars and enemy hull stretching near a singularity, are outside the delivered effects set.
