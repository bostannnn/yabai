// Run from the repository root with playwright-core available to Node and Google Chrome installed.
const { chromium }=require('playwright-core')
const assert=require('node:assert/strict')
const {pathToFileURL}=require('node:url')
const path=require('node:path')
;(async()=>{
 const b=await chromium.launch({channel:'chrome',args:['--disable-gpu']})
 try {
 const p=await b.newPage({viewport:{width:1440,height:1000},reducedMotion:'reduce'})
 const issues=[]
 p.setDefaultTimeout(3000)
 p.on('pageerror',e=>{issues.push(e.message);console.error(e.message)})
 p.on('requestfailed',r=>issues.push(r.url().slice(0,100)))
 const click=async sel=>p.locator(sel).first().click()
 const action=(a)=>click('button[data-a="'+a+'"]')
 const tool=(a)=>click('[data-tool="'+a+'"]')
 const visit=(a)=>click('[data-page="'+a+'"]')
 const count=sel=>p.locator(sel).count()
 const check=async()=>{
   const r=await p.evaluate(async()=>{
    await document.fonts.ready
    await Promise.all([...document.images].map(img=>img.decode()))
    const errors=[]
    for(const node of document.querySelectorAll('.frame,.view,.scroll,.grid,.fileRow,.folder,.sheet,.track,.dayFile,.daily,.record,.cta,.session,.jacket,.period,.label,.tabline,.tile,.lead,.ib,.edition,.entry,.transport,.bigTitle,.trackTitle,.more,.deck,.editorial,.date,.mast,.rating,.strip b,.by')){
     if(node.closest('.deck')||node.closest('.strip')||node.classList.contains('jacket'))continue
     if(node.scrollWidth>node.clientWidth+2&&node.clientWidth&&getComputedStyle(node).overflowX==='visible'||node.classList.contains('scroll')&&node.scrollWidth>node.clientWidth+2) errors.push(node.className+':'+node.scrollWidth+'/'+node.clientWidth)
    }
    const heights=[...document.querySelectorAll('.front,.browse,.lead,.month,.dayFile,.more,.logList')].map(e=>e.classList[0]+' '+e.clientHeight+'/'+e.scrollHeight)
    return {errors:[...new Set(errors)],heights}
   })
   if(r.errors.length)issues.push([await p.evaluate(()=>location.hash),r.errors])
   return r
 }
 for(const source of ['index.html','../../../output/directions/Yabai.html']){
   await p.goto(pathToFileURL(path.resolve(__dirname,source)).href)
   assert.equal(await count('.frame'),3)
   await click('.pick')
   for(const device of ['phone','pad']){
     await click('[data-device="'+device+'"]')
     for(const d of ['press','room','files']){
       await tool('reset');await click('[data-dir="'+d+'"]')
       for(const scene of ['library','details','journal']){
         await visit(scene)
         const r=await check()
         if(source==='index.html')console.log(device,d,scene,...r.heights)
       }
       await visit('library')
       if(d==='files')await action('cue:5')
       if(d==='room')await action('spin:1')
       await click('.openCover')
       assert.equal(await count('.detail'),1)
       const id=d==='press'?3:5
       await action('save:'+id)
       await action('rate:4')
       assert.equal(await count('.rated'),4)
       await action('read:'+id);await action('leaf:1');await action('close')
       await click('.entry')
       assert.equal(await count('.journal'),1)
       await action('month:0');await action('month:1')
       if(d==='files'){await action('day:6');await click('.daily')}
       else {await action('reverse');await click('.session')}
       await action('back')
       await action('library')
       await action('search');await p.fill('.sheet input','glass')
       assert.equal(await count('.results .bookRow'),2)
       await click('.results .bookRow');await action('back')
       await action('saved');await action('close')
       await action('filters');await action('filter:1')
       assert.equal(await count('.browse .tile,.browse .fileRow'),8)
       await action('sort');await action('dense')
       await check()
     }
   }
   await tool('reset');await tool('compare')
   for(const viewport of [{width:1440,height:900},{width:390,height:844},{width:820,height:1180}]){
     await p.setViewportSize(viewport)
     for(const device of ['phone','pad']){
       await click('[data-device="'+device+'"]')
       assert.equal(await count('.frame'),3)
       const w=await p.evaluate(()=>document.body.scrollWidth)
       assert(w<=viewport.width+1,'gallery width '+w+' at '+viewport.width)
       for(const scene of ['library','details','journal']){await visit(scene);await check()}
     }
   }
   await p.setViewportSize({width:1440,height:1000})
   await click('.pick');assert.equal(await count('.frame'),1)
   await p.emulateMedia({reducedMotion:'no-preference'})
   await tool('reset');await click('[data-device="phone"]')
   await click('[data-dir="room"]')
   const deck=await p.locator('.deck').boundingBox()
   await p.mouse.move(deck.x+deck.width*.62,deck.y+90)
   await p.mouse.down()
   await p.mouse.move(deck.x+deck.width*.24,deck.y+88,{steps:5})
   await p.mouse.up()
   assert.equal(await p.locator('.trackTitle h1').innerText(),'Glass Meridian')
   await click('.now')
   await p.waitForFunction(()=>getComputedStyle(document.querySelector('.lead .jacket')).visibility==='visible')
   await action('back')
   await p.waitForFunction(()=>getComputedStyle(document.querySelector('.now .jacket')).visibility==='visible')
   await p.emulateMedia({reducedMotion:'reduce'})
   console.log(source,'tested')
 }
 console.log('Issues',JSON.stringify(issues.slice(0,10)))
 assert.equal(issues.length,0)
 }finally{await b.close()}
})().catch(err=>{console.error(err);process.exitCode=1})
