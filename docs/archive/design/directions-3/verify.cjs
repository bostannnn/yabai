const {chromium}=require('playwright-core')
const {pathToFileURL}=require('node:url')
const path=require('node:path')
const assert=require('node:assert/strict')
;(async()=>{
 const b=await chromium.launch({channel:'chrome',args:['--disable-gpu']})
 try{
 const p=await b.newPage({viewport:{width:1440,height:1000},reducedMotion:'reduce'})
 const issues=[]
 p.setDefaultTimeout(2800)
 p.on('pageerror',e=>{issues.push(e.message);console.error(e.message)})
 p.on('requestfailed',r=>issues.push(r.url().slice(0,100)))
 const el=sel=>p.locator(sel).first(),click=sel=>el(sel).click()
 const act=a=>click('button[data-a="'+a+'"]')
 const visit=a=>click('[data-page="'+a+'"]')
 const reset=()=>click('[data-tool="reset"]')
 const state=()=>p.evaluate(()=>({...state}))
 const drag=async(selector,px)=>{
   const r=await el(selector).boundingBox()
   await p.mouse.move(r.x+r.width*.6,r.y+r.height*.46);await p.mouse.down()
   await p.mouse.move(r.x+r.width*.6+px,r.y+r.height*.48,{steps:6});await p.mouse.up()
 }
 const check=async(verbose=false)=>{
   const info=await p.evaluate(async()=>{
    await document.fonts.ready
    await Promise.all([...document.images].map(img=>img.decode()))
    const errors=[],sizes=[]
    for(const node of document.querySelectorAll('.scroll,.feature,.ctrl,.deckKeys,.go,.display,.digits,.lens,.amount,.journalHead,.total,.graph,.stats,.heroTitle,.catalogHead,.selectedBook,.recordInfo,.module,.analysis,.entry,.indexName,.rating,.indexRow,.sheet')){
      if(node.scrollWidth>node.clientWidth+3 &&node.clientWidth)errors.push(node.className+':'+node.scrollWidth+'/'+node.clientWidth)
      if(node.matches('.feature,.analysis,.collection,.go,.total,.graph,.stats,.heroTitle,.display,.selectedBook,.lens'))sizes.push(node.className+':'+node.clientWidth+'x'+node.clientHeight)
    }
    for(const node of document.querySelectorAll('.feature .go,.selectedBook,.feature .focusBook')){
      const frame=node.closest('.frame'),nav=frame.querySelector('nav'),bounds=node.getBoundingClientRect()
      if(frame.matches('.phone')&&nav&&bounds.bottom>nav.getBoundingClientRect().top+1)errors.push('dock '+node.className+' '+bounds.bottom+'/'+nav.getBoundingClientRect().top)
    }
    return {errors:[...new Set(errors)],sizes,hash:location.hash}
   })
   if(info.errors.length)issues.push([info.hash,info.errors])
   if(verbose)console.log(info.hash,info.sizes.join(','))
 }
 for(const source of ['index.html','../../../output/directions/Materials.html']){
   await p.goto(pathToFileURL(path.resolve(__dirname,source)).href)
   await check()
   assert.equal(await p.locator('.frame').count(),3)
   assert(await p.locator('#optics filter').count()>0)
   for(const device of ['phone','pad']){
     await click('[data-device="'+device+'"]')
     for(const d of ['chrome','liquid','alloy']){
       await reset();await click('[data-dir="'+d+'"]')
       for(const scene of ['library','details','journal']){
          await visit(scene);await check(source==='index.html')
       }
       await visit('library')
       await drag('[data-drag]',-90)
       assert.equal((await state()).current,3)
       await act('step:-1')
       await click('.focusBook')
       const id=(await state()).id
       assert.equal(id,5);assert.equal((await state()).page,'details')
       await act('flip');await act('flip');await act('save:'+id);await act('rate:4')
       await act('read:'+id);await act('leaf:1');await act('close');await act('back')
       await act('filters');await act('filter:1')
       await act('catalog');assert.equal(await p.locator('.sheet .tile').count(),6);await act('close')
       await act('switch');await act('sort');await act('order:1')
       await act('search');await p.fill('.sheet input','glass')
       assert.equal(await p.locator('.results .bookRow').count(),2)
       await click('.results .bookRow');await click('.entry')
       await act('month');await act('month')
       await act('metric:1')
       await drag('.columns',-93)
       assert.notEqual((await state()).day,19)
       await click('.selectedBook')
       await act('back');assert.equal((await state()).page,'journal')
     }
   }
   await reset();await click('[data-tool="compare"]')
   for(const viewport of [{width:1440,height:900},{width:390,height:844},{width:820,height:1180}]){
     await p.setViewportSize(viewport)
     for(const device of ['phone','pad']){
       await click('[data-device="'+device+'"]')
       assert.equal(await p.locator('.frame').count(),3)
       const w=await p.evaluate(()=>document.body.scrollWidth)
       assert(w<=viewport.width+1,'gallery width '+w+' at '+viewport.width)
       for(const scene of ['library','details','journal']){await visit(scene);await check()}
     }
   }
   await p.setViewportSize({width:1440,height:1000})
   await click('[data-device="phone"]')
   await reset()
   await click('[data-dir="alloy"]')
   await act('filters');await act('filter:2')
   await check()
   await p.emulateMedia({reducedMotion:'no-preference'})
   await reset()
   await click('[data-dir="chrome"]')
   await click('.offset1.r')
   await click('.focusBook')
   await p.waitForFunction(()=>getComputedStyle(document.querySelector('.turnBook .jacket')).visibility==='visible')
   await act('back')
   await click('[data-dir="liquid"]')
   await p.waitForFunction(()=>getComputedStyle(document.querySelector('.nameLens')).backdropFilter.includes('refraction'))
   await click('.focusBook')
   await act('flip');await act('back')
   await p.emulateMedia({reducedMotion:'reduce'})
   console.log(source,'tested')
 }
 console.log('Issues',JSON.stringify(issues.slice(0,18)))
 assert.equal(issues.length,0)
 }finally{await b.close()}
})().catch(err=>{console.error(err.message);console.log(err.stack?.slice(-250));process.exitCode=1})
