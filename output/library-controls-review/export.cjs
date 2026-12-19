const {chromium}=require('playwright'),path=require('path'),fs=require('fs')
;(async()=>{
let b=await chromium.launch({channel:'chrome',args:['--disable-gpu']})
try{
const p=await b.newPage({viewport:{width:1840,height:1180},deviceScaleFactor:1.55,reducedMotion:'reduce'})
await p.goto('file://'+path.resolve('index.html'))
await p.evaluate(()=>document.fonts.ready)
await p.addStyleTag({content:`body{padding:0}header,.caption,.help,.trip,#audit,#evidence,details{display:none}#board{position:absolute;left:0;top:0;width:1660px;visibility:hidden}#gallery{padding:38px 52px;width:1840px}#gallery h1{font-size:52px;margin:12px 0 8px}#gallery h2{margin:24px 0 10px;font-size:23px}#gallery .frames{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:18px 28px}#gallery .four{grid-template-columns:repeat(4,minmax(0,1fr))}#gallery .frame{display:block}#gallery p{font-size:19px;max-width:145ch}#gallery h3{margin:0 0 8px;font-size:18px}#gallery h3 span{font-size:16px}#gallery footer{font-size:16px;color:#535650;margin-top:22px;border-top:1px solid #c5c6bb;padding-top:14px}`})
for(let [file,d,h,sub,states] of [
 ['android',0,'Shelves stay beside Search','The eye changes between Hide and Show. The field stays centered and the rail stays put. Filters and Sort get separate targets.',[0,2]],
 ['iphone',1,'One eye before Downloads','Keep Search in the glass tabs. Preserve the same toolbar circle across both states and every text size.',[0,2]],
 ['android-options',0,'Quick actions and docked Filters','Open the menu directly under •••. Keep Sort and display in reach. Wrap the grid heading first when the filter dock opens.',[3,5]],
 ['iphone-options',1,'Keep quick actions in reach','The anchored menu preserves Local actions. The smaller iPhone example uses a server and enlarged text.',[3,6]],
 ['android-access',0,'Landscape at larger text sizes','Keep the eye fixed through grid scrolling and large text. The 160% example uses the long comic order.',[4,6]],
 ['iphone-filters',1,'Separate the query from the order','Filters keep their own count and removal actions. Date added stays in effect. The minimized glass tabs keep Search accessible.',[5,4]]
]){
 await p.evaluate(({file,d,h,sub})=>{
 document.querySelector('#gallery')?.remove()
 document.body.insertAdjacentHTML('beforeend',`<div id="gallery"><div class="mast"><b>yabai</b> <span>Loop &nbsp; / &nbsp; Library</span> ${d?'iPhone · Portrait':'Android tablet · Landscape'} &nbsp; / &nbsp; Design proposal</div><h1>${h}</h1><p>${sub}</p><div style="height:25px"></div><div class="frames ${d?'four':''}"></div><footer>Native images from the Loop acceptance gallery. Current reconstructions follow source behavior. Proposed screens use sample books and controls. &nbsp; / &nbsp; Design only</footer></div>`)
 iphone=!!d
 },{file,d,h,sub})
 for(const n of states){
 await p.evaluate(n=>{show(Object.keys(modes)[n]);for(const article of deck.children){const c=article.cloneNode(true);document.querySelector('.frames').append(c);const screen=c.querySelector('.phone');screen.style.zoom=c.clientWidth/parseFloat(screen.style.width);c.querySelector('h3').firstChild.textContent=Object.keys(modes)[n]}},n)
 }
 await p.evaluate(()=>Promise.all([...document.images].map(im=>im.decode())))
 await p.waitForTimeout(120)
 await p.locator('#gallery').screenshot({path:file+'.png'})
}
await p.evaluate(()=>document.querySelector('#gallery').remove())
await p.addStyleTag({content:'#audit,#examples{display:grid}#audit{display:block}#examples{padding:32px}'})
await p.locator('#examples').screenshot({path:'themes.png'})
}finally{await b.close()}
})()
