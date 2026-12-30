'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const source = fs.readFileSync(require.resolve('../public/static/weddy.js'), 'utf8');
const start = source.indexOf('  function setDocumentPreferences(');
const end = source.indexOf('  function openPopOverTemplate(', start);
assert.ok(start >= 0 && end > start);
const origin = 'http://localhost:5500';
const html = { lang: 'fi', getAttribute: key => key === 'data-date-format' ? 'DD-MM-YYYY' : null };
const context = {
  location: { origin }, document: { documentElement: html },
  Intl: { DateTimeFormat: () => ({ resolvedOptions: () => ({ timeZone: 'Europe/Helsinki' }) }) },
};
vm.runInNewContext(source.slice(start, end), context);
for (const path of ['/api/boards/b/exportExcel', '/api/boards/b/lists/l/cards/c/exportPDF',
  '/api/boards/b/charts/time/exportExcel', '/api/export-all-boards/excel']) {
  const url = new URL(path + '?fields=dates&listId=L', origin);
  context.setDocumentPreferences(url);
  context.setDocumentPreferences(url);
  assert.deepEqual([...url.searchParams], [['fields', 'dates'], ['listId', 'L'],
    ['dateFormat', 'DD-MM-YYYY'], ['lang', 'fi'], ['tz', 'Europe/Helsinki']]);
}
for (const path of ['/api/boards/b/export', '/api/boards/b/export/csv',
  '/api/boards/b/export/planner', 'https://other.invalid/api/boards/b/exportPDF']) {
  const url = new URL(path, origin);
  context.setDocumentPreferences(url);
  assert.equal(url.search, '');
}
context.Intl = undefined;
const url = new URL('/api/boards/b/exportExcel', origin);
context.setDocumentPreferences(url);
assert.equal(url.searchParams.has('tz'), false);
assert.equal(url.searchParams.get('lang'), 'fi');
console.log('PASS: document links preserve scope and only send preferences to local document routes');
