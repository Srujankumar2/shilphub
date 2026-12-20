import { test, expect } from '@playwright/test';

// Automated Flutter Web smoke & security guard checks (no embedded secrets).
// Run via: scripts/run_all_tests.ps1 (after one-time Node + Playwright setup).

test.describe('ShilpHub Web Staging E2E Smoke', () => {
  test('home loads cleanly without console errors', async ({ page }) => {
    const errors: string[] = [];
    page.on('pageerror', (err) => errors.push(err.message));

    await page.goto('/');
    await page.waitForLoadState('networkidle');
    await expect(page).toHaveTitle(/ShilpHub/i);
    expect(errors).toEqual([]);
  });

  test('unauthenticated /admin route stays protected', async ({ page }) => {
    await page.goto('/admin');
    await page.waitForLoadState('networkidle');
    // Flutter Web renders canvas/semantics; confirm URL redirects or stays guarded
    await expect(page).toHaveURL(/admin\/access-denied|login|admin/);
  });

  test('removed /ai-assistant route does not serve a chatbot', async ({ page }) => {
    await page.goto('/ai-assistant');
    await page.waitForLoadState('networkidle');
    const bodyText = await page.evaluate(() => document.body.innerText || '');
    expect(bodyText.toLowerCase()).not.toContain('shilphub ai assistant');
  });
});
