# VOIDWARD for macOS

Defend a station from every direction in a 70-wave campaign or seeded Endless Survival. The macOS edition runs locally in Swift, MetalKit, AppKit, SwiftUI and AVAudioEngine. It requires macOS 14 or later and a Metal GPU.

## Play

Open **build/VOIDWARD.app**. For a fresh checkout, install Apple’s Command Line Tools or Xcode with Swift 5.10 or later and run the following commands from the repository root.

```sh
./scripts/build-mac.sh
open build/VOIDWARD.app
```

The script builds for the host architecture, creates the icon, assembles the bundle and removes debug symbols from the bundled executable and signs it ad hoc for local use. There are no package downloads. The GPU compiles the embedded Metal shaders at launch. Open `Package.swift` in Xcode for development or run `swift run VOIDWARD`.

Choose **New Campaign** and a station frame. Citadel adds defence, Vanguard boosts fire rate and reach, and Foundry provides more credits. Bastion has stronger, faster-recharging shields. Relay grants eight power and shortens power cooldowns by 15%. The first wave arrives from the upper right. Place a Railgun near the inner ring and two Pulse Cannons farther out along the red arrows. Start the wave when ready.

- Hover over a weapon, power, upgrade or module to see its effect. Locked weapons list the unlock wave. Power cooldowns include difficulty and module effects. Hover over a visible ship or a deployed platform to inspect it. Outside PAIN, press Space to freeze combat while inspecting the battlefield.
- Spend credits on weapons, upgrades, hull patches and reactor expansion. Newly placed platforms sell for a full refund until combat starts. Move platforms for free during preparation.
- Each weapon has eight levels and two specialisations at level three. Tune platforms for range, rapid fire, heavy shots or close defence. At level four, equip Ion, Piercing or Snare payloads during preparation. The outer build ring extends to radius 360, with up to 84 platforms and the usual spacing and power requirements.
- Use research points for 40 upgrades across Core, Weapons, and Powers & economy. After each five-wave block, choose one of three modules for the rest of the run. Effects stack.
- All four difficulty levels are available immediately. Starting options include full arsenal access, extra credits, accelerated spawns and a numeric seed. Endless unlocks every weapon.
- Preparation waits for your command by default. Call the wave within 35 seconds for bonus credits. Auto launch can start subsequent waves when the timer expires.

Open the **Field guide** for ship silhouettes and tactics. Blink Skiffs jump through the outer ring, Menders repair escorts, Scramblers interrupt nearby guns and Battering Rams charge the station. Prisms split into two elite Swarmers. Veil Tenders cloak escorts, Bulwarks deflect bow hits and Nova Bombers charge shots against two shield arcs. Use the Support priority to target Carriers, Menders, Scramblers and boss subsystems.

| Wave | Capital ship | Tactic |
| --- | --- | --- |
| 10 | Cinder Ark | Break the bomb racks to stop incoming asteroids. |
| 20 | The Harbinger | Knock out the two armour plates to expose the hull. |
| 35 | The Hive Sovereign | Disable launch bays to stop elite Swarmers. |
| 50 | The Event Horizon | Target gravity pylons before they interrupt nearby platforms. |
| 55 | Glass Regent | Break its shield nodes and drain the remaining charge with Siphon. |
| 62 | The Choir | Use EMP to silence the resonators that heal escorts and disrupt weapons. |
| 70 | Null Crown | Stop the Skiffs and Rams. Keep opposite shields charged against the paired shots. |

**PAIN** starts with 345 credits before the frame bonus. Every fifth ship is elite. Enemies hit 85% harder than on Commander, travel 34% faster, and arrive in larger fleets. Hazards start on wave four. You have 18 seconds before wave one and eight seconds for each subsequent wave. Tactical freeze, paid hull patches, launch bonuses, extra starting credits and early arsenal unlocks are disabled. Shield regeneration drops to 45% and power cooldowns increase by 40%. Esc still pauses the game.

| Input | Action |
| --- | --- |
| 1–9, 0, −, =, `[`, `]`, `\\`, `;` then click | Place a platform. Hold Shift while clicking to keep building. |
| Click platform | Upgrade, tune, change priority, move or sell. |
| Click hostile or boss subsystem | Focus fire. A direct hull hit takes priority over a nearby ship's selection margin. F or right click clears focus. |
| Shift + 1–4 | Reinforce North, East, South or West. Repeat to balance. |
| Q / W, click | Aim EMP or delayed orbital strike. |
| E / R | Repair hull or activate Reactor Surge. |
| Z / X | Activate Barrier to block damage or Stasis to slow enemy flight and fire. |
| V / B, click | Repulse a group or Mark ships for amplified damage. |
| N / M | Launch an orbital Salvo at visible hostiles or activate Flux to reload weapons and cut ten seconds from other cooldowns. |
| U / I | Upgrade All or open Statistics. |
| Return / Space | Start wave or toggle tactical pause. Construction remains available while frozen. |
| Scroll or pinch | Zoom toward cursor. |
| Arrows or right drag | Pan. Click radar, press C or Home to recenter. |
| Esc | Cancel selection, dismiss a dialog or pause. |
| ⌘, / ⌃⌘F | Settings or full screen. |

Cryo Lance (9, wave 2) slows and reveals targets. Scatter Battery (0, wave 5) covers a cone. Siphon Array (−, wave 9) converts hostile shields into charge for your weakest arc. Executioner (=, wave 18) deals extra damage to wounded hulls. Helios Lance (`[`, wave 14) heats up on repeated hits. Ricochet Disc (`]`, wave 24) skips between nearby ships. Resonance Mortar (`\`, wave 38) leaves delayed secondary blasts. The Terminus Array (`;`) costs 5,000 credits, uses one power at every level, and hits every hostile in range, including cloaked ships. All 16 platforms are available from wave one in Endless.

Endless waves from 71 onwards schedule five times as many ships, with denser arrival timing and room for over 1,000 active hostiles. Reactor expansions raise total station power to a maximum of 5,000.

**Station** lets you change the armour finish and buy four ranks each of hull plating, shield banks, targeting and coolant. **Upgrade All** buys the cheapest remaining weapon levels first. By default it picks the first specialisation at level three and pays for extra reactor capacity only when the next level and the reactor expansion are both affordable. Change either setting in Station. Existing specialisations stay locked. Bulk upgrades never spend research points or buy station refits.

**Statistics** compares damage, share of total platform damage, kills, build count and highest level by weapon, including sold platforms. It also tracks power uses, incoming damage, repairs, salvage and spending. The main menu shows saved runs, the last completed result and career records. When an older run is loaded, the new counters begin at migration.

The game pauses when it loses focus. One campaign and one Endless run can be saved concurrently, including active combat. Starting a new run replaces the corresponding slot. Settings, records and runs are stored in `~/Library/Application Support/VOIDWARD/operations-v1.json`. The native edition uses a separate profile from the [original web edition](WEB.md). Existing browser saves stay in browser storage.

## Rendering and simulation

| Tier | Default display scale | Effects |
| --- | --- | --- |
| Eco | 60% | Reduced background detail, no debris sparks |
| Balanced | 85% | Reduced background detail and sparks |
| High | 115% | Full nebula detail and sparks |
| Metal RT | 115% | High plus ray-traced self-shadows and ambient occlusion |

High is the default. Metal RT appears on devices that support ray queries in render shaders when pipeline and acceleration structure creation both succeed. Each 3D mesh shares a local acceleration structure across its instances. Rays trace against the object's own geometry. The backdrop, shield arcs and weapon effects use rasterisation. The simulation advances in 1/120-second steps with ship interpolation. A dedicated Metal display thread advances the fixed-step simulation, builds the scene and submits each frame. AppKit reads a separate copy of the game for the HUD and applies edits through short simulation transactions. On Apple GPUs, multisample colour and depth attachments stay in tile memory. Indexed meshes share vertices across adjacent triangles on the same face. New profiles target 120 fps. Existing profiles keep their selected limit. Settings → Display offers 30 to 240 fps, subject to hardware limits.

**Settings → Display** lets you override the tier with 60–150% render scale relative to display pixels. High and Metal RT supersample by default. Adaptive resolution temporarily reduces scale under sustained GPU pressure, then gradually recovers. For a fixed resolution, turn adaptation off. The game caps rendering at 24 megapixels, or 12 megapixels with optional 4× multisample anti-aliasing. The HUD stays at native resolution. Frame statistics show presented FPS, fresh FPS, the 95th percentile frame interval and render resolution. Fresh FPS counts only presented frames that contain a new simulation step.

**Settings → Effects** controls backdrop detail, brightness, spark density, glow, trails, flash strength, motion and Liquid Glass. Native glass requires macOS 26 and a build with the macOS 26 SDK and Swift 6.2 or later. Earlier systems and Reduce Transparency use solid panels.

**Settings → Play & audio** has grid snapping, guides, health bars, auto-launch, tint, zoom sensitivity and three volume controls. Saves use an independent snapshot and serial background writes. Quitting waits for outstanding writes.

## Verification

```sh
./scripts/test-native.sh
build/VOIDWARD.app/Contents/MacOS/VOIDWARD --smoke-test
build/VOIDWARD.app/Contents/MacOS/VOIDWARD --benchmark
build/VOIDWARD.app/Contents/MacOS/VOIDWARD --window-benchmark --high
build/VOIDWARD.app/Contents/MacOS/VOIDWARD --window-benchmark
build/VOIDWARD.app/Contents/MacOS/VOIDWARD --window-benchmark --stress
/usr/bin/open -n -W -a "$PWD/build/VOIDWARD.app" \
  --stdout "$PWD/.build/voidward-120hz.log" --stderr "$PWD/.build/voidward-120hz.stderr" \
  --args --window-benchmark --saturation --sustained
```

The standalone Swift tests work with Command Line Tools alone. They cover build rules, refunds, tuning, all 40 research unlocks, the new weapons, abilities, old save migration, adaptive scale, PAIN wave one, defeat and automated Commander playthroughs of Campaign 70 and Endless 30. The Metal smoke test checks the gameplay icons and hover selection, then renders the same wave-45 scene at 1280 × 800 on every available tier and extra RT title and wave-70 4× MSAA frames when supported. It writes PNGs to `.build/` and prints offscreen GPU command times. These exclude the window, HUD, simulation and presentation. The benchmark runs 600 frames at 120 Hz on wave 90 at triple speed and measures simulation and encoding, GPU work and save caller times separately at 2760 × 1584. The window benchmark targets 120 Hz for nine measured seconds after warm-up on wave 90 with 48 platforms and frame statistics. It measures actual presentation intervals, including p95, p99 and frames over 12.5 ms. The stress option runs wave 150 at double speed with 64 platforms covering all 15 types. Saturation fills all 84 slots. With the sustained option, the benchmark repeats the late-wave formations at normal speed for 120 measured seconds after five seconds of warm-up, at fixed render resolution. The summary gives the presented FPS, fresh simulation FPS, fixed steps per second, peak active hostiles and frames shown without a new step. It uses Metal RT and MSAA where available. Add `--high` to test the default graphics setting. Benchmarks use temporary saves.

The sustained benchmark preserves the original fleet scale and 15-weapon mix at a fixed 3174 × 1822 for comparable timing runs. The window benchmark reports submission and GPU timing around presentation gaps over 12.5 ms and includes UTC timestamps for comparison with macOS logs. Submit slack is the time remaining before the display link’s CPU deadline when the app calls `present()`. The trace compares GPU completion and actual presentation against the predicted presentation time. Add `--benchmark-alpha-layer` to compare against the original battlefield layer configuration.

The sustained command launches the app through Launch Services, using the same macOS process attribution as a regular app launch. It writes the benchmark output and any startup errors to `.build/`.

Native code is in `Sources/VOIDWARD`, bundle metadata in `Mac`, and native tests in `tests/VOIDWARDTests`. The TypeScript tree, Playwright tests and earlier progress reports describe the web edition and are independent of the app.
