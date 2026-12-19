const {chromium}=require('playwright'),path=require('path'),fs=require('fs')
;(async()=>{
let b=await chromium.launch({channel:'chrome',args:['--disable-gpu']})
try{
let p=await b.newPage({viewport:{width:1540,height:1250},reducedMotion:'reduce'})
p.on('pageerror',console.error)
await p.goto('file://'+path.resolve('index.html'))
await p.evaluate(()=>document.fonts.ready)
for(let device of [0,1]){await p.locator('#devices button').nth(device).click();for(let [n,button] of (await p.locator('#modes button').all()).entries()){
 await button.click()
 await p.evaluate(()=>Promise.all(Array.from(document.images,x=>x.decode())))
 await p.waitForTimeout(100)
 const metrics=await p.evaluate(()=>[...document.querySelectorAll('.phone')].map(e=>{
 let find=s=>e.querySelector(s),box=s=>find(s)?.getBoundingClientRect(),eye=box('[data-do=eye]'),dock=box('.dock')||box('.wideBody'),sort=box('.sorting')
 return [eye?Math.round(eye.x-e.getBoundingClientRect().x):'-',sort?Math.round(dock.y-sort.bottom):'-',...[...e.querySelectorAll('.barrow,.actions,.popup,.sorting,.source,.catalog,.applied,.body')].filter(o=>o.scrollWidth>o.clientWidth+1).map(o=>o.className)]
 }))
 console.log(n,JSON.stringify(metrics))
 await p.locator('#board').screenshot({path:'study/'+(device?'iphone':'tablet')+n+'.jpg',quality:90})
}
}}finally{await b.close()}
})()
