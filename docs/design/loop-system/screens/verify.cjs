// Playwright + Chrome. Run from this directory. Pass individual scene IDs for a contact sheet subset.
const {chromium}=require('playwright'),fs=require('node:fs'),path=require('node:path')
const routes=new Function(fs.readFileSync('inventory.js','utf8')+';return routes')()
const out=process.env.PROOFS||'/private/tmp/loop-system-check'
fs.mkdirSync(out,{recursive:true})
const subset=process.argv.slice(2)
const errors=[],checks=[]
;(async()=>{
 const b=await chromium.launch({channel:'chrome',args:['--disable-gpu']})
 const q=(subset.length?subset:Object.keys(routes)).flatMap(view=>(process.env.SIZES||'012').split('').flatMap(size=>(process.env.THEMES||'072').split('').map(theme=>({view,size,theme}))))
 async function worker(){
 const p=await b.newPage({viewport:{width:1460,height:1460},reducedMotion:'reduce'})
 let key
 p.on('pageerror',e=>{errors.push([key,e.message]);console.log(key,e.stack?.slice(0,320))})
 while(q.length){
 let {view,size,theme}=q.shift();key=view+'-'+size+'-'+theme
 try{
 await p.goto('file://'+path.resolve('Yabai.html')+'?'+new URLSearchParams({view,size,theme,os:['version','update','install','permission','checksum','updated'].includes(view)?'Android':size==='0'?'iOS':'Android'}))
 await p.waitForFunction(()=>window.studyReady,null,{timeout:16000})
 let data=await p.evaluate(async view=>{
 await document.fonts.ready
 let d=document.querySelector('.device'),p=d.querySelector('#flows>.flow:last-child')||d
 let wide=[...p.querySelectorAll('.roll,.paperFlow,.splitFlow,.inrow,.lineRow,.stage,.commit,.heading,.band')].filter(e=>e.clientWidth&&e.scrollWidth>e.clientWidth+4).map(e=>[e.className,e.scrollWidth-e.clientWidth])
 if(view==='library' && d.querySelector('.feature')?.offsetWidth){
   const card=d.querySelector('.feature'),author=card.querySelector('.author'),original=author.textContent
   const box=q=>d.querySelector(q).getBoundingClientRect()
   const scale=box('.feature').width/card.offsetWidth
   const gap=(a,b)=>(box(b).top-box(a).bottom)/scale
   try{
     for(const byline of [original,'Алексей Константинович Толстой']){
       author.textContent=byline
       fit(2)
       if(Math.abs(gap('.feature .name','.feature .author')-10)>.1 ||
          gap('.feature .author','.feature .pageNo')<11.9 || gap('.feature .pageNo','.feature .track')<7.9 ||
          box('.feature .stats').bottom>box('.hero').bottom || gap('.hero','.shelfwrap')<-.5){
         throw Error('Continue reading spacing failed for '+byline)
       }
     }
   }finally{author.textContent=original;fit(2)}
 }
 const area=d.querySelector('.titlebar .catalogTools')?.getBoundingClientRect()
 if(area?.width && d.matches('.wide[data-screen=library]:not(.covered)')){
   for(const node of d.querySelectorAll('.mast button,.titlebar h3')){
     const r=node.getBoundingClientRect()
     if(r.width && r.left<area.right && r.right>area.left && r.top<area.bottom && r.bottom>area.top)wide.push(['Toolbar collision',node.title||node.textContent])
   }
 }
 if(/\bundefined\b/.test(p.innerText)&&!p.querySelector('.noticesY'))throw Error('Undefined label')
 return {...Y.state(),wide}
 },view)
 if(data.wide.length)console.log(key,JSON.stringify(data.wide.slice(0,3)))
 checks.push(data)
 if(!process.env.NO_IMAGES&&(!process.env.SAMPLES||process.env.SAMPLES.split(',').includes(view)))await p.locator('.device').screenshot({path:out+'/'+key+'.jpg',quality:91,timeout:12000})
 }catch(e){console.log(key,e.message.slice(0,150));errors.push([key,e.message])}
 }
 }
 await Promise.all(Array.from({length:4},worker));await b.close()
 fs.writeFileSync(out+'/checks.json',JSON.stringify({errors,checks}))
 console.log(checks.length,'rendered',errors.length,'errors',checks.filter(c=>c.wide.length).length,'overflow');if(errors.length||checks.some(c=>c.wide.length))process.exitCode=1
})()
