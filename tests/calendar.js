// Run with the Playwright module used by tests/nocookie.js.
const { chromium } = require(process.env.WELITE_PLAYWRIGHT || 'playwright');
const assert = require('node:assert/strict');
const path = require('node:path');
const asset = name => path.join(__dirname, '../public/static', name);

(async () => {
  const browser = await chromium.launch();
  try {
    const page = await browser.newPage();
    page.setDefaultTimeout(4000);
    page.on('pageerror', e => { throw e; });
    await page.setContent(`<div class="calendar-view"><div id="calendar-view"></div></div>
      <div class="js-calendar-mode-view"><button class="js-calendar-mode-range" data-range="month">Month</button>
      <button class="js-calendar-mode-range" data-range="week">Week</button>
      <button class="js-calendar-mode-range" data-range="year">Year</button>
      <h2 class="calendar-mode-title"></h2><div class="calendar-mode-grid"></div></div>`);
    await page.addStyleTag({ path: asset('wekan.css') });
    await page.addScriptTag({ path: asset('vendor/fullcal.js') });
    await page.evaluate(() => {
      window.compilers = {};
      window.up = { compiler: (selector, fn) => { compilers[selector] = fn; }, on() {} };
    });
    await page.addScriptTag({ path: asset('weddy.js') });
    await page.evaluate(() => {
      const board = document.querySelector('#calendar-view');
      board.dataset.events = JSON.stringify([{ title: 'Release', start: '2028-02-29' }]);
      compilers['#calendar-view, #multiboard-calendar-view'](board);
      const mode = document.querySelector('.js-calendar-mode-view');
      mode.dataset.cards = JSON.stringify([{ title: 'Due', dueAt: new Date().toISOString() }]);
      compilers['.js-calendar-mode-view'](mode);
    });
    await page.evaluate(() => document.querySelector('#calendar-view')._wekanCalendar.gotoDate('2028-02-01'));
    await page.click('.fc-calendarYear-button');
    const days = page.locator('#calendar-view [data-day]');
    assert.equal(await days.count(), 366);
    await page.click('.fc-next-button');
    assert.equal(await days.count(), 365);
    await page.click('.fc-prev-button');
    await page.click('[data-day="2028-02-29"] span');
    assert.equal(await page.locator('.fc-timeGridDay-view .fc-event').count(), 1);
    await page.click('[data-range="year"]');
    assert.equal(await page.locator('.calendar-mode-grid tbody tr').count(), 12);
    await page.click('.calendar-mode-grid [aria-current] span');
    assert.equal(await page.locator('.calendar-mode-day').count(), 7);
    console.log('Calendar and Calendar Mode year navigation passed');
  } finally { await browser.close(); }
})();
