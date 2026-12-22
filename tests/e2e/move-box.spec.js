import { test, expect } from '@playwright/test';
import { Chess } from 'chess.js';

const START = new Chess().fen();
const fen = page => page.evaluate(() => window.__INTUITION__.fen);
const pieces = async page => (await fen(page)).split(' ')[0];

async function openLab(page) {
  await page.goto('./');
  await page.waitForFunction(() => window.__INTUITION__?.ready === true);
  await page.locator('#mode').selectOption('direct');
}
async function type(page, move) {
  await page.locator('#move-input').fill(move);
  await page.locator('#move-input').press('Enter');
}
async function loadFEN(page, position) {
  await page.locator('[data-tab="position"]').click();
  await page.locator('#fen-input').fill(position);
  await page.locator('#load-fen').click();
  await expect.poll(() => fen(page)).toBe(new Chess(position).fen());
  await page.locator('[data-tab="play"]').click();
}

test('typed moves play in one step, clear the box and keep the cursor in it', async ({ page }) => {
  await openLab(page);
  await page.locator('#move-input').click();
  await page.keyboard.type('e2e4');
  await page.keyboard.press('Enter');
  await expect(page.locator('#move-list .move-row').first()).toContainText('e4');
  await expect.poll(async () => (await fen(page)).split(' ')[5]).toBe('2');
  await expect(page.locator('#move-input')).toHaveValue('');
  await expect(page.locator('#move-input')).toBeFocused();
  // No click in between: the cursor is already in the box.
  await page.keyboard.type('A2-A3');
  await page.keyboard.press('Enter');
  await expect.poll(async () => (await fen(page)).split(' ')[5]).toBe('3');
  await expect(page.locator('#move-list .move-row').nth(1)).toContainText('a3');
  await expect(page.locator('#move-input')).toBeFocused();
  await page.screenshot({ path: 'test-results/move-box.png', fullPage: true });
});

test('illegal and unreadable moves explain themselves and change nothing', async ({ page }) => {
  await openLab(page);
  await type(page, 'e2e5');
  await expect(page.locator('#toast')).toHaveText('e2e5 isn’t a legal move here.');
  await expect(page.locator('#toast')).toHaveAttribute('data-error', 'true');
  await expect(page.locator('#move-input')).toHaveValue('e2e5');
  await expect(page.locator('#move-input')).toBeFocused();
  await type(page, 'e2e4q');
  await expect(page.locator('#toast')).toHaveText('e2e4q isn’t a legal move here.');
  await type(page, 'hello');
  await expect(page.locator('#toast')).toContainText('Type the two squares, like e2e4');
  await type(page, '');
  expect(await fen(page)).toBe(START);
  // A good move afterwards also takes the old error away.
  await type(page, 'e2e4');
  await expect(page.locator('#toast')).toBeHidden();
  await expect(page.locator('#move-list')).toContainText('e4');
});

test('a typed move waits in the box when it is not the player’s turn', async ({ page }) => {
  await openLab(page);
  const blackToMove = 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1';
  await loadFEN(page, blackToMove);
  const before = await fen(page);
  for (const move of ['e7e5', 'd2d4']) {
    await type(page, move);
    await expect(page.locator('#move-input')).toHaveValue(move);
    expect(await fen(page)).toBe(before);
  }
  await expect(page.locator('#move-list .move-row')).toHaveCount(0);
});

test('typed promotions take the letter, or ask when it is missing', async ({ page }) => {
  await openLab(page);
  await loadFEN(page, '7k/P7/8/8/8/8/8/7K w - - 0 1');
  await type(page, 'a7a8n');
  await expect.poll(() => pieces(page)).toBe('N6k/8/8/8/8/8/8/7K');
  await loadFEN(page, '7k/P7/8/8/8/8/8/7K w - - 0 1');
  await type(page, 'a7a8');
  const dialog = page.locator('dialog.promotion-dialog');
  await expect(dialog).toBeVisible();
  await dialog.locator('button[data-piece="cancel"]').click();
  expect(await pieces(page)).toBe('7k/P7/8/8/8/8/8/7K');
  await expect(page.locator('#move-input')).toHaveValue('a7a8');
  await expect(page.locator('#move-input')).toBeFocused();
  await page.keyboard.press('Enter');
  await dialog.locator('button[data-piece="b"]').click();
  await expect.poll(() => pieces(page)).toBe('B6k/8/8/8/8/8/8/7K');
  await expect(page.locator('#move-input')).toHaveValue('');
  await expect(page.locator('#move-input')).toBeFocused();
});
