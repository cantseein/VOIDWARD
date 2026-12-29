import { expect, test } from '@playwright/test';

test('build, upgrade, sell and clear the opening waves through normal controls', async ({ page }) => {
  const errors: string[] = [];
  page.on('pageerror', (error) => errors.push(error.message));
  page.on('console', (message) => { if (message.type() === 'error') errors.push(message.text()); });
  await page.setViewportSize({ width: 1280, height: 720 });
  await page.goto('/');
  await page.getByRole('button', { name: /New Campaign/ }).click();
  await page.getByRole('button', { name: 'Launch operation' }).click();
  await page.getByRole('button', { name: 'Skip training' }).click();
  await expect(page.getByRole('button', { name: /Call wave/i })).toBeVisible();
  await page.getByRole('button', { name: 'Pause', exact: true }).click();
  const place = async (kind: string, x: number, y: number): Promise<void> => {
    await page.getByRole('button', { name: new RegExp(kind) }).click();
    await page.mouse.click(1280 * 0.54 + x * 720 / 930, 720 * 0.48 + y * 720 / 930);
    await expect(page.getByRole('heading', { name: kind })).toBeVisible();
  };
  await place('Pulse Cannon', 70, -240);
  await page.getByRole('button', { name: /Upgrade ·/ }).click();
  await expect(page.getByText('PLATFORM / LEVEL 2')).toBeVisible();
  await page.getByRole('button', { name: /Sell ·/ }).click();
  await expect(page.getByRole('heading', { name: 'Pulse Cannon' })).toHaveCount(0);
  await place('Railgun', 55, -142);
  await place('Pulse Cannon', 95, -218);
  await place('Pulse Cannon', -96, 110);
  await page.getByRole('button', { name: '4×' }).click();
  for (let wave = 1; wave <= 3; wave++) {
    await expect(page.getByText(`WAVE 0${wave}`, { exact: true })).toBeVisible();
    await page.getByRole('button', { name: /Call wave/i }).click();
    if (wave < 3) await expect(page.getByText(`WAVE 0${wave + 1}`, { exact: true })).toBeVisible({ timeout: 20_000 });
    if (wave === 1) await place('Railgun', 90, 125);
    if (wave === 2) await place('Railgun', -135, -34);
  }
  await expect(page.getByText('WAVE 04', { exact: true })).toBeVisible({ timeout: 20_000 });
  await page.getByRole('button', { name: 'Research', exact: true }).click();
  await page.getByRole('button', { name: /Phase Rifling/ }).click();
  await expect(page.getByRole('button', { name: /Phase Rifling.*INSTALLED/ })).toBeDisabled();
  await page.getByRole('button', { name: 'Close dialog' }).click();
  await page.getByRole('button', { name: 'EMP Burst' }).click();
  await page.mouse.click(760, 340);
  await expect(page.getByRole('button', { name: 'EMP Burst' })).toBeDisabled();
  await page.reload();
  await page.getByRole('button', { name: /Continue Campaign/ }).click();
  await expect(page.getByText('WAVE 04', { exact: true })).toBeVisible();
  await expect(page.getByRole('button', { name: 'EMP Burst' })).toBeDisabled();
  expect(errors).toEqual([]);
});

test('navigates the archive, statistics, settings, and seeded Endless launch', async ({ page }) => {
  await page.goto('/');
  await page.getByRole('button', { name: 'Codex & Archive' }).click();
  await page.getByRole('button', { name: 'Lore' }).click();
  await expect(page.getByText('First Contact', { exact: true })).toBeVisible();
  await page.getByRole('button', { name: 'Close dialog' }).click();
  await page.getByRole('button', { name: 'Statistics & Achievements' }).click();
  await expect(page.getByText('Endless records')).toBeVisible();
  await page.getByRole('button', { name: 'Close dialog' }).click();
  await page.getByRole('button', { name: 'Settings' }).click();
  await page.getByLabel('Graphics preset').selectOption('Low');
  await page.getByLabel('High-contrast indicators').check();
  await page.getByRole('button', { name: 'Close dialog' }).click();
  await page.getByRole('button', { name: /Endless Survival/ }).click();
  await expect(page.getByRole('button', { name: /Nightmare/ })).toBeDisabled();
  await page.getByLabel('Seed (optional)').fill('42');
  await page.getByRole('button', { name: 'Launch operation' }).click();
  await expect(page.getByRole('heading', { name: 'Survival wave 1' })).toBeVisible();
  await expect(page.getByRole('button', { name: /Singularity Cannon/ })).toBeEnabled();
  await expect(page.locator('html')).toHaveClass(/contrast/);
});
