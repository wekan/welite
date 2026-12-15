const assert = require('node:assert/strict');
const http = require('node:http');
const playwright = require(process.env.WELITE_WKDIR_PLAYWRIGHT);
const engine = process.env.WELITE_WKDIR_BROWSER || 'webkit';
const dimensions = /^(\d+)x(\d+)$/.exec(process.env.WELITE_WKDIR_VIEWPORT || '320x480');
assert.ok(dimensions, 'Viewport must be WIDTHxHEIGHT');
const viewport = { width: Number(dimensions[1]), height: Number(dimensions[2]) };
assert.ok(viewport.width > 0 && viewport.height > 0, 'Viewport dimensions must be positive');
assert.ok(['webkit', 'chromium', 'firefox'].includes(engine), 'Unknown browser: ' + engine);

async function check() {
  const upstream = new URL(process.argv[2]);
  const proxy = http.createServer((request, response) => {
    // Match the fixture's admin host and session user agent without forwarding cookies.
    const target = new URL(request.url, upstream);
    const host = target.pathname === '/sign-up' ? 'localhost' : 'admin';
    const headers = { host, 'user-agent': 'Welite-test' };
    for (const name of ['content-type', 'content-length']) {
      if (request.headers[name]) headers[name] = request.headers[name];
    }
    const upstreamRequest = http.request(target, {
      method: request.method, headers,
    }, result => {
      const headers = { ...result.headers };
      delete headers['set-cookie'];
      response.writeHead(result.statusCode, headers);
      result.pipe(response);
    }).on('error', () => {
      response.writeHead(502);
      response.end();
    });
    request.pipe(upstreamRequest);
  });
  await new Promise(resolve => proxy.listen(0, '127.0.0.1', resolve));
  try {
    const browser = await playwright[engine].launch();
    try {
      const context = await browser.newContext({
        javaScriptEnabled: false,
        viewport,
      });
      const page = await context.newPage();
      const start = new URL(upstream);
      start.port = proxy.address().port;
      for (const route of ['/sign-in', '/sign-up']) {
        await page.goto(new URL(route + '?ui=html4&lang=ar', start).href);
        const authPicker = page.locator('form[action="' + route + '"]').filter({ has: page.locator('select[name="lang"]') });
        const languageSelect = authPicker.locator('select');
        assert.equal(await languageSelect.inputValue(), 'ar');
        const authBounds = await languageSelect.boundingBox();
        assert.ok(authBounds && authBounds.x >= 0 && authBounds.width > 0 && authBounds.x + authBounds.width <= viewport.width);
        await languageSelect.selectOption('fi');
        await Promise.all([
          page.waitForNavigation(),
          authPicker.locator('input[type="submit"]').click(),
        ]);
        assert.equal(await page.locator('html').getAttribute('lang'), 'fi');
        assert.equal(await languageSelect.inputValue(), 'fi');
      }
      await page.goto(start.href);
      const overviewPicker = page.locator('form[action="/wekan"] select[name="lang"]');
      assert.equal(await overviewPicker.inputValue(), 'ar');
      const overviewAlignments = () => page.locator('table').first().locator('th[scope="col"]')
        .evaluateAll(cells => cells.map(cell => getComputedStyle(cell).textAlign.replace(/^-webkit-/, '')));
      assert.deepEqual(await overviewAlignments(), Array(9).fill('right'));
      const pickerBounds = await overviewPicker.boundingBox();
      assert.ok(pickerBounds && pickerBounds.width > 0 && pickerBounds.x >= 0 &&
        pickerBounds.x + pickerBounds.width <= viewport.width, JSON.stringify(pickerBounds));
      assert.equal(await overviewPicker.locator('option[value="en"]').getAttribute('lang'), 'en');
      assert.equal(await overviewPicker.locator('option[value="ar"]').getAttribute('lang'), 'ar');
      assert.equal(await overviewPicker.locator('option[value="ar"]').getAttribute('dir'), 'rtl');
      await overviewPicker.selectOption('en');
      await overviewPicker.focus();
      await page.keyboard.press(engine === 'webkit' && process.platform === 'darwin' ? 'Alt+Tab' : 'Tab');
      const applyLanguage = page.locator('form[action="/wekan"]:has(select[name="lang"]) input[type="submit"]');
      assert.equal(await applyLanguage.evaluate(button => button === document.activeElement), true);
      await Promise.all([
        page.waitForNavigation(),
        page.keyboard.press('Enter'),
      ]);
      assert.equal(await page.locator('html').getAttribute('lang'), 'en');

      assert.deepEqual(await overviewAlignments(), Array(9).fill('left'));
      await page.locator('a[href*="archive=Varmuuskopio"]').click();
      assert.equal(new URL(page.url()).searchParams.get('grain'), 'Varmuuskopio + sää.zip');
      const indexPicker = page.locator('form[action="/wekan/boards"] select[name="lang"]');
      assert.equal(await indexPicker.inputValue(), 'en');
      const indexAlignments = () => page.locator('th[scope="col"]').evaluateAll(cells =>
        cells.map(cell => getComputedStyle(cell).textAlign.replace(/^-webkit-/, '')));
      assert.deepEqual(await indexAlignments(), Array(6).fill('left'));
      await indexPicker.selectOption('ar');
      await Promise.all([
        page.waitForNavigation(),
        page.locator('form[action="/wekan/boards"] input[type="submit"]').click(),
      ]);
      assert.equal(await page.locator('html').getAttribute('lang'), 'ar');
      assert.equal(new URL(page.url()).searchParams.get('grain'), 'Varmuuskopio + sää.zip');

      assert.deepEqual(await indexAlignments(), Array(6).fill('right'));
      await page.locator('a[href*="/wekan/board?"][href*="board=b1"]').first().click();
      const boardPicker = page.locator('form[action="/wekan/board"] select[name="lang"]');
      assert.equal(await boardPicker.inputValue(), 'ar');
      const headings = page.locator('.wekan-kanban th[scope="col"]');
      const headingAlignments = () => headings.evaluateAll(cells => cells.map(cell =>
        getComputedStyle(cell).textAlign.replace(/^-webkit-/, '')));
      const arabicAlignments = await headingAlignments();
      assert.ok(arabicAlignments.length >= 2);
      assert.deepEqual(arabicAlignments, arabicAlignments.map(() => 'right'));
      await boardPicker.selectOption('en');
      await Promise.all([
        page.waitForNavigation(),
        page.locator('form[action="/wekan/board"] input[type="submit"]').click(),
      ]);
      assert.equal(await page.locator('html').getAttribute('lang'), 'en');
      assert.equal(new URL(page.url()).searchParams.get('board'), 'b1');
      assert.deepEqual(await headingAlignments(), arabicAlignments.map(() => 'left'));
      await page.locator('a[href*="/wekan/card?"][href*="card=c1"]').first().click();
      const cardPicker = page.locator('form[action="/wekan/card"] select[name="lang"]');
      assert.equal(await cardPicker.inputValue(), 'en');
      const attachmentAlignments = () => page.locator('th[scope="col"]').evaluateAll(cells =>
        cells.map(cell => getComputedStyle(cell).textAlign.replace(/^-webkit-/, '')));
      assert.deepEqual(await attachmentAlignments(), Array(4).fill('left'));
      await cardPicker.selectOption('ar');
      await Promise.all([
        page.waitForNavigation(),
        page.locator('form[action="/wekan/card"] input[type="submit"]').click(),
      ]);
      assert.equal(await page.locator('html').getAttribute('lang'), 'ar');
      assert.equal(new URL(page.url()).searchParams.get('card'), 'c1');
      assert.deepEqual(await attachmentAlignments(), Array(4).fill('right'));

      await page.locator('a[href*="file=a1"][href*="view=1"]').first().click();
      assert.equal(await page.locator('html').getAttribute('lang'), 'ar');
      assert.match(await page.locator('pre').first().textContent(), /Garden notes/);
      const href = await page.locator('a[href*="file=a1"]:not([href*="view=1"])').first().getAttribute('href');
      const download = await context.request.get(new URL(href, page.url()).href);
      assert.equal(download.status(), 200);
      assert.equal(await download.text(), 'Garden notes\nline two & <tags>\n');
      await page.locator('a[href*="/wekan/card?"][href*="card=c1"]').first().click();
      const imageResponse = page.waitForResponse(response =>
        response.url().includes('file=a2') && response.url().includes('preview=1'));
      await page.locator('a[href*="file=a2"][href*="view=1"]').first().click();
      const image = await imageResponse;
      assert.equal(image.status(), 200);
      assert.equal(image.headers()['content-type'], 'image/png');
      assert.deepEqual((await image.body()).subarray(0, 8), Buffer.from('89504e470d0a1a0a', 'hex'));
      const preview = page.locator('img[src*="file=a2"][src*="preview=1"]');
      await preview.waitFor({ state: 'visible' });
      const bounds = await preview.boundingBox();
      assert.ok(bounds && bounds.width > 0 && bounds.height > 0);
      assert.ok(bounds.x >= 0 && bounds.x + bounds.width <= viewport.width, JSON.stringify(bounds));
      const picker = page.locator('form[action="/wekan/file"]').filter({ has: page.locator('select[name="lang"]') });
      assert.equal(await picker.locator('select').inputValue(), 'ar');
      await picker.locator('select').selectOption('en');
      const [localized] = await Promise.all([
        page.waitForNavigation(),
        picker.locator('input[type="submit"]').click(),
      ]);
      assert.equal(localized.status(), 200);
      assert.equal(localized.headers()['content-language'], 'en');
      const english = new URL(page.url());
      assert.equal(await page.locator('html').getAttribute('lang'), 'en');
      assert.equal(new URL(page.url()).searchParams.get('grain'), 'Varmuuskopio + sää.zip');
      assert.equal(await page.locator('th[scope="row"][align="right"]').count(), 0);
      assert.ok(await page.locator('th[scope="row"][align="left"]').count() > 0);


      const wideImage = new URL(english);
      wideImage.searchParams.set('grain', 'grain-wide-image.zip');
      const wideResponse = page.waitForResponse(response =>
        response.url().includes('grain-wide-image.zip') && response.url().includes('preview=1'));
      assert.equal((await page.goto(wideImage.href)).status(), 200);
      const widePreview = page.locator('img[src*="file=a2"][src*="preview=1"]');
      await widePreview.waitFor({ state: 'visible' });
      const wideDimensions = await widePreview.evaluate(image => {
        const bounds = image.getBoundingClientRect();
        return {
          originalWidth: image.naturalWidth,
          originalHeight: image.naturalHeight,
          width: bounds.width,
          height: bounds.height,
          left: bounds.left,
          right: bounds.right,
        };
      });
      const { originalWidth, originalHeight, width, height, left, right } = wideDimensions;
      assert.equal(originalWidth, 1024);
      assert.equal(originalHeight, 8);
      assert.ok(width > 0 && left >= 0 && right <= viewport.width, JSON.stringify(wideDimensions));
      assert.ok(Math.abs(height - width * originalHeight / originalWidth) < 0.1, JSON.stringify(wideDimensions));
      const originalPNG = await (await wideResponse).body();
      const wideDownloadLink = page.locator('a[href*="file=a2"]:not([href*="preview=1"])');
      const original = await context.request.get(new URL(await wideDownloadLink.getAttribute('href'), page.url()).href);
      assert.equal(original.status(), 200);
      assert.ok(original.headers()['content-disposition'].startsWith('attachment'));
      assert.deepEqual(await original.body(), originalPNG);


      const longText = new URL(english);
      longText.searchParams.set('grain', 'grain-text-65536.zip');
      longText.searchParams.set('file', 'a1');
      for (const language of ['en', 'ar']) {
        longText.searchParams.set('lang', language);
        assert.equal((await page.goto(longText.href)).status(), 200);
        const textPreview = page.locator('pre').first();
        assert.match(await textPreview.textContent(), /^Preview boundary /);
        const textBounds = await textPreview.boundingBox();
        assert.ok(textBounds && textBounds.x >= 0 && textBounds.x + textBounds.width <= viewport.width);
        const dimensions = await textPreview.evaluate(preview => ({
          visible: preview.clientWidth,
          content: preview.scrollWidth,
        }));
        assert.ok(dimensions.visible > 0 && dimensions.content <= dimensions.visible, JSON.stringify(dimensions));
        assert.equal(await page.locator('html').getAttribute('lang'), language);
      }
      const avatars = new URL(english);
      avatars.pathname = '/wekan/avatars';
      for (const key of ['board', 'card', 'file', 'view']) avatars.searchParams.delete(key);
      assert.equal((await page.goto(avatars.href)).status(), 200);
      const avatarPicker = page.locator('form[action="/wekan/avatars"]').filter({ has: page.locator('select[name="lang"]') });
      await avatarPicker.locator('select').selectOption('ar');
      await Promise.all([
        page.waitForNavigation(),
        avatarPicker.locator('input[type="submit"]').click(),
      ]);
      assert.equal(await page.locator('html').getAttribute('lang'), 'ar');
      assert.equal(new URL(page.url()).searchParams.get('grain'), 'Varmuuskopio + sää.zip');
      const avatarLink = await page.locator('a[href*="avatar=a2"]').getAttribute('href');
      const avatar = await context.request.get(new URL(avatarLink, page.url()).href);
      assert.equal(avatar.status(), 200);
      assert.deepEqual((await avatar.body()).subarray(0, 8), Buffer.from('89504e470d0a1a0a', 'hex'));

      const missingAvatarURL = new URL(avatarLink, page.url());
      missingAvatarURL.searchParams.set('avatar', 'a1');
      missingAvatarURL.searchParams.set('lang', 'ar');
      assert.equal((await page.goto(missingAvatarURL.href)).status(), 404);
      const missingAvatarPicker = page.locator('form[action="/wekan/avatars"]');
      await missingAvatarPicker.locator('select[name="lang"]').selectOption('en');
      const [missingAvatarResponse] = await Promise.all([
        page.waitForNavigation(),
        missingAvatarPicker.locator('input[type="submit"]').click(),
      ]);
      assert.equal(missingAvatarResponse.status(), 404);
      const missingAvatarQuery = new URL(page.url()).searchParams;
      assert.equal(missingAvatarQuery.get('avatar'), 'a1');
      assert.equal(missingAvatarQuery.get('grain'), missingAvatarURL.searchParams.get('grain'));
      assert.equal(await page.locator('html').getAttribute('lang'), 'en');

      await page.goto(start.href);
      await page.locator('a[href*="archive=Example"][href*="board.zip"]').first().click();
      const arabicExport = await headingAlignments();
      assert.equal(arabicExport.length, 3);
      assert.deepEqual(arabicExport, ['right', 'right', 'right']);
      const exportBoardURL = new URL(page.url());
      exportBoardURL.searchParams.set('lang', 'en');
      await page.goto(exportBoardURL.href);
      assert.deepEqual(await headingAlignments(), ['left', 'left', 'left']);
      exportBoardURL.searchParams.set('lang', 'ar');
      await page.goto(exportBoardURL.href);
      await page.locator('a[href*="card=export-card"]').first().click();
      const exportPicker = page.locator('form[action="/wekan/archive"]').filter({ has: page.locator('select[name="lang"]') });
      await exportPicker.locator('select').selectOption('en');
      await Promise.all([
        page.waitForNavigation(),
        exportPicker.locator('input[type="submit"]').click(),
      ]);
      const exportQuery = new URL(page.url()).searchParams;
      assert.equal(exportQuery.get('archive'), 'Example board.zip');
      assert.equal(exportQuery.get('card'), 'export-card');
      assert.equal(await page.locator('html').getAttribute('lang'), 'en');
      assert.match(await page.locator('h1').last().textContent(), /Export card/);

      const missingMemberURL = new URL(page.url());
      missingMemberURL.searchParams.set('member', 'Missing & notes.txt');
      missingMemberURL.searchParams.set('lang', 'ar');
      assert.equal((await page.goto(missingMemberURL.href)).status(), 404);
      await exportPicker.locator('select').selectOption('en');
      const [missingMemberResponse] = await Promise.all([
        page.waitForNavigation(),
        exportPicker.locator('input[type="submit"]').click(),
      ]);
      assert.equal(missingMemberResponse.status(), 404);
      const missingMemberQuery = new URL(page.url()).searchParams;
      for (const key of ['archive', 'card', 'member']) {
        assert.equal(missingMemberQuery.get(key), missingMemberURL.searchParams.get(key));
      }
      assert.equal(await page.locator('html').getAttribute('lang'), 'en');
      await page.goto(start.href);
      const [missing] = await Promise.all([
        page.waitForNavigation(),
        page.locator('a[href*="/wekan/boards?"][href*="domain=nodb.example"]').click(),
      ]);
      assert.equal(missing.status(), 404);
      const missingPicker = page.locator('form[action="/wekan/boards"]').filter({ has: page.locator('select[name="lang"]') });
      await missingPicker.locator('select').selectOption('en');
      const [missingEnglish] = await Promise.all([
        page.waitForNavigation(),
        missingPicker.locator('input[type="submit"]').click(),
      ]);
      assert.equal(missingEnglish.status(), 404);
      assert.equal(new URL(page.url()).searchParams.get('domain'), 'nodb.example');
      assert.equal(await page.locator('html').getAttribute('lang'), 'en');
      assert.match(await page.locator('body').innerText(), /No readable WeKan database was found/);
      const missingArchive = new URL(start);
      missingArchive.pathname = '/wekan/archive';
      missingArchive.searchParams.set('root', '0');
      missingArchive.searchParams.set('archive', 'Missing + sää.zip');
      assert.equal((await page.goto(missingArchive.href)).status(), 404);
      const missingArchivePicker = page.locator('form[action="/wekan/archive"]').filter({ has: page.locator('select[name="lang"]') });
      await missingArchivePicker.locator('select').selectOption('en');
      const [archiveError] = await Promise.all([
        page.waitForNavigation(),
        missingArchivePicker.locator('input[type="submit"]').click(),
      ]);
      assert.equal(archiveError.status(), 404);
      assert.equal(archiveError.headers()['content-language'], 'en');
      assert.equal(new URL(page.url()).searchParams.get('archive'), 'Missing + sää.zip');
      const missingCard = new URL(start);
      missingCard.pathname = '/wekan/archive';
      missingCard.searchParams.set('root', '0');
      missingCard.searchParams.set('archive', 'Example board.zip');
      missingCard.searchParams.set('card', 'absent-card');
      assert.equal((await page.goto(missingCard.href)).status(), 404);
      const missingCardPicker = page.locator('form[action="/wekan/archive"]').filter({ has: page.locator('select[name="lang"]') });
      await missingCardPicker.locator('select').selectOption('en');
      const [cardError] = await Promise.all([
        page.waitForNavigation(),
        missingCardPicker.locator('input[type="submit"]').click(),
      ]);
      assert.equal(cardError.status(), 404);
      assert.equal(cardError.headers()['content-language'], 'en');
      const missingCardQuery = new URL(page.url()).searchParams;
      assert.equal(missingCardQuery.get('archive'), 'Example board.zip');
      assert.equal(missingCardQuery.get('card'), 'absent-card');
      const missingPreview = new URL('/wekan/file', start);
      missingPreview.search = new URLSearchParams({
        root: '0', grain: 'grain-missing-attachment.zip', board: 'b1', card: 'c1',
        file: 'a2', preview: '1', lang: 'ar', sessionId: start.searchParams.get('sessionId'),
      });
      assert.equal((await page.goto(missingPreview.href)).status(), 404);
      const previewPicker = page.locator('form[action="/wekan/file"]');
      await previewPicker.locator('select').selectOption('en');
      const [previewError] = await Promise.all([
        page.waitForNavigation(),
        previewPicker.locator('input[type="submit"]').click(),
      ]);
      assert.equal(previewError.status(), 404);
      assert.equal(previewError.headers()['content-language'], 'en');
      const previewQuery = new URL(page.url()).searchParams;
      for (const key of ['grain', 'board', 'card', 'file', 'preview']) {
        assert.equal(previewQuery.get(key), missingPreview.searchParams.get(key));
      }
      for (const [route, board, card] of [['board', 'absent-board', ''], ['card', 'b1', 'absent-card']]) {
        const missing = new URL(start);
        missing.pathname = '/wekan/' + route;
        missing.searchParams.set('root', '0');
        missing.searchParams.set('grain', 'Varmuuskopio + sää.zip');
        missing.searchParams.set('board', board);
        if (card) missing.searchParams.set('card', card);
        assert.equal((await page.goto(missing.href)).status(), 404);
        const picker = page.locator('form[action="/wekan/' + route + '"]').filter({ has: page.locator('select[name="lang"]') });
        await picker.locator('select').selectOption('en');
        const [error] = await Promise.all([
          page.waitForNavigation(),
          picker.locator('input[type="submit"]').click(),
        ]);
        assert.equal(error.status(), 404);
        assert.equal(error.headers()['content-language'], 'en');
        const query = new URL(page.url()).searchParams;
        assert.equal(query.get('grain'), 'Varmuuskopio + sää.zip');
        assert.equal(query.get('board'), board);
        if (card) assert.equal(query.get('card'), card);
      }
      const missingAttachment = new URL(english);
      missingAttachment.searchParams.set('lang', 'ar');
      missingAttachment.searchParams.set('file', 'absent-file');
      assert.equal((await page.goto(missingAttachment.href)).status(), 404);
      const errorPicker = page.locator('form[action="/wekan/file"]').filter({ has: page.locator('select[name="lang"]') });
      await errorPicker.locator('select').selectOption('en');
      const [attachmentError] = await Promise.all([
        page.waitForNavigation(),
        errorPicker.locator('input[type="submit"]').click(),
      ]);
      assert.equal(attachmentError.status(), 404);
      assert.equal(attachmentError.headers()['content-language'], 'en');
      const attachmentQuery = new URL(page.url()).searchParams;
      for (const key of ['grain', 'board', 'card', 'file', 'view']) {
        assert.equal(attachmentQuery.get(key), missingAttachment.searchParams.get(key));
      }
      const missingAvatars = new URL(start);
      missingAvatars.pathname = '/wekan/avatars';
      missingAvatars.searchParams.set('root', '0');
      missingAvatars.searchParams.set('domain', 'nodb.example');
      assert.equal((await page.goto(missingAvatars.href)).status(), 404);
      const avatarErrorPicker = page.locator('form[action="/wekan/avatars"]').filter({ has: page.locator('select[name="lang"]') });
      await avatarErrorPicker.locator('select').selectOption('en');
      const [avatarError] = await Promise.all([
        page.waitForNavigation(),
        avatarErrorPicker.locator('input[type="submit"]').click(),
      ]);
      assert.equal(avatarError.status(), 404);
      assert.equal(avatarError.headers()['content-language'], 'en');
      assert.equal(new URL(page.url()).searchParams.get('domain'), 'nodb.example');
      const localFile = new URL(start);
      localFile.pathname = '/wekan/file';
      for (const [key, value] of Object.entries({
        root: '0', domain: 'one.example', db: 'wekan', board: 'b1', card: 'c1', file: 'a1', view: '1',
      })) localFile.searchParams.set(key, value);
      assert.equal((await page.goto(localFile.href)).status(), 200);
      const localPicker = page.locator('form[action="/wekan/file"]').filter({ has: page.locator('select[name="lang"]') });
      await localPicker.locator('select').selectOption('en');
      const [localEnglish] = await Promise.all([
        page.waitForNavigation(),
        localPicker.locator('input[type="submit"]').click(),
      ]);
      assert.equal(localEnglish.status(), 200);
      assert.equal(localEnglish.headers()['content-language'], 'en');
      const localQuery = new URL(page.url()).searchParams;
      for (const key of ['root', 'domain', 'db', 'board', 'card', 'file', 'view']) {
        assert.equal(localQuery.get(key), localFile.searchParams.get(key));
      }
      assert.match(await page.locator('pre').first().textContent(), /Garden notes/);
      assert.deepEqual(await context.cookies(), []);
      console.log('PASS: ' + engine + ' grain navigation and download at ' + viewport.width + ' by ' + viewport.height);
    } finally {
      await browser.close();
    }
  } finally {
    proxy.close();
  }
}

check().catch(error => {
  console.error(error);
  process.exitCode = 1;
});
