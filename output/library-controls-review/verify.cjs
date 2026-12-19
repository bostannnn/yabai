const {chromium}=require('playwright'),path=require('path'),fs=require('fs'),assert=require('node:assert')
;(async()=>{
let b=await chromium.launch({channel:'chrome',args:['--disable-gpu']})
try{
let p=await b.newPage({viewport:{width:1540,height:1180},reducedMotion:'reduce'}),errors=[]
p.setDefaultTimeout(2800);p.on('pageerror',e=>{errors.push(String(e));console.log(e)})
await p.goto('file://'+path.resolve('index.html'))
await p.evaluate(()=>document.fonts.ready)
let files=await p.evaluate(()=>Array.from(document.links,l=>decodeURIComponent(new URL(l.href).pathname)))
console.log('links',files.length,files.filter(f=>!fs.existsSync(f)))
for(let w of [1540,1280,920,650,375,320]){
 await p.setViewportSize({width:w,height:1100})
 await p.waitForTimeout(100)
 console.log(w,await p.evaluate(()=>[document.body.scrollWidth,...[...document.querySelectorAll('.sample,.actions,.line,.frame')].filter(o=>o.scrollWidth>o.clientWidth+2).map(o=>o.className)]))
}
await p.setViewportSize({width:1540,height:1180})
await p.locator('#examples').screenshot({path:'study/samples.png'})
for(let a of await p.locator('#themes button').all()){
 await a.click()
 for(let n=0;n<5;n++){
 await p.locator('#papers button').nth(n).click()
 assert.equal(await p.locator('#papers [aria-pressed=true]').count(),1)
 }}
for(let device of [0,1]){await p.locator('#devices button').nth(device).click();for(let m of ['Home','Shelves','Scroll','Large text','Filters']){
 await p.locator('#modes').getByRole('button',{name:m,exact:true}).click()
 console.log(device,m)
 await p.waitForTimeout(120)
 for(let idx of [1]){
 if(m==='Large text')await p.locator('.catch').first().click({position:{x:100,y:40}})
 let x=p.locator('.phone').nth(idx),eye=x.locator('[data-do=eye]').first(),rect=await eye.boundingBox(),label=await eye.getAttribute('aria-label')
 await eye.click()
 assert.notEqual(await eye.getAttribute('aria-label'),label)
 assert.deepEqual(await eye.boundingBox(),rect)
 await x.locator('.dots').click()
 assert(await x.locator('.popup').isVisible())
 await p.keyboard.press('Escape')
 assert(await x.locator('.dots').evaluate(e=>e===document.activeElement))
 let filter=x.locator('.filters'),sort=x.locator('.sorting')
 let count=await filter.innerText()
 await sort.click()
 await x.locator('[data-value=Title]').click()
 assert.equal(await filter.innerText(),count)
 await filter.click()
 if(!device&&m!=='Large text'){if(!await x.locator('.filterDock').count())await filter.click();await x.locator('[data-do=dockChoice]').first().click();await x.locator('[data-do=undock]').first().click()}else{await x.locator('[data-do=apply]').first().click()
 await x.locator('.done').click()}
 assert((await sort.innerText()).includes('Title'))
 }}}
console.log('errors',errors)
}finally{await b.close()}
})()
