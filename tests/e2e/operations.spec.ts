import { expect, test } from '@playwright/test';
import type { Page } from '@playwright/test';
import type { VoidwardTest } from '../../src/testing/hooks';

async function attach(page: Page, path: string): Promise<void> {
  await page.screenshot({ path, animations: 'disabled', scale: 'css' });
}

for (const [width, height] of [[1280, 720], [1920, 1080], [2560, 1440], [3840, 2160]] as const) {
  test(`keeps menu and HUD controls reachable at ${width}×${height}`, async ({ page }, info) => {
    await page.setViewportSize({ width, height });
    await page.goto('/');
    await expect(page.getByRole('heading', { name: 'VOIDWARD' })).toBeVisible();
    expect(await page.evaluate(() => '__VOIDWARD_TEST__' in window)).toBe(false);
    await attach(page, info.outputPath('menu.png'));
    await page.getByRole('button', { name: /New Campaign/ }).click();
    await page.getByRole('button', { name: 'Launch operation' }).click();
    await page.getByRole('button', { name: 'Skip training' }).click();
    await page.getByRole('button', { name: 'Pause', exact: true }).click();
    await page.getByRole('button', { name: /Pulse Cannon/ }).click();
    await page.mouse.click(width * 0.54 + 80 * Math.min(width / 1200, height / 930), height * 0.48 - 140 * Math.min(width / 1200, height / 930));
    await expect(page.getByRole('heading', { name: 'Pulse Cannon' })).toBeVisible();
    await page.getByRole('button', { name: /Upgrade ·/ }).click();
    await expect(page.getByRole('button', { name: /Overclocked Repeater/ })).toBeVisible();
    const defects = await page.evaluate(() => {
      const problems: string[] = [];
      for (const button of document.querySelectorAll<HTMLButtonElement>('#page-content button')) {
        const rect = button.getBoundingClientRect();
        if (!rect.width || !rect.height) continue;
        const name = button.getAttribute('aria-label') || button.textContent?.trim() || '';
        if (rect.left < 0 || rect.top < 0 || rect.bottom > innerHeight || rect.right > innerWidth) problems.push(`Clipped ${name}`);
        if (!button.disabled && !button.contains(document.elementFromPoint(rect.left + rect.width / 2, rect.top + rect.height / 2))) problems.push(`Blocked ${name}`);
      }
      return problems;
    });
    expect(defects).toEqual([]);
    await attach(page, info.outputPath('hud.png'));
  });
}

test('aims at individual capital modules and exercises both end-state flows with dev hooks', async ({ page }) => {
  const errors: string[] = [];
  page.on('pageerror', (error) => errors.push(error.message));
  page.on('console', (message) => { if (message.type() === 'error') errors.push(message.text()); });
  await page.goto('/?testMode=1');
  await page.waitForFunction(() => Boolean(window.__VOIDWARD_TEST__));
  await page.evaluate(() => {
    window.__VOIDWARD_TEST__?.jump(20);
    window.__VOIDWARD_TEST__?.grant(0, 0, 0, 6000);
  });
  await page.getByRole('button', { name: /Call wave/ }).click();
  await expect(page.getByText('CAPITAL SIGNATURE ACQUIRED')).toBeVisible({ timeout: 14000 });
  await page.getByRole('button', { name: '2×' }).click();
  const getClickableModule = (): ReturnType<VoidwardTest['inspect']>['contacts'][number] | undefined => {
    const contacts = window.__VOIDWARD_TEST__?.inspect().contacts ?? [];
    return contacts.find(({ module, screen }) => Boolean(module) && screen.y > 153 && screen.y < innerHeight - 175
      && screen.x > 250 && screen.x < innerWidth - 260 && Boolean(document.elementFromPoint(screen.x, screen.y)?.closest('#battlefield')));
  };
  await page.waitForFunction(getClickableModule, undefined, { timeout: 16000 });
  await page.getByRole('button', { name: 'Pause', exact: true }).click();
  const module = await page.evaluate(getClickableModule);
  expect(module).toBeTruthy();
  if (!module) throw new Error('Module left clickable range');
  await page.mouse.click(module.screen.x, module.screen.y);
  await expect(page.getByText(/FOCUS:/)).toBeVisible();
  expect(await page.evaluate(() => window.__VOIDWARD_TEST__?.inspect().focus)).toBe(module.id);
  await page.mouse.click(module.screen.x, module.screen.y, { button: 'right' });
  await expect(page.getByText(/FOCUS:/)).toHaveCount(0);
  await page.evaluate(() => window.__VOIDWARD_TEST__?.finish('defeat'));
  await expect(page.getByRole('heading', { name: 'Station lost' })).toBeVisible({ timeout: 8000 });
  await page.getByRole('button', { name: 'Return to main menu' }).click();
  await page.evaluate(() => window.__VOIDWARD_TEST__?.jump(50));
  await page.evaluate(() => window.__VOIDWARD_TEST__?.finish('victory'));
  await expect(page.getByRole('heading', { name: 'Signal secured' })).toBeVisible({ timeout: 8000 });
  await expect(page.getByLabel('Damage breakdown')).toBeVisible();
  expect(errors).toEqual([]);
});
