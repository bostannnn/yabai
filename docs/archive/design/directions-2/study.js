'use strict';
const $=(s,d=document)=>d.querySelector(s), $$=(s,d=document)=>Array.from(d.querySelectorAll(s))
const names={sea:'Tide Atlas',ink:'Panel Break',pop:'Capsule Club'}
const directions=Object.keys(names), pages=['library','details','journal']
const all=books.map(b=>b.id), get=id=>books[id-1], num=n=>String(n).padStart(2,'0')
const order=[3,7,5,20,8,2,9,11,1,6,4,12,10,14,19,17,13,16,15,18,...all.slice(20)]
const art=b=>b.cover.startsWith('data:')?b.cover:'../../../design/loop-system/screens/base/'+b.cover
const pos=id=>Math.round(get(id).percent*get(id).pages/100)
const status=id=>({PAUSED:'Paused',ABANDONED:'Abandoned',READING:'In progress',READ:'Finished'})[get(id).status]||'Unread'
const groups=['All titles','In progress','Finished','Unread','Saved','Paused','Abandoned']
const sample=[
 [2,3,1,23,32,8],[3,5,106,141,56,22],[4,2,268,292,39,21],[5,11,307,331,41,17],
 [6,9,61,79,25,10],[7,2,293,318,44,19],[8,3,24,64,62,20],[9,20,225,249,29,12],
 [10,5,142,179,73,21],[11,1,390,412,32,18],[12,3,65,112,65,16],[13,11,332,356,42,11],
 [14,9,80,104,38,10],[15,5,180,226,74,22],[16,3,113,144,55,21],[17,20,250,271,37,8],
 [18,3,145,167,40,19],[19,3,168,196,48,20]]
const months=['November','December']
const data=[[[1,4,1,29,47,19],[3,14,248,298,80,8],[5,3,1,1,3,7],[7,1,311,354,58,18],[10,9,1,60,90,9],[13,2,228,267,59,12],[16,1,355,389,53,20],[18,11,273,306,55,21],[23,20,172,224,91,14],[26,5,72,105,45,21],[29,4,30,55,32,9]],sample]
const range=(n)=>Array.from({length:n},(_,i)=>i)
const time=m=>m>=60?Math.floor(m/60)+'h '+num(m%60)+'m':m+'m'
const sum=(list,fn)=>list.reduce((v,r)=>v+fn(r),0)
const short=(m)=>months[m].slice(0,3)
const stamp=(id)=>'YB–'+String(id).padStart(3,'0')
const label=(s)=>`<span class="label">${s}</span>`
const text=(s)=>String(s).replaceAll('&','&amp;').replaceAll('"','&quot;').replaceAll('<','&lt;')
Object.assign(icons,{
 compare:'M3 4h7v16H3ZM14 4h7v16h-7Z',zoom:'M3 9V3h6m6 0h6v6m0 6v6h-6m-6 0H3v-6',reset:icons.redo,
 filter:'M3 6h18M6 12h12m-9 6h6',sort:'M4 6h11M4 12h8M4 18h5M18 5v14l-3-3m3 3 3-3',
 journal:'M5 3h15v18H5zM3 8h4m-4 8h4m3-8h6m-6 4h4',heart:'M12 21 3.8 13A5.7 5.7 0 0 1 12 5a5.7 5.7 0 0 1 8.2 8Z',
 phone:'M7 2h10q2 0 2 2v16q0 2-2 2H7q-2 0-2-2V4q0-2 2-2ZM10 18h4',pad:'M4 4h16q2 0 2 2v12q0 2-2 2H4q-2 0-2-2V6q0-2 2-2ZM10 17h4',expand:'M6 9l6 6 6-6',
 gear:'M2 7h3m4 0h13M2 17h13m4 0h3M5 5h4v4H5zm10 10h4v4h-4z',
 audio:'M3 9v6m4-10v14m5-16v18m5-14v10m4-8v6',stack:'M2 8l10-5 10 5-10 5ZM2 12l10 5 10-5M2 16l10 5 10-5',
 back:'M4 12h16M4 12l7 7M4 12l7-7',tick:'M4 13l5 5L20 6',clock:'M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0M12 6v6l4 2'})
function icon(k,n=21,fill=false){return `<svg aria-hidden="true" width="${n}" height="${n}" viewBox="0 0 24 24" fill="${fill?'currentColor':'none'}" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round"><path d="${icons[k]}"/></svg>`}
const btn=(a,html,cl='',aria='',extra='')=>`<button type="button" class="${cl}" data-a="${a}" ${aria?'aria-label="'+text(aria)+'"':''} ${extra}>${html}</button>`
const ib=(a,k,title,on=false)=>btn(a,icon(k,22,on),'ib'+(on?' active':''),title)
const cover=(id,c='')=>`<span class="jacket ${c}" style="--cloth:${get(id).colours.cloth}"><img draggable="false" alt="" src="${art(get(id))}"></span>`
const openCover=(id,c='')=>btn('book:'+id,cover(id),'openCover '+c,get(id).title)
const mark=(id)=>`<span class="meter"><i style="width:${get(id).percent}%"></i></span>`
const readingText=id=>pos(id)===get(id).pages?'Read again':pos(id)?'Continue reading':'Start reading'
const saved=id=>state.saved.includes(id)
const saveButton=id=>ib('save:'+id,'save',saved(id)?'Remove from saved':'Save book',saved(id))
const pageText=id=>pos(id)?'Page '+pos(id)+' of '+get(id).pages:get(id).pages+' pages'
function initial(){
 return {page:'library',from:'library',id:3,current:3,month:1,day:19,filter:0,shelf:1,sort:0,small:false,saved:[7,8,9,16,22],ratings:{},popup:'',query:'',reader:0,scroll:{},ret:[],issue:0,night:false,ticket:false,tab:0,roll:0,logOpen:false}
}
let state=initial(), direction='sea',pad=false,compare=false,zoom=false
const url=new URLSearchParams(location.hash.slice(1))
if(directions.includes(url.get('dir')))direction=url.get('dir')
if(pages.includes(url.get('page')))state.page=url.get('page')
pad=url.get('device')==='pad'
compare=url.has('compare')||(!location.hash&&innerWidth>=1060)
if(all.includes(+url.get('id')))state.id=+url.get('id')
if(all.includes(+url.get('current')))state.current=+url.get('current')
function navigation(d){
 const tabs=[['library','home','Library'],['saved','save','Saved'],['journal','journal','Journal'],['search','search','Search']]
 const rail=pad?`<span class="emblem">${icon(({sea:'compass',ink:'zap',pop:'orb'})[d],32)}</span>`:''
 return `<nav>${rail}${tabs.map(([a,k,t])=>btn(a,icon(k,22)+'<span>'+t+'</span>',a===state.page&&!state.popup||state.popup===a?'selected':'')).join('')}</nav>`
}
const head=(title)=>`<div class="top">${title}<div>${ib('saved','save','Saved books')}${ib('search','search','Search library')}</div></div>`
function matches(id,f){
 return !f || (f===4?saved(id):status(id)===groups[f])
}
function catalog(){
 const a=order.filter(i=>matches(i,state.filter))
 if(state.sort===1)a.sort((x,y)=>get(x).title.localeCompare(get(y).title))
 if(state.sort===2)a.sort((x,y)=>get(y).percent-get(x).percent)
 if(state.sort===3)a.sort((x,y)=>get(x).pages-get(y).pages)
 return a
}
const sortNames=['Shelf order','Title','Progress','Pages']
function titleRow(ids,word=''){
 return `<div class="titleRow"><h2>${word||groups[state.filter]} <sup>${ids.length}</sup></h2><div>${ib('filters','filter','Filter titles',!!state.filter)}${ib('sort','sort','Sort and display',!!state.sort)}</div></div>`
}
function gridTile(id){
 const b=get(id)
 return btn('book:'+id,cover(id)+(b.percent&&b.percent<100?mark(id):'')+`<b>${b.title}</b><small>${b.percent===100?'Finished':b.percent?b.percent+'% read':b.author}</small>`,'tile',b.title+' · '+status(id))
}
const grid=ids=>`<div class="grid ${state.small?'dense':''}">${ids.map(gridTile).join('')}</div>`
function row(id,more=''){
 const b=get(id)
 return btn('book:'+id,cover(id)+`<span><b>${b.title}</b><small>${more||b.author}</small></span>`+icon('right',17),'bookRow')
}
function sessions(id){
 return data.flatMap((list,m)=>list.filter(r=>r[1]===id).map(r=>[...r,m])).reverse()
}
function logInfo(){
 const list=data[state.month],m=months[state.month]
 const minutes=sum(list,r=>r[4]), count=sum(list,r=>r[3]-r[2]+1)
 const titles=[...new Set(list.map(r=>r[1]))].map(id=>({id,t:sum(list.filter(r=>r[1]===id),r=>r[4])})).sort((a,b)=>b.t-a.t)
 return {list,m,minutes,count,titles}
}
function searchResults(){
 const q=state.query.toLocaleLowerCase().trim()
 return order.filter(id=>[get(id).title,get(id).author,...get(id).genres].join(' ').toLocaleLowerCase().includes(q)).map(id=>row(id)).join('')||'<p>No matching books.</p>'
}
function panel(){
 const p=state.popup
 if(!p)return ''
 const choices=(a,list,v)=>list.map((s,i)=>btn(a+':'+i,s+(v===i?icon('tick'):''),'option')).join('')
 let body='',title=''
 if(p==='search'){title='Search';body=`<input type="search" placeholder="Book, author or genre" aria-label="Search books" value="${text(state.query)}"><div class="results">${searchResults()}</div>`}
 if(p==='catalog'){title='Book index';body=titleRow(catalog())+grid(catalog())}
 if(p==='saved'){title='Saved';body=state.saved.map(i=>row(i)).join('')||'<p>Use the bookmark in book details to save a title.</p>'}
 if(p==='filters'){title='Filter titles';body=choices('filter',groups,state.filter)}
 if(p==='sort'){title='Sort by';body=choices('order',sortNames,state.sort)+btn('dense','Compact grid'+icon(state.small?'tick':'grid'),'option')}
 if(p==='reader'){
 const b=get(state.id),spot=state.reader
 title='Reader preview'
 body=`<div class="reader">${label(b.title)}<h2>${spot===1?'The beginning':'Page '+spot}</h2>
 <p>${spot%2?'By the time the light reached the far wall, the house had fallen silent. A key lay on the windowsill, small and bright against the dark wood.':'When I arrived in the late afternoon, the windows were open. Across the road a little boy was teaching his sister to ride a bicycle.'}</p>
 <p>${spot%2?'I turned it over in my hand. Someone had written a number on the back in blue ink.':'She rode to the end of the lane and back, laughing all the way. At the gate he let go.'}</p>
 <div class="stats">${btn('leaf:-1',icon('left'),'ib','Previous page',spot<=1?'disabled':'')}${spot} / ${b.pages}${btn('leaf:1',icon('right'),'ib','Next page',spot>=b.pages?'disabled':'')}</div></div>`
 }
 return `<div class="shade" data-a="close"></div><div class="sheet" role="dialog" aria-modal="true" aria-label="${title}"><div class="top"><h2>${title}</h2>${ib('close','close','Close')}</div>${body}</div>`
}
function remember(){
 for(const el of $$('[data-scroll]'))state.scroll[el.dataset.scroll]=[el.scrollLeft,el.scrollTop]
 const island=$('.landed')
 if(island)state.scroll.port=[island.offsetLeft,island.offsetTop]
}
function navigate(page){
 state.popup=''
 state.ret=[]
 if(page==='details') {
   if(state.page!=='details'){state.from=state.page;state.id=state.current}
 }else state.from=page
 state.tab=0;state.page=page
 state.scroll={}
}
function scaleOf(el){
 const f=el.closest('.frame')
 return f.getBoundingClientRect().width/f.offsetWidth
}
// Carry the selected jacket into the spread. Measure inside each scaled artboard.
function moveCover(button,cmd){
 const returning=cmd==='back'
 const src=returning?$('.lead .jacket',button.closest('.frame')):$('.jacket',button)
 const id=state.id
 const start=src?.getBoundingClientRect()
 dispatch(cmd)
 if(!start||matchMedia('(prefers-reduced-motion: reduce)').matches)return
 const frame=$('.frame.'+direction)
 const bounds=frame.getBoundingClientRect()
 const targets=returning?$$('[data-a="book:'+id+'"] .jacket',frame):$$('.lead .jacket',frame)
 $('.view',frame).getAnimations().forEach(a=>a.finish())
 const end=targets.find(el=>{
   const r=el.getBoundingClientRect()
   return r.top>=bounds.top&&r.bottom<=bounds.bottom&&r.left>=bounds.left&&r.right<=bounds.right
 })
 if(!end||start.bottom<bounds.top||start.top>bounds.bottom)return
 const r=end.getBoundingClientRect(),s=scaleOf(end)
 const clone=end.cloneNode(true)
 Object.assign(clone.style,{pointerEvents:'none',position:'absolute',zIndex:4,width:r.width/s+'px',left:(r.left-bounds.left)/s+'px',top:(r.top-bounds.top)/s+'px',transformOrigin:'top left'})
 end.style.visibility='hidden'
 frame.append(clone)
 const from='translate('+(start.left-r.left)/s+'px,'+(start.top-r.top)/s+'px) scale('+start.width/r.width+')'
 clone.animate([{transform:from},{transform:'none'}],{duration:380,easing:'cubic-bezier(.18,.75,.22,1)'}).finished.then(()=>{end.style.visibility='';clone.remove()})
}
function render(reason=''){
 const dirs=compare?directions:[direction]
 const stage=$('#stage')
 stage.className=(pad?'tablet':'handset')+(compare?' compare':'')+(zoom?' full':'')
 stage.innerHTML=dirs.map(d=>`<div class="unit">${compare?btn('pick:'+d,names[d]+icon('zoom',14),'pick'):''}
 <div class="wrap"><div class="frame ${d} ${pad?'pad':'phone'}" data-style="${d}" data-view="${state.page}" data-night="${state.night}">
 <div class="surface" ${state.popup?'inert':''}>${!pad?statusBar:''}
 ${state.page==='details'?'':navigation(d)}
 <div class="view">${({library,details,journal})[state.page](d)}</div></div>${panel()}${pad?'':'<i class="homebar"></i>'}
 </div></div></div>`).join('')
 if(!reason||['book','back','journal','library','direction','page','device','month','visit'].includes(reason))stage.classList.add('appear')
 for(const e of $$('[data-scroll]')){
   const xy=state.scroll[e.dataset.scroll]
   if(xy){e.scrollTop=xy[1];e.scrollLeft=xy[0]}
 }
 
 stage.dataset.event=reason
 if(state.popup) {
   const frame=$('.frame.'+direction)||$('.frame')
   $('input,.sheet .top button',frame)?.focus({preventScroll:true})
   if(state.popup==='search')$('input',frame).focus({preventScroll:true})
 }
 for(const key of ['device','dir','page','tool']){
   const v={device:pad?'pad':'phone',dir:compare?'':direction,page:state.page}[key]
   for(const e of $$('[data-'+key+']'))e.setAttribute('aria-pressed',String(key==='tool'?(e.dataset.tool==='compare'?compare:e.dataset.tool==='zoom'?zoom:false):e.dataset[key]===v))
 }
 showHint()
 const u=new URLSearchParams({dir:direction,device:pad?'pad':'phone',page:state.page,id:state.id,current:state.current})
 if(compare)u.set('compare','1')
 try{history.replaceState(null,'','#'+u)}catch{}
 fit()
 alignMap(reason)
}
function fit(){
 const stage=$('#stage'),w=pad?1280:390,h=pad?800:844
 const narrow=innerWidth<690,cols=compare&&!pad&&!narrow?3:1
 const available=Math.max(280,innerWidth-(narrow?12:32)-(cols-1)*16)
 const height=Math.max(480,innerHeight-stage.offsetTop-(narrow?14:44)-(compare?38:0))
 const scale=zoom?1:Math.min(available/cols/w,compare&&pad?1:height/h,1.3)
 stage.style.setProperty('--s',scale)
 stage.style.setProperty('--cols',cols)
 stage.style.setProperty('--w',w*scale+'px')
 stage.style.setProperty('--h',h*scale+'px')
}
for(const button of $$('[data-tool]'))button.innerHTML=icon(button.dataset.tool,17)+(button.dataset.tool==='compare'?'Compare':'')
for(const button of $$('[data-device]'))button.insertAdjacentHTML('afterbegin',icon(button.dataset.device,17))
document.addEventListener('input',e=>{
 if(!e.target.matches('.sheet input'))return
 state.query=e.target.value
 for(const i of $$('.sheet input'))if(i!==e.target)i.value=state.query
 for(const box of $$('.results'))box.innerHTML=searchResults()
})
document.addEventListener('click',e=>{
 const b=e.target.closest('button,[data-a]')
 if(!b||ignore&&e.detail)return
 const {dir,page,device,tool,a}=b.dataset
 if(a&&!a.startsWith('pick:')){
   direction=b.closest('.frame').dataset.style
   if(a.startsWith('book:')||a==='back')moveCover(b,a)
   else dispatch(a)
   return
 }
 remember()
 if(dir||a){
   direction=dir||a.split(':')[1];compare=false;state.scroll={}
 }else if(page)navigate(page)
 else if(device){pad=device==='pad';state.scroll={}}
 else if(tool==='reset'){state=initial();zoom=false}
 else if(tool==='compare'){compare=!compare;zoom=false;state.scroll={}}
 else if(tool==='zoom')zoom=!zoom
 render(dir?'direction':page?'page':device?'device':'')
})

// Side trips — the three editions share book, filter and session selections.
Object.assign(icons,{
 compass:'M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0M16 8l-3 6-5 2 3-6z',
 zap:'M14 2 3 14h7l-1 8 12-13h-8z',orb:'M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0M4 16l16-8M7 10l1-2',
 moon:'M19 17A9 9 0 0 1 9 4a9 9 0 1 0 10 13Z',sun:'M17 12a5 5 0 1 1-10 0 5 5 0 1 1 10 0M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1 1m12 12 1 1M5 19l1-1M18 6l1-1'
})
const motion=()=>!matchMedia('(prefers-reduced-motion: reduce)').matches
const wrap=(idx,length)=>(idx+length)%length
const session=()=>data[state.month].find(r=>r[0]===state.day)||data[state.month].at(-1)
const recent=()=>[...data[state.month]].reverse()
const sentence=r=>`${short(state.month)} ${r[0]} · pp. ${r[2]}–${r[3]} · ${time(r[4])}`
const progress=id=>get(id).percent===100?'Finished':get(id).percent?pageText(id):get(id).pages+' pages'
const controls=()=>`<div class="ctrl">${ib('catalog','grid','All books')}${ib('filters','filter','Filter titles',!!state.filter)}</div>`
const monthButton=()=>btn('month',months[state.month]+' 2026 '+icon('swap',17),'monthSwitch','Switch month')
const bookTitle=id=>`<h1>${get(id).title}</h1><p>${get(id).author}</p>`
const readBtn=id=>btn('read:'+id,readingText(id)+icon('next'),'go')
const currentBook=()=>catalog().includes(state.current)?state.current:catalog()[0]
const rating=id=>`<div class="rating"><b>My rating</b><div>${range(5).map(k=>{
 const on=k<(state.ratings[id]??get(id).rating)
 return btn('rate:'+(k+1),icon('star',23,on),on?'rated':'',k+1+' stars')
}).join('')}</div></div>`
const logEntry=r=>btn('visit:'+r[6]+':'+r[0],`<b>${short(r[6])} ${r[0]}</b><span>pp. ${r[2]}–${r[3]}</span>${time(r[4])}${icon('right',16)}`,'entry')
function endpaper(id){
 const b=get(id),logs=sessions(id)
 return `<div class="endpaper"><div class="metadata">${b.genres.join(' / ')} · ${b.year} · ${b.format}</div>
 ${rating(id)}<div class="logHead"><h2>Reading log</h2>${time(sum(logs,r=>r[4]))}</div>
 ${logs.length?logs.map(logEntry).join(''):'<p>No sessions this November or December.</p>'}
 <h2>Explore more</h2><div class="strip" data-scroll="related">${order.filter(i=>i!==id).slice(0,7).map(gridTile).join('')}</div></div>`
}
const backBar=(id,word)=>`<div class="backBar">${ib('back','back','Go back')}${word}${saveButton(id)}</div>`
const stats=()=>{const {count,minutes,list}=logInfo();return `${time(minutes)} · ${count} pages · ${list.length} sessions`}
function library(d){
 if(!catalog().length)return `<div class="zero"><h1>No matching books</h1>${btn('filter:0','Clear filter','go')}</div>`
 return ({sea:()=>atlas(false),ink:()=>comic(false),pop:machine})[d]()
}
function details(d){return ({sea:logbook,ink:poster,pop:prize})[d](state.id)}
function journal(d){return ({sea:()=>atlas(true),ink:()=>comic(true),pop:printer})[d]()}
function showHint(){
 const copy={
 sea:['Drag across the water. Choose an island, then tap it again to open its book.','Switch the light or follow a dated entry to the voyage.','Pick a flag along the route or step between days.'],
 ink:['Swipe the page or use the arrows. Tap any panel to open the book.','Tap the jacket to flip between the front and back.','Turn the page to see earlier reading sessions.'],
 pop:['Turn the dial for a surprise, or choose a capsule through the glass.','Peel the label to see the other side.','Print a receipt for the other month or tap a line to revisit a book.']}
 $('#hint').textContent=compare?'Try dragging the map, swiping a comic page or turning the dial. Select a heading to focus.':copy[direction][pages.indexOf(state.page)]
}
// A hand-drawn chart. Each island is positioned in the same coordinate system as its route.
const svg=(vb,body,cls='')=>`<svg class="${cls}" aria-hidden="true" viewBox="${vb}" xmlns="http://www.w3.org/2000/svg">${body}</svg>`
const tree=(x,y,s)=>`<g transform="translate(${x} ${y}) scale(${s})"><path d="M0 0v-17" stroke="#674e30" stroke-width="2"/><path d="M-9-5-4-15-7-14 0-33 7-14 4-15 9-5Z" fill="#184e48"/><path d="M0-33V-5H-9L-4-15H-7Z" fill="#36866e"/></g>`
const beacon=`<path fill="#fff6d3" d="M-8 1-5-35H5L8 1Z"/><path fill="#da472d" d="M-6-24H6L7-12H-7ZM-7-37V-40L0-46 7-40V-37Z"/><path d="M-8-35H8M0-46V-50M-4-33V-40H4V-33M0-7V0" fill="none" stroke="#193f48" stroke-width="2"/><rect x="-2.7" y="-39" width="5.4" height="4" fill="#ffc85b"/>`
function island(i){
 const path='M8 127Q9 118 26 112T50 100L83 101Q106 95 120 102L148 107Q166 105 170 120L184 130Q180 140 151 141T103 151L51 147Q13 142 8 127Z'
 return svg('0 0 192 172',`<path d="${path}" fill="none" stroke="#c1fcda" opacity=".34" stroke-width="22"/>
 <path d="${path}" fill="#986e44" transform="translate(0 6)" stroke="#fffae1" stroke-width="3"/>
 <path d="${path}" fill="#ffdb92"/><path d="M16 120Q43 95 59 103L109 98 152 108Q183 122 152 130L96 141 49 136Z" fill="${['#a8c976','#94b664','#ced16f'][i%3]}"/>
 <path d="M91 141q40 0 63-17L76 109 45 119Z" fill="#364b39" opacity=".26"/>
 ${tree(34,116,.83)}${tree(20,126,.64)}${tree(48,128,.55)}${tree(165,127,.51)}
 <g transform="translate(148 119)">${i%2===0?beacon:tree(1,2,1.3)}</g>
 <path d="m88 145 6 16h10l-6-17" fill="#ae6b3d" stroke="#624e30"/><path d="m89 149 10-1m-8 5 10-1m-8 5 10-1" stroke="#f6db98"/>`,'isle')
}
const ship=()=>svg('0 0 68 64',`<ellipse cx="34" cy="58" rx="26" ry="3" fill="#dcfff6" opacity=".65"/><path d="M34 5V51" stroke="#173746" stroke-width="2"/><path fill="#fff6d2" d="M32 10Q11 38 6 43L32 46ZM36 15 59 44 36 42Z"/><path d="M35 3 51 9 35 13ZM9 47Q35 53 64 46L55 56H19Z" fill="#e54527"/><path d="M14 52 60 51 55 58H20Z" fill="#214457"/>`,'boat')
const rose=()=>svg('0 0 100 100',`<g fill="none" stroke="currentColor"><circle cx="50" cy="50" r="32"/><circle cx="50" cy="50" r="38" stroke-dasharray="1 4"/>${range(8).map(i=>`<g transform="rotate(${45*i} 50 50)"><path d="M45 50 50 ${i%2?24:5} 55 50" fill="#ffefc2"/><path d="M45 50H50V${i%2?24:5}Z" fill="${i===0?'#cc4924':'currentColor'}"/></g>`).join('')}</g>`,'rose')
const illumination=()=>ib('night',state.night?'sun':'moon',state.night?'Day chart':'Night chart')
function atlas(log){
 const rows=log?data[state.month]:catalog(), selected=log?rows.indexOf(session()):rows.indexOf(currentBook())
 const id=log?session()[1]:currentBook(), b=get(id)
 const step=pad?252:168, gutter=pad?420:196,h=pad?636:398, w=2*gutter+(rows.length-1)*step
 const pts=rows.map((r,i)=>({x:gutter+i*step,y:Math.round(h*(i%2?.31:.62)),id:log?r[1]:r}))
 const path=pts.map(({x,y},i)=>i?`C${x-step*.45} ${pts[i-1].y+60} ${x-step*.62} ${y+60} ${x} ${y+60}`:`M${x} ${y+60}`).join(' ')
 return `<div class="atlas"><div class="atlasTop"><h1>${log?'Voyages':'Tide Atlas'}</h1>${log?monthButton():controls()}${illumination()}</div>
 <div class="ocean" data-pan data-scroll="ocean"><div class="seaPaper" style="width:${w}px;height:${h}px">
 ${rose()}${svg('0 0 '+w+' '+h,`<path d="${path}" fill="none" stroke="currentColor" stroke-width="2.4" stroke-dasharray="4 7" stroke-linecap="round"/>`,'route')}
 ${pts.map(({x,y,id:i},k)=>{
 const active=k===selected,cmd=active?'book:'+i:log?'day:'+rows[k][0]:'cue:'+i
 return `<div class="port ${active?'landed':''}" style="left:${x}px;top:${y}px">${btn(cmd,island(k)+cover(i)+`<span class="flag">${log?short(state.month)+' '+rows[k][0]:num(k+1)}</span>`,'land',get(i).title+(log?' · '+sentence(rows[k]):''))}${active?ship():''}</div>`
 }).join('')}
 </div></div>
 <section class="manifest" data-scroll="manifest">
 <div class="steps">${ib('sail:-1','left','Previous port')}${label((log?'Day '+state.day+' / '+short(state.month):groups[state.filter]+' · '+num(selected+1)+' / '+num(rows.length)))}${ib('sail:1','right','Next port')}</div>
 ${btn('book:'+id,`<div>${bookTitle(id)}<small>${log?sentence(session()):progress(id)}</small></div>${icon('next',26)}`,'manifestTitle')}
 ${pad?`<div class="captain">${log?stats():b.genres.join(' · ')+' · '+b.year}${mark(id)}${readBtn(id)}
 <h2>${log?'Ship’s log':'Ports of call'}</h2>${log?recent().map(r=>row(r[1],sentence(r))).join(''):rows.map(i=>row(i,progress(i))).join('')}</div>`:''}
 </section></div>`
}
function alignMap(reason){
 for(const el of $$('.ocean')){
   const points=$$('.port',el),active=$('.landed',el)
   const offset=pad?215:80
   const shift=points.length<2?0:active===points[0]?offset:active===points.at(-1)?-offset:0
   const dest=active.offsetLeft-el.clientWidth/2+shift
   const start=state.scroll.ocean?.[0]
   if(motion()&&['sail','cue','day'].includes(reason)&&state.scroll.port&&Math.abs(start-dest)<el.clientWidth*1.25){
     const [x,y]=state.scroll.port,dx=x-active.offsetLeft,dy=y-active.offsetTop
     el.scrollLeft=start;el.scrollTo({left:dest,behavior:'smooth'})
     if(dx&&Math.abs(dx)<el.clientWidth){
       const boat=$('.boat',active)
       const travel=[1,.72,.44,.17,0].map(t=>({
         translate:(dx*t/1.16)+'px '+((dy*t*t*(3-2*t)+Math.sin(Math.PI*t)*21)/1.16)+'px'
       }))
       boat.animate(travel,{duration:680,easing:'ease-in-out'})
     }
   }else if(['save','close','search','saved','catalog','night','filters','sort','back'].includes(reason)&&state.scroll.ocean)el.scrollLeft=state.scroll.ocean[0]
   else el.scrollLeft=dest
 }
}
function logbook(id){
 const b=get(id)
 return `<div class="scroll seaDetails" data-scroll="details">${backBar(id,btn('night',icon(state.night?'sun':'moon')+' Passage '+num(id),'lightSwitch'))}
 <div class="folio"><section class="lead">
 <div class="bay">${rose()}${island(0)}${cover(id)}${ship()}</div>
 <div class="voyage">${bookTitle(id)}<div class="progressCaption">${progress(id)}<b>${b.percent}%</b></div>
 <div class="nautical">${mark(id)}<i style="left:${b.percent}%">${icon('compass',22)}</i></div>${readBtn(id)}</div></section>${endpaper(id)}</div></div>`
}

// Printed action panels. The focus lines are laid out around each actual book.
function rays(n){
 return svg('0 0 300 300',range(n).map(i=>{
 const t=i*360/n,r=42+(i*37)%85
 return `<path transform="rotate(${t},150,150)" d="M${146-i%7} -84L150 ${150-r} 154 -84Z" fill="currentColor"/>`
 }).join(''),'rays')
}
const burst=s=>`<span class="burst"><b>${s}</b></span>`
const comicLogo=()=>`<div class="logoInk">Yabai<span>!</span></div>`
function comic(log){
 const rows=log?recent():catalog(),per=pad?6:4,issues=Math.ceil(rows.length/per)
 const issue=log?Math.floor(rows.findIndex(r=>r[0]===state.day)/per):Math.floor(rows.indexOf(currentBook())/per)
 const group=rows.slice(issue*per,(issue+1)*per)
 return `<div class="comic">
 <div class="inkhead">${comicLogo()}${log?monthButton():controls()}</div>
 <div class="issueLine">${log?stats():groups[state.filter]+' / '+rows.length+' books'}<b>${log?'JOURNAL':'LIBRARY'}</b></div>
 <section class="panels count${group.length}" data-swipe>
 ${group.map((r,i)=>{
   const id=log?r[1]:r,b=get(id),hero=i===0
   const sticker=log?num(r[0])+' '+short(state.month):b.percent===100?'DONE!':b.percent?b.percent+'%':'NEW!'
   const caption=log?time(r[4])+' · '+(r[3]-r[2]+1)+' pages':hero?b.author:b.title
   return btn('book:'+id,`<div class="inkart">${i===0||i===2||i===4?rays(hero?70:40):'<i class="speed"></i>'}${cover(id)}</div>
   ${hero?`<div class="shout"><strong>${b.title}</strong><small>${caption}</small></div>${burst(sticker)}`:`<span class="corner">${sticker}</span><b class="caption">${caption}</b>`}`,'panel p'+i+(log&&r[0]===state.day?' pickedPanel':''),b.title+(log?' · '+sentence(r):''))
 }).join('')}</section>
 <div class="steps">${ib('turn:-1','prev','Previous page')}${label('Page '+num(issue+1)+' / '+num(issues))}${ib('turn:1','next','Next page')}</div></div>`
}
function poster(id){
 const b=get(id)
 return `<div class="poster scroll" data-scroll="details">${backBar(id,comicLogo())}
 <div class="folio"><section class="lead">
 ${btn('flip',`${rays(75)}${state.tab?`<div class="bio"><strong>${b.year} / ${b.format}</strong>${b.genres.join(' + ')}<em>${b.moods.join(' · ')}</em></div>`:cover(id)}${burst(b.percent?b.percent+'%':b.format)}<span class="corner">${icon('swap',16)} FLIP</span>`,'splash','Flip cover')}
 <div class="posterTitle">${bookTitle(id)}<small>${progress(id)}</small>${readBtn(id)}</div></section>${endpaper(id)}</div></div>`
}
// Capsule shells, clear tops and an inset book. All draws use the current filter.
const candy=['#f95c6b','#64b6ff','#ffd44d','#b2ee91','#b5a2ff','#ff9fcc','#68ddbf']
const ball=(id,k)=>`<span class="ball" style="--c:${candy[k%candy.length]};--tilt:${(k*43%51)-25}deg">${cover(id)}</span>`
const bolts=()=>'<i class="bolt"></i><i class="bolt"></i>'
const logoPop=()=>`<span class="popLogo">Capsule<span>Club</span></span>`
function machine(){
 const ids=catalog(),id=currentBook(),numBalls=pad?15:10
 const pool=range(Math.min(ids.length,numBalls)).map(i=>ids[wrap(ids.indexOf(id)+i,ids.length)])
 const positions=pad?[[47,79],[12,80],[29,82],[66,82],[86,80],[20,57],[39,57],[58,59],[78,57],[10,32],[29,35],[48,34],[68,34],[87,34],[41,12]]:
 [[45,78],[17,79],[74,79],[88,51],[60,53],[30,53],[7,38],[42,26],[69,24],[19,12]]
 return `<div class="popLibrary"><div class="machine"><div class="crown">${logoPop()}${controls()}</div>
 <div class="glass"><div class="tank">${pool.map((i,k)=>btn('drop:'+i,ball(i,k),'capsule',get(i).title,`style="left:${positions[k][0]}%;top:${positions[k][1]}%;z-index:${numBalls-k}"`)).reverse().join('')}</div>
 <span class="sticker">${num(ids.length)}<small>BOOK${ids.length===1?'':'S'}</small></span></div>
 <div class="fascia">${bolts()}<div class="knobInfo">${label('YB / 02')}<strong>Pick one</strong>${btn('filters',groups[state.filter]+icon('down',15),'selection')}</div>
 ${btn('draw','<span class="wheel"><i></i></span>','dial','Turn dial for a random book')}<div class="grille">${'<i></i>'.repeat(6)}</div></div>
 <div class="tray">${btn('book:'+id,cover(id)+`<span><b>${get(id).title}</b><small>${progress(id)}</small></span>${icon('right')}`,'dropped','Open '+get(id).title)}</div></div>
 ${pad?`<div class="showcase scroll" data-scroll="catalog"><div class="winner">${label('Selected book')}${bookTitle(id)}${readBtn(id)}</div>${titleRow(ids)}${grid(ids)}</div>`:''}</div>`
}
function prize(id){
 const b=get(id)
 return `<div class="prize scroll" data-scroll="details">${backBar(id,logoPop())}
 <div class="folio"><section class="lead">
 <div class="blister">${bolts()}${label('Collection / '+num(id))}
 ${btn('flip',`<span class="bubble">${state.tab?`<span class="verso"><b>${b.year}</b>${b.genres.join(' / ')}<small>${b.moods.join(' · ')}</small></span>`:cover(id)}</span><i class="peel">${state.tab?'Front':'Peel'} ${icon('redo',14)}</i>`,'peeler','Peel label')}
 <div class="specimen">${bookTitle(id)}<small>${progress(id)}</small>${mark(id)}${readBtn(id)}</div></div>
 </section>${endpaper(id)}</div></div>`
}
function printer(){
 const {list,m,count,minutes,titles}=logInfo()
 return `<div class="printer scroll" data-scroll="journal">
 <section class="register">${logoPop()}
 <div class="display">${label('Reading journal / 2026')}<h1>${m}</h1><div>${time(minutes)} <span>${count} pp.</span></div></div>
 <div class="printPanel">${bolts()}${btn('month',icon('redo')+' Print '+months[1-state.month],'printButton','Print '+months[1-state.month])}<div class="grille">${'<i></i>'.repeat(5)}</div></div>
 ${pad?`<div class="stickerPack">${titles.slice(0,4).map(({id},k)=>btn('book:'+id,ball(id,k),'bubbleButton',get(id).title)).join('')}</div>`:''}</section>
 <div class="paperSlot"><div class="slot"></div><div class="receipt">
 <h2>Reading receipt</h2>${label(m+' 2026 / '+list.length+' sessions')}
 <div class="receiptLine legend"><span>DATE</span><span>TITLE</span><span>TIME</span></div>
 ${recent().map(r=>btn('book:'+r[1],`<span>${num(r[0])}</span><b>${get(r[1]).title}</b><span>${time(r[4])}</span>`,'receiptLine'+(r[0]===state.day?' selectedLine':''))).join('')}
 <div class="receiptLine total"><b>∑</b><b>${count} pages</b>${time(minutes)}</div>
 <div class="barcode"></div>${label('YB / 26 / '+num(11+state.month))}</div></div></div>`
}
function dispatch(cmd){
 remember()
 const [a,v,w]=cmd.split(':'),n=+v,log=state.page==='journal',ids=catalog()
 let next, jump
 const per=pad?6:4
 if(a==='book'){
   if(state.page==='details')state.ret.push({id:state.id,scroll:state.scroll.details,related:state.scroll.related})
   else state.from=state.page
   state.tab=0;state.id=n;state.page='details';state.popup='';delete state.scroll.details;delete state.scroll.related
 }else if(a==='back'){
   const prev=state.ret.pop()
   if(prev){state.id=prev.id;state.scroll.details=prev.scroll;state.scroll.related=prev.related}
   else state.page=state.from
   state.tab=0
 }else if(a==='library'||a==='journal')navigate(a)
 else if(['saved','search','catalog','sort','filters'].includes(a)){state.popup=a;state.query=''}
 else if(a==='close')state.popup=''
 else if(a==='save')state.saved=saved(n)?state.saved.filter(i=>i!==n):[n,...state.saved]
 else if(a==='rate')state.ratings[state.id]=(state.ratings[state.id]??get(state.id).rating)===n?0:n
 else if(a==='read'){
   state.id=n;state.popup='reader';state.reader=get(n).percent===100?1:pos(n)||1
 }else if(a==='leaf')state.reader+=n
 else if(a==='flip')state.tab=1-state.tab
 else if(a==='night')state.night=!state.night
 else if(a==='month'||a==='visit'){
   state.month=a==='month'?1-state.month:n;state.day=a==='visit'?+w:data[state.month].at(-1)[0];navigate('journal')
 }else if(a==='day')state.day=n
 else if(a==='sail'){
   if(log){const rows=data[state.month];state.day=rows[wrap(rows.indexOf(session())+n,rows.length)][0]}
   else next=ids[wrap(ids.indexOf(currentBook())+n,ids.length)]
 }else if(a==='turn'){
   const seq=log?recent():ids
   if(!seq.length)return
   const issue=log?Math.floor(seq.findIndex(r=>r[0]===state.day)/per):Math.floor(seq.indexOf(currentBook())/per)
   jump=seq[wrap(issue+n,Math.ceil(seq.length/per))*per]
   if(log)state.day=jump[0];else next=jump
 }else if(a==='draw'){
   const available=ids.filter(i=>i!==currentBook())
   next=available[Math.floor(Math.random()*available.length)]||ids[0]
 }else if(a==='drop'||a==='cue')next=n
 else if(a==='filter'||a==='order'||a==='dense'){
   if(a==='dense')state.small=!state.small
   else state[a==='order'?'sort':'filter']=n
   state.popup='';state.scroll={};next=catalog()[0]
 }
 if(next){state.current=state.id=next;delete state.scroll.catalog}
 render(a)
 if(a==='visit'){
   const e=$('.selectedLine')
   if(e){const container=e.closest('.scroll');container.scrollTop=(e.getBoundingClientRect().top-container.getBoundingClientRect().top)/scaleOf(e)-180}
 }
}
let ignore=false,drag=null
document.addEventListener('pointerdown',e=>{
 ignore=false
 const box=e.target.closest('[data-pan],[data-swipe],.dial')
 if(!box)return
 direction=box.closest('.frame').dataset.style
 drag={box,x:e.clientX,y:e.clientY,start:box.scrollLeft,scale:scaleOf(box)}
})
document.addEventListener('pointermove',e=>{
 if(!drag)return
 const {x,y,scale,box,start}=drag,dx=(x-e.clientX)/scale,dy=(y-e.clientY)/scale
 if(Math.hypot(dx,dy)<6&&!ignore)return
 ignore=true
 if(box.hasAttribute('data-pan'))box.scrollLeft=start+dx
 else if(box.hasAttribute('data-swipe')&&motion())box.style.transform='translateX('+Math.max(-45,Math.min(45,-dx/4))+'px)'
 else if(box.matches('.dial')&&motion())$('.wheel',box).style.transform='rotate('+Math.min(260,Math.hypot(dx,dy)*2)+'deg)'
})
document.addEventListener('pointerup',e=>{
 if(!drag)return
 const {box,x,scale}=drag
 drag=null
 box.style.transform=''
 if(box.matches('.dial')){
   $('.wheel',box).style.transform=''
   if(ignore)dispatch('draw')
 }else if(box.hasAttribute('data-swipe')&&Math.abs(x-e.clientX)>32*scale)dispatch('turn:'+(x>e.clientX?1:-1))
})
document.addEventListener('pointercancel',()=>{drag=null;ignore=false})
document.addEventListener('keydown',e=>{
 if(e.key==='Escape'){
   if(state.popup)dispatch('close')
   else if(state.page==='details')dispatch('back')
   else if(zoom){zoom=false;render()}
 }
 if(state.popup||state.page==='details')return
 if(['ArrowRight','ArrowLeft'].includes(e.key))dispatch((direction==='ink'?'turn:':'sail:')+(e.key==='ArrowRight'?1:-1))
})
window.addEventListener('resize',fit)
render()
