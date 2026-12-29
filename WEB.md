# VOIDWARD browser edition

**The last light in an endless void.** VOIDWARD is a local, 360° orbital tower-defence game. Build a network of defensive platforms, redirect station shields, and hold the last signal through a 50-wave campaign or seeded Endless Survival.

## Launch

Use Node.js 22.12+ or 20.19+ with npm and a current Chromium or Firefox browser with WebGL. Installation downloads dependencies. Play, campaign saves, assets, and audio stay local after installation.

```sh
npm install
npm run dev
```

Open the local address printed by Vite. Build and preview the release bundle locally with the following commands.

```sh
npm run build
npm run preview
```

In this workspace the installed Vite entry point also works directly when `npm` is unavailable on PATH. Run `node node_modules/vite/bin/vite.js preview` after building.

From the main menu, start a campaign or create an Endless operation. The campaign introduces weapons as the fleet escalates. Clear Broken Orbit, the third campaign stage, to unlock Nightmare on the local profile. Endless opens all eight platforms immediately, with an optional numeric seed for repeatable waves. The station automatically checkpoints at each preparation window, and Continue returns to that window.

## Controls

| Input | Action |
| --- | --- |
| `1`–`8`, then left click | Select and place a platform. Hold `Shift` to place several of the same type. |
| Click a platform | Inspect, upgrade, specialise at level 3, set target priority, or sell. |
| Click a hostile ship or subsystem | Focus it with all towers in range. Use `F` over a hostile or right click to clear focus. |
| `Shift` + `1`–`4` | Reinforce North, East, South, or West. Select the same sector again to balance. |
| `Q` / tap `W` | Aim EMP Burst or Orbital Strike, then click the target area. |
| `E` / `R` | Emergency Repair / Reactor Overdrive. |
| `A`, `S`, `D`, hold `W`, or arrow keys | Pan. Middle or right mouse drag pans too. |
| Mouse wheel / `Space` or `Home` | Zoom toward the cursor / recenter. |
| `Esc` | Clear selection or open the pause menu. |

The speed buttons change simulation speed. Pausing there leaves the camera, construction, and inspection available. Preparation previews show approach vectors, and calling a wave early pays a Credit bonus.

## Tests

```sh
npm run test
npx playwright install chromium
npm run test:e2e
```

The unit suite includes a normal-action Commander playthrough through Campaign 50 and Endless 30. Playwright defaults to Chromium with ANGLE SwiftShader and records viewport screenshots in `test-results/e2e`. Set `VOIDWARD_BROWSER_PATH` to use an installed Chromium executable. `VOIDWARD_TEST_PORT` changes the E2E server port when needed.

## Browser benchmark

Run both presets with other GPU workloads closed. Check the reported WebGL renderer to confirm hardware acceleration. The report includes device and browser details, so keep it local.

```sh
npm run benchmark -- --preset=High --width=2560 --height=1440 --seconds=45
npm run benchmark -- --preset=Ultra --width=2560 --height=1440 --seconds=45
```

Add `--dpr=2` for high-DPI stress, or `--software` to reproduce the SwiftShader workload. Reports are saved to `test-results` by default. The benchmark starts its own local Vite server and uses the gated test build. The production bundle omits the test controls. See [the implementation report](IMPLEMENTATION_REPORT.md) for measured results and remaining verification limits.
