const assert = require('node:assert/strict');
const { withCookieFreeChromium } = require('./nocookie');

withCookieFreeChromium(async (page, context) => {
  await page.goto(`${process.argv[2]}/board?id=protected&cols=1&sessionId=${process.argv[3]}`);
  const exportButtons = page.locator('form[action^="/board/export?"] input[type="submit"]');
  assert.equal(await exportButtons.count(), 2);
  for (const button of await exportButtons.all()) {
    const [download] = await Promise.all([page.waitForEvent('download'), button.click()]);
    assert.equal(await download.failure(), null);
    const chunks = [];
    for await (const chunk of await download.createReadStream()) chunks.push(chunk);
    const payload = JSON.parse(Buffer.concat(chunks).toString('utf8'));
    assert.equal(payload._format, 'wekan-board-1.0.0');
    assert(payload.cards.some(card => card._id === 'card'));
  }
  console.log('PASS: Chromium downloads both board JSON modes with JavaScript and first-party cookies disabled');
  assert.equal(await page.locator('td[data-list=todo]').getByText('Card <test>').count(), 1);
  await page.locator('input[name=sel_card][value=card]').check();
  await page.locator('.board-viewport input[name=move_right]').click();
  await page.locator('.board-viewport input[name=move_right]').click();
  assert.equal(await page.getByText('X 2 Y 1', { exact: false }).count(), 1);
  assert.equal(await page.locator('td[data-list=doing]').getByText('Card <test>').count(), 1);
  assert.equal(await page.locator('td[data-list=todo]').getByText('Card <test>').count(), 0);
  const minimap = page.locator('table[data-board-map]');
  const activeCell = minimap.locator('td[bgcolor="#ffff66"]');
  assert.equal(await activeCell.count(), 1);
  assert.equal(await activeCell.evaluate(cell => getComputedStyle(cell).backgroundColor), 'rgb(255, 255, 102)');
  assert.equal(await minimap.locator('button[name=view_map][value="1:1"]').count(), 1);
  await minimap.locator('button[name=view_map]').first().click();
  assert.equal(await page.locator('td[data-list=todo]').count(), 1);
  assert.equal(await page.locator('td[data-list=doing]').count(), 0);
  for (const width of [320, 768, 1920]) {
    await page.setViewportSize({ width, height: 800 });
    assert(await page.evaluate(() => document.body.scrollWidth <= window.innerWidth));
  }
  await page.locator('form[action*="view=all"] input[type=submit]').click();
  assert.equal(await page.locator('td[data-list=todo]').count(), 1);
  assert.equal(await page.locator('td[data-list=doing]').count(), 1);
  const lists = `${process.argv[2]}/api/boards/protected/lists`;
  const deleted = await context.request.delete(`${lists}/doing`, {
    headers: { Authorization: `Bearer ${process.argv[3]}`, 'User-Agent': 'Welite-test' },
  });
  assert.equal(deleted.status(), 200, await deleted.text());
  await page.reload();
  assert.equal(await page.locator('td[data-list=doing]').count(), 0);
  const restore = page.locator('form[action="/board/restore-list"]')
    .filter({ has: page.locator('input[name=listId][value=doing]') });
  await restore.locator('input[type=submit]').click();
  await page.locator('form[action*="view=all"] input[type=submit]').click();
  assert.equal(await page.locator('td[data-list=doing]').getByText('Card <test>').count(), 1);
  assert.equal(await restore.count(), 0);
  console.log('PASS: Chromium restores a deleted list and its cards with JavaScript and cookies disabled');
  assert.equal((await context.cookies()).length, 0);
  console.log('PASS: Chromium card movement, minimap and viewport navigation with JavaScript and cookies disabled');
}, { userAgent: 'Welite-test' }).catch(error => { console.error(error); process.exitCode = 1; });
