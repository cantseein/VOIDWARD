import { spawn } from 'node:child_process';
import { mkdir, writeFile } from 'node:fs/promises';
import { cpus, platform, totalmem } from 'node:os';
import { resolve } from 'node:path';
import { setTimeout as delay } from 'node:timers/promises';
import { chromium } from 'playwright';

const args = process.argv.slice(2);
function option(key, fallback) {
  const argument = args.find((item) => item.startsWith(`--${key}=`));
  return argument ? argument.slice(key.length + 3) : fallback;
}
const software = args.includes('--software');
const width = Number(option('width', '2560'));
const height = Number(option('height', '1440'));
const dpr = Number(option('dpr', '1'));
const seconds = Number(option('seconds', '18'));
const warmup = Number(option('warmup', '5'));
const preset = option('preset', 'High');
const resultPath = option('output', `test-results/benchmark-${preset.toLowerCase()}-${software ? 'software' : 'native'}.json`);
const port = Number(option('port', '4193'));
if (!['Low', 'Medium', 'High', 'Ultra'].includes(preset) || ![width, height, dpr, seconds, warmup, port].every(Number.isFinite)
    || width < 640 || height < 480 || dpr < 1 || dpr > 3 || seconds < 3 || warmup < 0 || port < 1024 || port > 65535) {
  throw new Error('Invalid benchmark arguments');
}

const url = `http://127.0.0.1:${port}`;
const server = spawn(process.execPath, [resolve('node_modules/vite/bin/vite.js'), '--host', '127.0.0.1', '--port', String(port), '--strictPort', '--bypass-lock'],
  { stdio: 'inherit', windowsHide: true });
let browser;

try {
  for (let attempt = 0; ; attempt++) {
    try { if ((await fetch(url)).ok) break; } catch { /* Wait for the local development server. */ }
    if (attempt === 50 || server.exitCode !== null) throw new Error('Local Vite server failed to start');
    await delay(150);
  }
  browser = await chromium.launch({ executablePath: process.env.VOIDWARD_BROWSER_PATH || undefined,
    args: software ? ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] : ['--enable-gpu'] });
  const page = await browser.newPage({ viewport: { width, height }, deviceScaleFactor: dpr });
  const warnings = [];
  page.on('pageerror', (error) => warnings.push(error.message));
  page.on('console', (event) => { if (event.type() === 'error' || event.type() === 'warning' && /VOIDWARD|WebGL/i.test(event.text())) warnings.push(event.text()); });
  await page.goto(`${url}/?testMode=1`);
  await page.waitForFunction(() => Boolean(window.__VOIDWARD_TEST__));
  await page.getByRole('button', { name: 'Settings' }).click();
  await page.getByLabel('Graphics preset').selectOption(preset);
  await page.getByLabel('Mute', { exact: true }).check();
  await page.getByRole('button', { name: 'Close dialog' }).click();
  const renderer = await page.evaluate(() => {
    const canvas = document.querySelector('#battlefield canvas');
    const gl = canvas?.getContext('webgl2');
    const debug = gl?.getExtension('WEBGL_debug_renderer_info');
    return { vendor: gl ? gl.getParameter(debug?.UNMASKED_VENDOR_WEBGL ?? gl.VENDOR) : null,
      renderer: gl ? gl.getParameter(debug?.UNMASKED_RENDERER_WEBGL ?? gl.RENDERER) : null,
      version: gl?.getParameter(gl.VERSION) ?? null, physicalWidth: canvas?.width, physicalHeight: canvas?.height };
  });
  const cdp = await page.context().newCDPSession(page);
  const heap = async () => {
    await cdp.send('HeapProfiler.collectGarbage');
    const stats = await cdp.send('Runtime.getHeapUsage');
    return Math.round(stats.usedSize / 1048576 * 100) / 100;
  };
  await page.evaluate((duration) => window.__VOIDWARD_TEST__.stress(duration), warmup + seconds);
  await delay(warmup * 1000);
  const heaps = [await heap()];
  const windows = [];
  for (let i = 0; i < 3; i++) {
    windows.push(await page.evaluate((duration) => new Promise((done) => {
      let first;
      let previous;
      const frames = [];
      const sim = [];
      const max = { entities: 0, projectiles: 0, drones: 0, singularities: 0 };
      function sample(now) {
        first ??= now;
        if (previous !== undefined) frames.push(now - previous);
        previous = now;
        const status = window.__VOIDWARD_TEST__.measure();
        sim.push(status.simMs);
        for (const key of Object.keys(max)) max[key] = Math.max(max[key], status[key]);
        if (now - first < duration) requestAnimationFrame(sample);
        else done({ frames, sim, max });
      }
      requestAnimationFrame(sample);
    }), seconds * 1000 / 3));
    heaps.push(await heap());
  }
  const allFrames = windows.flatMap((window) => window.frames);
  const allSim = windows.flatMap((window) => window.sim);
  const percentile = (values, p) => Number([...values].sort((a, b) => a - b)[Math.floor((values.length - 1) * p)].toFixed(2));
  const frameStats = (values) => ({ p50: percentile(values, 0.5), p95: percentile(values, 0.95) });
  const peakObjects = Object.fromEntries(Object.keys(windows[0].max).map((key) => [key, Math.max(...windows.map(({ max }) => max[key]))]));
  const data = { cpu: cpus()[0]?.model, logicalProcessors: cpus().length, ramGiB: Math.round(totalmem() / 1073741824), os: platform(),
    browser: browser.version(), renderer, softwareRequested: software, preset, viewport: { width, height, dpr }, warmup, seconds,
    samples: allFrames.length, frameMs: frameStats(allFrames), simulationMsPerFrame: frameStats(allSim), peakObjects,
    meanFps: Number((1000 * allFrames.length / allFrames.reduce((a, b) => a + b, 0)).toFixed(2)),
    postGcHeapMiB: heaps, heapChangeMiB: Number((heaps.at(-1) - heaps[0]).toFixed(2)),
    sampleWindows: windows.map((window) => ({ frames: window.frames.length, frameMs: frameStats(window.frames), peakObjects: window.max })), warnings };
  await mkdir(resolve(resultPath, '..'), { recursive: true });
  await writeFile(resultPath, `${JSON.stringify(data, null, 2)}\n`, 'utf8');
  console.log(JSON.stringify(data, null, 2));
  if (warnings.length || peakObjects.entities < 200 || peakObjects.drones === 0 || peakObjects.singularities === 0) process.exitCode = 1;
} finally {
  await browser?.close();
  server.kill();
}
