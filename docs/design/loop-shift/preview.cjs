// Render both new Library previews from the standalone file in embedded mode.
const {chromium}=require('playwright-core')
const {pathToFileURL}=require('node:url')
const path=require('node:path')
const assert=require('node:assert/strict')
const output=path.resolve(__dirname,'../../../output/directions')
const url=pathToFileURL(path.join(output,'Shift.html')).href
;(async()=>{
 const b=await chromium.launch({channel:'chrome',args:['--disable-gpu']})
 try{
  const p=await b.newPage({viewport:{width:1782,height:932},reducedMotion:'reduce'})
  await p.goto(url)
  await p.waitForFunction(()=>window.studyReady)
  await p.setContent(`<!doctype html><style>
   body{margin:0;background:#27292d;display:flex;align-items:center;justify-content:center;gap:36px;height:932px}
   iframe{border:0;border-radius:46px;box-shadow:0 0 0 6px #060609,0 0 0 7px #65676d,0 18px 34px #06060b55}
   iframe+iframe{border-radius:26px}
   </style><iframe src="${url}?embed&size=0" width="390" height="844"></iframe>
   <iframe src="${url}?embed&size=2" width="1280" height="800"></iframe>`)
  const frames=p.mainFrame().childFrames()
  assert.equal(frames.length,2)
  for(const f of frames){
   await f.waitForFunction(()=>window.studyReady&&document.querySelector('.shift .newBook img')?.naturalWidth)
   await f.evaluate(()=>document.fonts.ready)
   const bounds=await f.locator('.device').boundingBox()
   assert.ok(Math.abs(bounds.width-(await f.evaluate(()=>innerWidth)))<1)
   await f.evaluate(()=>Promise.all([...document.querySelectorAll('.scroller img')].map(img=>img.decode())))
  }
  await p.waitForTimeout(800)
  const file=path.join(output,'Shift-preview.png')
  await p.screenshot({path:file,animations:'disabled'})
  console.log(file,require('node:fs').statSync(file).size)
 }finally{await b.close()}
})().catch(err=>{console.error(err);process.exitCode=1})
