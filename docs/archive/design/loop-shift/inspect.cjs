const {chromium}=require('playwright-core')
const {pathToFileURL}=require('node:url')
const path=require('node:path')
;(async()=>{
 const b=await chromium.launch({channel:'chrome',args:['--disable-gpu']})
 try{
 const p=await b.newPage({viewport:{width:1440,height:1000}})
 p.on('pageerror',e=>console.error(e.message))
 for(const size of [0,2]){
 const url=pathToFileURL(path.resolve(__dirname,process.argv[2]||'../../../design/loop-system/screens/Yabai.html'))
 url.search='?size='+size+'&view='+(size?'library':'small')
 await p.goto(url.href);await p.waitForFunction(()=>window.studyReady)
 console.log(await p.evaluate(()=>{
 const d=D2(),box=d.getBoundingClientRect(),s=box.width/d.offsetWidth
 const info=q=>{const el=d.querySelector(q);if(!el)return q+' -';const r=el.getBoundingClientRect(),c=getComputedStyle(el)
 return q+' '+[r.left-box.left,r.top-box.top,r.width,r.height].map(n=>Math.round(n/s)).join(',')+' '+c.position+' '+c.display+' '+c.zIndex+' '+[el.scrollWidth,el.scrollHeight].join('/')}
 return d.className+' '+d.dataset.layout+'\n'+['.ios','.mast','.mast .pill','.mast .row','.paneBtn','.magnify','.barsearch','.barsearch input','.scroller','.sideTitle','.hero','.feature','.more','.shelfwrap','.tabs','.shelf','.shelf .tile','.shelf .book','.shelf b','.shelf .load','.titlebar','.titlebar .row','.context','.grid','.grid .tile','.grid .tile b','.grid .tile small','.grid .tile em','.grid .mini','.grid .itemMore','.grid .markY','nav','nav button','.railnav','.railnav button','.newRead','.newBook','.newType','.newMeasure'].map(info).join('\n')+'\n'+select('.mast').innerHTML.replace(/<svg.*?<\/svg>/g,'*').slice(0,850)+'\n'+select('.scroller').className+' '+select('.scroller').parentElement.className
 }))
 }
 }finally{await b.close()}
})()
