const {chromium}=require('playwright-core')
const {pathToFileURL}=require('node:url')
const path=require('node:path')
const assert=require('node:assert/strict')
;(async()=>{
 const browser=await chromium.launch({channel:'chrome',args:['--disable-gpu']})
 try {
 const p=await browser.newPage({viewport:{width:1440,height:990},reducedMotion:'reduce'})
 const issues=[]
 p.setDefaultTimeout(3300)
 p.on('pageerror',e=>{issues.push(e.message);console.error(e.message)})
 p.on('requestfailed',r=>issues.push(r.url().slice(0,100)))
 const el=sel=>p.locator(sel).first(),click=sel=>el(sel).click()
 const act=a=>click('button[data-a="'+a+'"]')
 const visit=file=>p.goto(pathToFileURL(path.resolve(__dirname,file)).href)
 const check=async()=>{await p.evaluate(()=>document.fonts.ready);assert.equal(await p.locator('.frame').count(),3);assert.equal(await p.evaluate(()=>[...document.images].filter(i=>!i.complete||!i.naturalWidth).length),0)}
 await visit('index.html');await check()
 await visit('../../../output/directions/Library.html');await check()
 const state=()=>p.evaluate(()=>({...s}))
 const reset=()=>click('#reset')
 for(const dev of ['phone','tablet','side']){
 for(const v of ['a','b','loop']){
  await click('header [data-dir="'+v+'"]')
  await click('[data-device="'+dev+'"]')
  await reset()
  const metrics=await p.evaluate(()=>{
   const f=$('.frame'), rect=el=>el.getBoundingClientRect()
   const pos=el=>{const r=rect(el);return [r.x-rect(f).x,r.y-rect(f).y,r.width,r.height].map(n=>Math.round(n/scale))}
   return Object.fromEntries(['.hero','.heroTitle','.loopText','.art','.play','.pager','.progress','.shelf','.grid','.toolbar','nav'].filter(k=>$(k)).map(k=>[k,pos($(k))]))
  })
  console.log(dev,v,'hero',metrics['.hero'],'grid',metrics['.grid'])
  if(dev==='tablet'&&v==='loop')assert.equal(metrics['.grid'][1],metrics['.hero'][1])
  if(dev==='phone'){
   const last=await el(v==='b'?'.grid .jacket':'.strip .jacket').boundingBox()
   const dock=await el('nav').boundingBox()
   assert.ok(last.y+last.height<dock.y,'First covers should clear the dock')
  }
  const layout=await p.evaluate(()=>{
   const errors=[]
   for(const id of initQueue){
    s.current=id;render()
    for(const node of $$('.progress,.play,.heroTitle,.loopCard,.toolbar,.sectionHead,.loopText,.source,.primary,.libraryPane,.readingPane,.combined')){
     if(node.scrollWidth>node.clientWidth+2)errors.push([id,node.className,node.scrollWidth,node.clientWidth])
    }
    const r=k=>$(k)?.getBoundingClientRect()
    if(r('.heroCopy')&&r('.heroCopy').top<r('.toolbar').bottom-2)errors.push([id,'title and toolbar overlap'])
    if(r('.progress').right>r('.hero').right+1)errors.push([id,'progress overflow'])
   }
   s.current=20;render()
   return errors
  })
  if(layout.length)issues.push([dev,v,...layout])
  const r=await el('.hero').boundingBox()
  await p.mouse.move(r.x+r.width*.65,r.y+r.height*.54)
  await p.mouse.down();await p.mouse.move(r.x+r.width*.25,r.y+r.height*.55,{steps:9});await p.mouse.up()
  assert.equal((await state()).current,5)
  await act('read:5')
  const page=(await state()).pages[5]
  await act('leaf:1');await act('close')
  assert.equal((await state()).pages[5],page+1)
  await act('search')
  await el('input[type=search]').fill('Moon')
  assert.equal(await p.locator('.results .tile').count(),1)
  await click('.results .tile')
  await act('save:20');assert.ok((await state()).saved.includes(20))
  await act('close')
  await act('hide')
  assert.equal(await p.locator('.hero').count(),0)
  await act('filter');await act('tag:PDF');await act('apply')
  assert.equal(await p.locator('.grid .tile').count(),4)
  await act('sort');await act('density:3')
  assert.equal(await p.locator('.grid .row').count(),4)
  await act('sort');await act('sortBy:1');assert.equal((await state()).sort,1)
  await act('tag:PDF')
  await act('more');await click('.sheet [data-a="select"]')
  await click('.grid .tile')
  await act('bulk:save');assert.equal((await state()).select,null)
  await act('hide')
  if(v!=='b'||dev!=='phone'){
   await act('shelves');await act('shelf:1');await act('see');await click('.sheet .tile');await act('close')
  }
  await reset()
  await act('source');await act('sourcePick:1')
  assert.equal(await p.locator('.grid .tile').count(),6)
  await act('home')
  assert.equal(await p.locator('.grid .tile').count(),36)
  await el('.grid .tile').last().scrollIntoViewIfNeeded()
  await el('.grid .tile').last().click()
  await act('close')
 }
 }
 await click('[data-device="phone"]');await click('header [data-dir="all"]')
 await reset();await p.keyboard.press('ArrowRight')
 assert.equal(await p.locator('.hero[data-id="5"]').count(),3)
 await click('.loop [data-a="search"]')
 await el('.loop input[type=search]').fill('Илья')
 assert.equal(await p.locator('.a .results .tile').count(),2)
 await p.keyboard.press('Escape')
 for(const [width,height] of [[390,844],[1280,800],[1024,720],[1728,1120]]){
  await p.setViewportSize({width,height})
  await p.evaluate(()=>fit())
  assert.ok(await p.evaluate(()=>root.scrollWidth<=root.clientWidth+1))
 }
 await p.emulateMedia({reducedMotion:'no-preference'})
 await p.keyboard.press('ArrowRight')
 await p.waitForTimeout(510)
 assert.equal(await p.locator('.hero[data-id="3"]').count(),3)
 assert.deepEqual(issues,[])
 console.log('Both builds and 9 configurations passed.')
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
