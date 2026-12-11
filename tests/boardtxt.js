const {chromium}=require(process.env.WELITE_PLAYWRIGHT||'playwright');
const assert=require('node:assert/strict');const fs=require('node:fs');const path=require('node:path');
const words=tag=>JSON.parse(fs.readFileSync(path.join(__dirname,'../i18n/data',tag+'.jsn'),'utf8'));
(async()=>{
  const profile=fs.mkdtempSync(path.join(process.env.TMPDIR,'wlboard-chromium-'));
  let context;
  try {
    fs.mkdirSync(path.join(profile,'Default'));
    fs.writeFileSync(path.join(profile,'Default','Preferences'),
      JSON.stringify({profile:{default_content_setting_values:{cookies:2}}}));
    context=await chromium.launchPersistentContext(profile,{headless:true,args:['--no-sandbox'],
      javaScriptEnabled:false,userAgent:'Welite-test',extraHTTPHeaders:{'Accept-Language':'fi'}});
    await context.route('**/*',async route=>{
      const headers={...route.request().headers()};delete headers.cookie;await route.continue({headers});
    });
    const page=await context.newPage();page.setDefaultTimeout(15000);const base=process.argv[2];
    for(const tag of ['fi','ar','he']) {
      const local=words(tag);
      await page.goto(base+'/board?id=boardtxt&cols=1&rows=1&lang='+tag);
      assert.equal(await page.title(),local.board);
      assert.equal(await page.locator('h1').innerText(),'Board <user>');
      assert.equal(await page.locator('table[data-board-map]').getAttribute('summary'),local.board+' / '+local.view);
      assert.equal(await page.locator('table[data-board-map] td[bgcolor="#ffff66"] button').getAttribute('value'),'1:1');
      const direction=tag==='fi'?'right':'left';
      const view=page.locator('.board-viewport input[name=move_'+direction+']');
      assert.equal(await view.inputValue(),direction==='right'?'>':'<');
      assert.equal(await view.getAttribute('dir'),'ltr');
      await view.click();assert((await page.locator('.board-view-settings').innerText()).includes('X 2 Y 1'));

      assert.equal(await page.getByRole('button',{name:local['all-boards'],exact:true}).count(),1);
      await page.getByRole('button',{name:local['view-all'],exact:true}).click();
      assert.equal(new URL(page.url()).searchParams.get('view'),'all');
      assert.equal(await page.locator('html').getAttribute('lang'),tag);
      assert((await page.locator('body').innerText()).includes(local['no-items-message']));
      assert.equal(await page.locator('form[action="/board/move"]').count(),0);
      await page.getByRole('button',{name:local['all-boards'],exact:true}).click();
      assert.equal(await page.locator('h2').innerText(),local.boards);
      await page.goto(base+'/board?id=boardnone&lang='+tag);
      assert((await page.locator('body').innerText()).includes(local['no-items-message']));
      const response=await page.goto(base+'/board?id=missing-txt&lang='+tag);
      assert.equal(response.status(),404);assert.equal(await page.title(),local.board);
      assert((await page.locator('body').innerText()).includes(local['board-not-found']));
      assert(!(await page.locator('body').innerText()).includes('Board <user>'));
    }

    for(const tag of ['fi','ar']) {
      await page.goto(base+'/board?id=boardtxt&cols=1&rows=1&x=1&y=3&lang='+tag);
      assert((await page.locator('body').innerText()).includes('X 1 Y 3'));
      const map=page.locator('table[data-board-map]');
      assert.equal(await map.locator('button[name=view_map][value="1:3"]').locator('..').getAttribute('bgcolor'),'#ffff66');
      await page.locator('.board-viewport input[name=move_up]').click();
      assert((await page.locator('body').innerText()).includes('X 1 Y 2'));
      await page.locator('.board-viewport input[name=move_down]').click();
      assert((await page.locator('body').innerText()).includes('X 1 Y 3'));
      await page.locator('.board-viewport input[name=move_up]').click();
      await map.locator('button[name=view_map][value="1:3"]').click();
      assert((await page.locator('body').innerText()).includes('X 1 Y 3'));
      assert.equal(await page.locator('html').getAttribute('lang'),tag);
      await page.goto(base+'/board?id=boardnone&x=999&y=999&lang='+tag);
      assert((await page.locator('body').innerText()).includes('X 1 Y 1'));
      assert.equal(await page.locator('button[name=view_map]').count(),0);
    }

    for(const tag of ['fi','ar']) {
      const local=words(tag);
      await page.goto(base+'/board?id=boardtxt&view=all&sessionId='+process.argv[3]+'&lang='+tag);
      const keys={edit:'edit',delete:'r-delete-selected',clear:'r-unselect-all',export:'r-export-selected',clone:'copySelectionPopup-title'};
      for(const [action,key] of Object.entries(keys))
        assert.equal(await page.locator('input[name=action_'+action+']').inputValue(),local[key]);
      const selection = page.locator('form[action="/board/move"] p').filter({ hasText: local['multi-selection'] });
      const summary = await selection.innerText();
      for (const label of [local.swimlanes, local.lists, local.cards]) assert(summary.includes(label), summary);
      assert.equal((summary.match(/\b0\b/g) || []).length,3);
      await page.getByRole('button',{name:local['r-unselect-all'],exact:true}).click();
      assert.equal(await page.locator('html').getAttribute('lang'),tag);
      assert.equal(await page.locator('input[name=action_edit]').inputValue(),local.edit);
    }
    await page.goto(base+'/board?id=boardtxt&view=all&lang=en&sessionId='+process.argv[3]);
    const toggle=page.locator('button[name=view_expand][value=txtlist]');
    const card=page.getByText('Hidden until expanded',{exact:true});
    assert.equal(await card.count(),0);
    await toggle.click();
    assert.equal(await page.locator('input[name=view_list]').inputValue(),'txtlist');
    assert.equal(await page.locator('input[name=view_all]').inputValue(),'all');
    assert.equal(await card.count(),1);
    assert.equal(await page.locator('[data-card-time="txtcard"]').innerText(),'Overtime (hours): 2.5');
    const subtasks=page.getByRole('button',{name:'Subtasks',exact:true});
    const child=page.getByRole('listitem').filter({hasText:'Subtask <child>'});
    assert.equal(await child.count(),0);
    await subtasks.click();
    assert.equal(await page.locator('input[name=view_list]').inputValue(),'txtlist');
    assert.equal(await page.locator('input[name=view_subtask]').inputValue(),'txtcard');
    assert.equal(await page.locator('input[name=view_all]').inputValue(),'all');
    assert.equal(await page.locator('html').getAttribute('lang'),'en');
    assert.equal(await child.innerText(),'Subtask <child>');
    assert.equal(await page.getByText('Archived subtask',{exact:true}).count(),0);
    await page.getByRole('button',{name:'Collapse Subtasks',exact:true}).click();
    assert.equal(await child.count(),0);
    assert.equal(await card.count(),1);
    console.log('PASS: same-board subtask links preserve the expanded list and session with JavaScript and cookies disabled');
    await toggle.click();
    assert.equal(await card.count(),0);
    assert.equal(await page.locator('input[name=view_list]').inputValue(),'');
    console.log('PASS: HTML list expansion and collapse with JavaScript disabled and no cookies');
    await page.setViewportSize({width:320,height:640});
    await page.goto(base+'/board?id=boardtxt&cols=1&lang=en');
    assert.equal(await page.evaluate(()=>document.doctype.publicId),'-//W3C//DTD HTML 4.01 Transitional//EN');
    assert.equal(await page.locator('meta[name=viewport]').getAttribute('content'),'width=device-width, initial-scale=1');
    assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));
    await page.locator('.board-viewport input[name=move_right]').click();
    assert((await page.locator('.board-view-settings').innerText()).includes('X 2 Y 1'));
    assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));
    console.log('PASS: HTML4 board and minimap navigation fit a 320-pixel viewport');
    await page.goto(base+'/board?id=boardtxt');
    assert.equal(await page.title(),words('fi').board);
    assert.equal(await page.getByRole('button',{name:words('fi')['view-all'],exact:true}).count(),1);
    assert.equal((await context.cookies()).length,0);
    console.log('PASS: Chromium native board titles/overview links, empty states, private not-found text and header-only language without JavaScript/cookies');
  } finally {
    if(context) await context.close();
    fs.rmSync(profile,{recursive:true,force:true});
  }
})().catch(error=>{console.error(error);process.exit(1);});
