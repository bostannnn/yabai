const {chromium}=require('playwright'),assert=require('node:assert'),fs=require('node:fs')
;(async()=>{
 const b=await chromium.launch({channel:'chrome',args:['--disable-gpu']})
 const errors=[]
 try{
 for(const width of [1440,390]){
 const p=await b.newPage({viewport:{width,height:960}})
 p.setDefaultTimeout(4500)
 p.on('pageerror',e=>errors.push(e.message))
 p.on('requestfailed',r=>errors.push(r.url().slice(0,100)))
 const base='file://'+process.cwd()+'/'
 for(const file of ['index.html','verification.html','compare.html']){
 await p.goto(base+file)
 await p.evaluate(async()=>{await document.fonts.ready;await Promise.all([...document.images].map(x=>{x.loading='eager';return x.decode()}))})
 let data=await p.evaluate(()=>({w:document.body.scrollWidth,n:document.querySelectorAll('.cell a').length,links:[...document.links].map(a=>a.getAttribute('href'))}))
 console.log(width,file,data.w,data.links.length)
 for(const url of data.links)if(!url.startsWith('#'))assert(fs.existsSync(url.split('?')[0]),url)
 assert(data.w<=width+2)
 await p.screenshot({path:'/private/tmp/yb-'+width+'-'+file+'.jpg'})
 if(file==='index.html'){
 assert.equal(data.n,192);await p.locator('#device').selectOption('1');await p.locator('#palette').selectOption('7')
 await p.locator('#query').fill('glass').then(()=>p.locator('#query').fill('Book details'))
 await p.locator('.cell input').first().check()
 await p.locator('.cell a').first().click()
 await p.waitForFunction(()=>window.studyReady)
 const state=await p.evaluate(()=>Y.state())
 assert.equal(state.form,1);assert.equal(state.theme,7);assert.equal(state.scene,'book')
 }else if(file==='compare.html'){
 const tabs=p.locator('nav a')
 let n=0
 for(const group of await p.locator('.collections a').all()){
 const first=(await group.getAttribute('href')).slice(1)
 await group.click()
 await p.waitForFunction(id=>document.querySelector('#open').href.endsWith('view='+id),first)
 n+=await tabs.count()
 for(const tab of await tabs.all()){
   const id=(await tab.getAttribute('href')).slice(1)
   await tab.click()
   await p.waitForFunction(id=>document.querySelector('#open').href.endsWith('view='+id),id)
   for(const choice of ['#wide','#portrait','#earlier']){
     if(await p.locator(choice).isHidden())continue
     await p.locator(choice).click()
     await p.evaluate(()=>Promise.all([...document.images].map(x=>x.decode())))
     assert(await p.evaluate(()=>document.body.scrollWidth<=innerWidth))
   }
   assert.equal(await p.locator('#tablet').getAttribute('href'),'Yabai.html?view='+id+'&size=2')
   assert(await p.evaluate(()=>document.body.scrollWidth<=innerWidth))
 }
 }
 assert.equal(n,42)
 }else{
   assert.equal(data.links.filter(x=>x.startsWith('Yabai')).length,1728)
   const saved=await p.locator('#sceneChoice option').evaluateAll(options=>options.map(x=>x.value))
   for(const scene of saved)for(const size of [0,1,2])for(const theme of [0,7,2]){
     const file='proofs/'+scene+'-'+size+'-'+theme+'.jpg'
     assert(fs.statSync(file).size>1000,file)
   }
   await p.locator('#themeChoice').selectOption('2')
   await p.locator('#sceneChoice').selectOption('smart')
   await p.evaluate(()=>Promise.all([...document.images].map(x=>x.decode())))
 }
 }
 await p.close()
 }
 assert.deepEqual(errors,[])
 }finally{await b.close()}
})()
