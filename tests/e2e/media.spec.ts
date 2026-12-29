import { expect, test } from '@playwright/test';

test('switches all graphics presets and runs active local shockwave shaders without warnings', async ({ page }) => {
  const errors: string[] = [];
  page.on('pageerror', (error) => errors.push(error.message));
  page.on('console', (message) => {
    if (message.type() === 'error' || message.type() === 'warning' && /shader|rendering stopped/i.test(message.text())) errors.push(message.text());
  });
  await page.goto('/');
  await page.getByRole('button', { name: 'Settings' }).click();
  for (const preset of ['Low', 'Medium', 'High', 'Ultra']) {
    const select = page.getByLabel('Graphics preset');
    await select.selectOption(preset);
    await expect(select).toHaveValue(preset);
    await expect(page.locator('#battlefield canvas')).toBeVisible();
  }
  await page.getByRole('button', { name: 'Close dialog' }).click();
  await page.getByRole('button', { name: /New Campaign/ }).click();
  await page.getByRole('button', { name: 'Launch operation' }).click();
  await page.getByRole('button', { name: 'EMP Burst' }).click();
  const { width, height } = page.viewportSize() ?? { width: 1280, height: 720 };
  await page.mouse.click(width * 0.54 + 65, height * 0.48);
  await expect(page.getByRole('button', { name: 'EMP Burst' })).toBeDisabled();
  await page.evaluate(() => new Promise<void>((resolve) => requestAnimationFrame(() => requestAnimationFrame(() => resolve()))));
  expect(errors).toEqual([]);
});

test('renders a saturated procedural mix offline below digital full scale', async ({ page }) => {
  await page.goto('/');
  const result = await page.evaluate(async ([audioPath, settingsPath]) => {
    const { VoidAudio } = await import(audioPath);
    const { DEFAULT_SETTINGS } = await import(settingsPath);
    const ctx = new OfflineAudioContext(1, 96000, 48000);
    const audio = new VoidAudio(ctx);
    audio.configure({ ...DEFAULT_SETTINGS, master: 1, music: 1, sfx: 1 });
    audio.startMusic();
    audio.update(1);
    for (let i = 0; i < 24; i++) {
      const time = 0.08 + i * 0.045;
      audio.play([{ kind: 'beam', tower: 'rail', x: 0, y: 0, color: 0x65e6ed },
        { kind: 'blast', x: 0, y: 0, color: 0xffb86b, size: 170 },
        { kind: 'impact', x: 0, y: 0, color: 0xff596d },
        { kind: 'singularity', x: 0, y: 0, color: 0xbb92ff }], time);
    }
    const audioBuffer = await ctx.startRendering();
    let peak = 0;
    let valid = true;
    for (const sample of audioBuffer.getChannelData(0)) { valid &&= Number.isFinite(sample); peak = Math.max(peak, Math.abs(sample)); }
    return { peak, valid };
  }, ['/src/audio/engine.ts', '/src/persistence/storage.ts'] as const);
  expect(result.valid).toBe(true);
  expect(result.peak).toBeGreaterThan(0.04);
  expect(result.peak).toBeLessThan(0.95);
  test.info().annotations.push({ type: 'audio peak', description: result.peak.toFixed(4) });
  console.log(`Offline stress mix peak ${result.peak.toFixed(4)} FS`);
});
