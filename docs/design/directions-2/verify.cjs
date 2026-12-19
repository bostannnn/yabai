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
    for(const node of document.querySelectorAll('.scroll,.comic,.inkhead,.issueLine,.shout,.folio,.edition,.endpaper,.dropped,.display,.atlasTop,.sheet,.specimen,.manifestTitle,.posterTitle,.panel,.port,.land,.dayFile,.machine,.capsule,.register,.stats,.titleRow,.entry,.rating,.ticket,.prize,.glass,.dial,.map')){
     if(node.scrollWidth>node.clientWidth+3 &&node.clientWidth&&(!node.matches('.panel,.glass,.capsule,.port,.land')))errors.push(node.className+':'+node.scrollWidth+'/'+node.clientWidth)
     if(node.matches('.glass,.dial,.panel,.dropped,.atlasTop,.display,.shout,.manifestTitle,.issueLine,.posterTitle,.bay'))sizes.push(node.className+':'+node.clientWidth+'x'+node.clientHeight)
     if(node.matches('.panel,.glass,.dropped,.atlasTop,.manifestTitle')&&node.clientHeight<35)errors.push('collapsed '+node.className)
     if(node.matches('.dropped,.shout,.issueLine,.atlasTop')&&node.scrollHeight>node.clientHeight+3)errors.push(node.className+' height '+node.scrollHeight+'/'+node.clientHeight)
    }
    for(const node of document.querySelectorAll('.shout,.panel .jacket,.dropped,.manifestTitle,.printButton')){
      const frame=node.closest('.frame'),nav=frame.querySelector('nav'),bounds=node.getBoundingClientRect()
      if(frame.matches('.phone')&&nav&&bounds.bottom>nav.getBoundingClientRect().top+1)errors.push('dock '+node.className+' '+bounds.bottom+'/'+nav.getBoundingClientRect().top)
    }
    return {errors:[...new Set(errors)],sizes,hash:location.hash}
   })
   if(info.errors.length)issues.push([info.hash,info.errors])
   if(verbose)console.log(info.hash,info.sizes.join(','))
 }
 for(const source of ['index.html','../../../output/directions/Side-Trips.html']){
   await p.goto(pathToFileURL(path.resolve(__dirname,source)).href)
   await check()
   assert.equal(await p.locator('.frame').count(),3)
   for(const device of ['phone','pad']){
     await click('[data-device="'+device+'"]')
     for(const d of ['sea','ink','pop']){
       await reset();await click('[data-dir="'+d+'"]')
       for(const scene of ['library','details','journal']){
          await visit(scene);await check(source==='index.html')
       }
       await visit('library')
       if(d==='sea'){
         await drag('.ocean',-150)
         assert(await el('.ocean').evaluate(e=>e.scrollLeft)>50)
         await act('sail:1');await click('.landed .land')
       }
       if(d==='ink'){
         await drag('.panels',-114);assert.notEqual((await state()).current,3)
         await click('.p0');await act('flip');await act('flip')
       }
       if(d==='pop'){
         await act('draw');assert.notEqual((await state()).current,3)
         await click('.dropped');await act('flip');await act('flip')
       }
       const id=(await state()).id
       await act('save:'+id);await act('rate:4')
       await act('read:'+id);await act('close');await act('back')
       await act('filters');await act('filter:1')
       if(d==='pop'){
         for(let i=0;i<4;i++){await act('draw');assert(await p.evaluate(()=>get(state.current).status==='READING'))}
       }
       await act('catalog');assert.equal(await p.locator('.sheet .tile').count(),6);await act('close')
       await act('search');await p.fill('.sheet input','glass')
       assert.equal(await p.locator('.results .bookRow').count(),2)
       await click('.results .bookRow');await click('.entry')
       await act('month');await act('month')
       if(d==='sea'){await act('sail:-1');await act('night');await click('.landed .land')}
       if(d==='ink'){await act('turn:1');await click('.p0')}
       if(d==='pop'){await click('button.receiptLine')}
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
   await click('[data-dir="ink"]')
   for(const device of ['phone','pad']){
     await click('[data-device="'+device+'"]')
     for(let i=0;i<(device==='pad'?6:9);i++){
       await check()
       await act('turn:1')
     }
     await act('filters');await act('filter:5');await check()
     assert.equal(await p.locator('.panel').count(),1)
     await reset()
   }
   await p.emulateMedia({reducedMotion:'no-preference'})
   await click('[data-device="phone"]')
   await click('[data-dir="sea"]')
   await act('sail:1')
   await p.waitForFunction(()=>document.querySelector('.ocean').scrollLeft>140)
   await click('.manifestTitle');await act('back')
   await click('[data-dir="pop"]')
   const before=(await state()).current
   await drag('.dial',39);assert.notEqual((await state()).current,before)
   await click('.dropped');await act('flip');await act('back')
   await visit('journal');await act('month');await check()
   await p.emulateMedia({reducedMotion:'reduce'})
   console.log(source,'tested')
 }
 console.log('Issues',JSON.stringify(issues.slice(0,18)))
 assert.equal(issues.length,0)
 }finally{await b.close()}
})().catch(err=>{console.error(err.message);console.log(err.stack?.slice(-250));process.exitCode=1})
