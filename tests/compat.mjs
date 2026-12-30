// Exercise the checked-out Meteor adapters. Only WebApp and the setting lookup
// are substituted. Each REST operation goes to the test server as the caller.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { createRequire } from 'node:module';
import path from 'node:path';
import vm from 'node:vm';

const fixture = JSON.parse(fs.readFileSync(0, 'utf8'));
const root = process.argv[2];
const require = createRequire(import.meta.url);
const load = name => {
  assert.match(name, /^\/models\/lib\/\w+$/);
  return require(path.join(root, name));
};
const { OPTIONAL_APIS } = load('/models/lib/optionalApis');
const base = 'http://127.0.0.1:' + fixture.port;
let current, enabled, currentApi;
const routes = Object.entries(fixture.routes).map(([name, handler]) => ({
  name, handler, pattern: new RegExp('^' + name.split('/').map(s =>
    s.startsWith(':') ? '[^/]+' : s.replace(/[.*+?^\x24{}()|[\]\\]/g, '\\$&')).join('/') + '$'),
}));

async function rest(url, init) {
  assert.equal(new URL(url).origin, base);
  assert.equal(init.redirect, 'manual');
  const pathname = new URL(url).pathname;
  const target = routes.find(r => r.pattern.test(init.method+' '+pathname));
  assert.ok(target, init.method+' '+pathname);
  current.add(target.name);
  if (['ApiListEdit', 'ApiCardEdit'].includes(target.handler)) {
    assert.ok(init.headers['If-Match'], 'writes must preserve the resource revision');
  }
  if (target.handler === 'ApiList' && currentApi === 'listUpdate') url += '?include=archived';
  if (target.handler === 'ApiUser') url += '?include=boards';
  if (target.handler === 'ApiBoard') url += '?include=labels';
  const reply = await fetch(url, init);
  // Trello reads the board roster. WeLite requires a separate permission
  // check, so do not project this data into every board read.
  if (reply.ok && target.handler === 'ApiBoard' && currentApi === 'members') {
    const members = await rest(base + pathname + '/members', init);
    if (!members.ok) return members;
    return Response.json({ ...await reply.json(), members: await members.json() });
  }
  return reply;
}

const context = vm.createContext({ require: load, Buffer, console, fetch: rest,
  process: { env: { PORT: String(fixture.port) } } });
function stub(exports) {
  return new vm.SyntheticModule(Object.keys(exports), function () {
    for (const [k,v] of Object.entries(exports)) this.setExport(k,v);
  }, { context });
}
const handlers = [];
const modules = {
  'meteor/webapp': stub({ WebApp: { handlers: { use: fn => handlers.push(fn) } } }),
  '/imports/reactiveCache': stub({ ReactiveCache: { getCurrentSetting: async () => ({ optionalApis: enabled }) } }),
};
async function evaluate(name) {
  const file = path.join(root, 'server/compatApi', name+'.js');
  const mod = new vm.SourceTextModule(fs.readFileSync(file, 'utf8'), { context, identifier: file });
  await mod.link(key => modules[key]);
  await mod.evaluate();
  return mod.namespace;
}
const core = await evaluate('core');
const registered = new Map();
modules['/server/compatApi/core'] = stub({ ...core, registerCompatApi(key, entries, options) {
  registered.set(key, entries);
  core.registerCompatApi(key, entries, options);
}});
for (const file of ['githubLike','jira','trello']) await evaluate(file);
const catalog = {};
const b = fixture.board, l = fixture.list, c = fixture.card;
for (const { key, base: prefix } of OPTIONAL_APIS) {
  const entries = registered.get(key);
  const seen = new Map();
  const shapes = new Map();
  const auth = {
    trello: 'OAuth oauth_token="'+fixture.owner+'"',
    jira: 'Basic '+Buffer.from('admin:'+fixture.owner).toString('base64'),
    github: 'token '+fixture.owner, gitea: 'Bearer '+fixture.owner,
  };
  async function call(method, route, body = {}, status = 200, token = auth[key], query = {}) {
    const [template, ...ids] = route.split(' ');
    const suffix = template.replace(/:\w+/g, () => ids.shift());
    assert.equal(ids.length, 0);
    assert.ok(!suffix.includes('undefined'));
    const matches = entries.filter(r => r.method === method && r.path.test(suffix));
    assert.equal(matches.length, 1, method+' '+template);
    const name = method+' '+template;
    const entry = matches[0];
    if (shapes.has(entry)) assert.equal(shapes.get(entry), name);
    shapes.set(entry, name);
    if (!seen.has(name)) seen.set(name, new Set());
    current = seen.get(name);
    currentApi = template.endsWith('/members') ? 'members' :
      name === 'PUT /lists/:listId' ? 'listUpdate' : '';
    const req = { url: prefix + suffix, method, headers: { authorization: token }, query, body };
    let code, result, headers;
    const res = {
      writeHead(value, h) { code = value; headers = h; },
      end(text) { result = text ? JSON.parse(text) : null; },
    };
    for (const handler of handlers) {
      await handler(req, res, () => {});
      if (code) break;
    }
    assert.equal(code, status, [key, name, code, JSON.stringify(result)?.slice(0,180)].join(' '));
    assert.equal(headers['Cache-Control'], 'no-store');
    return result;
  }

  const me = key === 'trello' ? '/members/me' : key === 'jira' ? '/myself' : '/user';
  for (const flag of [false, 'true', 1]) {
    enabled = { [key]: flag };
    await call('GET', me, {}, 404);
    assert.equal(current.size, 0);
  }
  enabled = { [key]: true };
  await call('GET', me, {}, 401, '');
  const who = await call('GET', me);
  assert.equal(who.login || who.username || who.name, 'owner');
  const former = 'Bearer '+fixture.former;
  const reader = 'Bearer '+fixture.reader;
  if (key === 'trello') {
    assert.ok((await call('GET','/members/me/boards')).some(r => r.id === b));
    assert.deepEqual(await call('GET','/members/me/boards',{},200,former), []);
    const board = '/boards/:boardId';
    await call('GET',board+' '+b,{},403,former);
    assert.equal((await call('GET',board+' '+b)).id, b);
    assert.ok((await call('GET',board+'/lists '+b)).some(r => r.id === l));
    assert.ok((await call('GET',board+'/cards '+b)).some(r => r.id === c));
    const roster = await call('GET',board+'/members '+b);
    assert.deepEqual(roster.map(r => r.username).sort(), ['owner','silent']);
    const label = await call('POST',board+'/labels '+b,{ name:'Demo',color:'green' });
    assert.ok((await call('GET',board+'/labels '+b)).some(r => r.id === label.id));
    const list = await call('POST','/lists',{idBoard:b,name:'Review'});
    assert.equal((await call('PUT','/lists/:listId '+list.id,{idBoard:b,name:'Ready'})).name,'Ready');
    for (const closed of [true,false]) {
      const row = await call('PUT','/lists/:listId '+list.id,{idBoard:b,closed});
      assert.equal(row.closed,closed);
    }
    const card = await call('POST','/cards',{name:'Trello',idList:l,idLabels:[label.id]});
    assert.ok(card.idLabels.includes(label.id));
    const item = '/cards/:cardId';
    const id = ' '+card.id;
    assert.ok((await call('GET','/lists/:listId/cards '+l,{},200,auth[key],{idBoard:b})).some(r => r.id === card.id));
    assert.equal((await call('GET',item+id)).name,'Trello');
    await call('PUT',item+id,{name:'Denied'},403,former);
    await call('PUT',item+id,{name:'Denied'},403,reader);
    assert.equal((await call('GET',item+id,{},200,reader)).name,'Trello');
    assert.equal((await call('PUT',item+id,{name:'Updated'})).name,'Updated');
    await call('POST',item+'/idLabels'+id,{value:label.id});
    assert.ok((await call('GET',item+id)).idLabels.includes(label.id));
    await call('DELETE',item+'/idLabels/:labelId'+id+' '+label.id);
    assert.ok(!(await call('GET',item+id)).idLabels.includes(label.id));
    await call('POST',item+'/actions/comments'+id,{text:'Comment'});
    assert.ok((await call('GET',item+'/actions'+id)).some(r => r.data.text === 'Comment'));
    await call('POST','/checklists',{name:'Tasks',idCard:card.id});
    assert.ok((await call('GET',item+'/checklists'+id)).some(r => r.name === 'Tasks'));
    assert.equal((await call('PUT',item+id,{closed:true})).closed,true);
    assert.equal((await call('PUT',item+id,{closed:false})).closed,false);
    await call('DELETE',item+id);
    assert.equal((await call('GET',item+id)).closed,true);
    assert.equal((await call('PUT',item+id,{closed:false})).closed,false);
  } else if (key === 'jira') {
    assert.ok((await call('GET','/project')).some(r => r.id === b));
    assert.deepEqual(await call('GET','/project',{},200,former), []);
    assert.equal((await call('GET','/project/:project '+b)).id,b);
    const statuses = await call('GET','/project/:project/statuses '+b);
    assert.ok(statuses[0].statuses.some(r => r.id === l));
    const issue = await call('POST','/issue',{fields:{project:{id:b},summary:'Jira',labels:['Demo']}},201);
    const item = '/issue/:issue';
    const id = ' '+issue.id;
    await call('GET',item+id,{},404,former);
    await call('PUT',item+id,{fields:{summary:'Denied'}},403,reader);
    assert.equal((await call('GET',item+id)).fields.summary,'Jira');
    await call('PUT',item+id,{fields:{summary:'Jira edit'}},204);
    for (const method of ['GET','POST']) {
      const page = await call(method,'/search');
      assert.ok(page.issues.some(r => r.id === issue.id && r.fields.summary === 'Jira edit'));
    }
    const next = (await call('GET',item+'/transitions'+id)).transitions.find(r => r.name === 'Ready');
    await call('POST',item+'/transitions'+id,{transition:{id:next.id}},204);
    assert.equal((await call('GET',item+id)).fields.status.id,next.id);
    await call('POST',item+'/comment'+id,{body:'Jira comment'},201);
    assert.ok((await call('GET',item+'/comment'+id)).comments.some(r => r.body === 'Jira comment'));
    await call('DELETE',item+id,{},204);
  } else {
    const b = fixture.repos[key];
    assert.ok((await call('GET','/user/repos')).some(r => r.id === b));
    assert.deepEqual(await call('GET','/user/repos',{},200,former), []);
    const repo = '/repos/:owner/:repo';
    const name = ' wekan '+b;
    assert.equal((await call('GET',repo+name)).id,b);
    assert.ok((await call('GET',repo+'/labels'+name)).some(r => r.name === 'Demo'));
    await call('GET',repo+'/milestones'+name);
    const issues = repo+'/issues';
    await call('POST',issues+name,{title:'Denied'},404,former);
    const issue = await call('POST',issues+name,{title:key,labels:['Demo']},201);
    assert.ok(issue.number > 0);
    assert.equal(issue.labels[0].name, 'Demo');
    const another = await call('POST',issues+name,{title:key+' second'},201);
    assert.ok(another.number > issue.number);
    assert.ok((await call('GET',issues+name)).some(row => row.id === issue.id));
    const item = issues+'/:number';
    const id = name+' '+issue.number;
    await call('PATCH',item+id,{title:'Denied'},403,reader);
    assert.equal((await call('GET',item+id,{},200,reader)).title,key);
    assert.equal((await call('PATCH',item+id,{title:'Edited',state:'closed'})).state,'closed');
    await call('POST',item+'/comments'+id,{body:'Issue comment'},201);
    assert.ok((await call('GET',item+'/comments'+id)).some(r => r.body === 'Issue comment'));
  }
  assert.equal(shapes.size, entries.length);
  assert.equal(seen.size, entries.length);
  catalog[key] = { base: prefix, routes: Object.fromEntries([...seen].map(([route, targets]) => {
    assert.ok(targets.size, route);
    return [route, [...targets].sort()];
  })) };
  console.error('PASS:', key, entries.length, 'routes');
}
console.log(JSON.stringify(catalog));
