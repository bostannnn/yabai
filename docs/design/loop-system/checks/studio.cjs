const {chromium}=require('playwright'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path')
process.chdir(path.join(__dirname,'..'))
const out=process.env.PROOFS||'/private/tmp/loop-system-review'
fs.mkdirSync(out,{recursive:true})
;(async()=>{
 const b=await chromium.launch({channel:'chrome',args:['--disable-gpu']})
 const errors=[]
 try{
 for(const width of [1440,390]){
 const p=await b.newPage({viewport:{width,height:960},colorScheme:'dark'})
 p.setDefaultTimeout(12500)
 p.on('pageerror',e=>{errors.push(e.message);console.log(e.message)})
 p.on('requestfailed',r=>{if(r.failure().errorText!=='net::ERR_ABORTED')errors.push(r.url().slice(0,130))})
 const base='file://'+process.cwd()+'/index.html'
 const capture=async name=>{
   await p.evaluate(()=>document.fonts.ready)
   await p.screenshot({path:out+'/'+name+width+'.jpg',quality:90})
 }
 const frame=()=>p.frames()[1]
 const ready=async id=>{
   await p.frameLocator('iframe').locator('.device').waitFor()
   await frame().waitForFunction(id=>window.studyReady&&Y.state().scene===id,id)
   await p.waitForTimeout(330)
   assert(await p.evaluate(()=>document.body.scrollWidth<=innerWidth+1))
   assert(await frame().evaluate(()=>{const box=document.querySelector('.device').getBoundingClientRect();return box.height>120&&box.x>=-1&&box.y>=-1&&box.right<=innerWidth+1&&box.bottom<=innerHeight+1}))
 }
 await p.goto(base);await ready('book');await capture('home')
 const go=async k=>{await p.locator('nav a[href="#'+k+'"]').click();await p.waitForFunction(k=>location.hash==='#'+k,k)}
 await go('themes');await ready('book');await capture('themes')
 if(width===1440){
 for(const key of await p.locator('.palette').evaluateAll(xs=>xs.map(x=>x.dataset.mode))){
  await p.locator('[data-mode="'+key+'"]').click()
  await frame().waitForFunction(key=>Y.state().mode===key,key)
  assert.equal(await frame().evaluate(()=>getComputedStyle(document.querySelector('.flow')).getPropertyValue('--ink').trim().toUpperCase()),await p.locator('[data-mode="'+key+'"]').evaluate(x=>x.style.getPropertyValue('--ink').trim().toUpperCase()))
 }
 await p.locator('[data-paper="Sepia"]').click();await ready('text')
 await p.locator('[data-mode="system"]').click()
 await p.emulateMedia({colorScheme:'light'})
 await frame().waitForFunction(()=>Y.state().mode==='system'&&Y.state().theme===7)
 assert.equal(await frame().locator('.immersive').evaluate(el=>el.style.getPropertyValue('--pageY').trim()),'#f2e6cc')
 await p.emulateMedia({colorScheme:'dark'})
 await frame().waitForFunction(()=>Y.state().theme===0)
 await p.locator('#theme').selectOption('graphite')
 await p.locator('#size').selectOption({index:2});await ready('text');await capture('wide')
 await p.locator('#size').selectOption({index:1});await ready('text')
 await p.locator('#size').selectOption({index:0});await ready('text')
 }
 await go('components');await ready('actionsKit');await capture('kit')
 if(width===1440){
 await frame().getByRole('button',{name:'Add to list'}).first().click()
 await frame().waitForFunction(()=>Y.state().trail.at(-1)==='membership')
 for(const button of await p.locator('[data-entry]').all()){
  await button.click()
  await ready(await p.evaluate(()=>scene))
 }
 }
 await go('patterns');await ready('book')
 await go('foundations');await ready('book')
 await go('screens');await ready('book')
 assert.equal(await p.locator('#matches button').count(),192)
 await p.fill('#query','downloads');await p.locator('[data-scene=downloads]').click();await ready('downloads')
 await go('roadmap');await ready('book');assert.equal(await p.locator('details').count(),33)
 await capture('roadmap')
 await p.close();console.log(width,'passed')
 }
 assert.deepEqual(errors,[])
 }finally{await b.close()}
})()
