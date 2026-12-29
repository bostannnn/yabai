'use strict';
const $=(s,d=document)=>d.querySelector(s), $$=(s,d=document)=>Array.from(d.querySelectorAll(s))
const names={chrome:'Chrome',liquid:'Liquid',alloy:'Alloy'}
const directions=Object.keys(names), pages=['library','details','journal']
const all=books.map(b=>b.id), get=id=>books[id-1], num=n=>String(n).padStart(2,'0')
const order=[5,3,20,4,9,17,23,30,1,11,12,7,8,14,6,2,19,16,10,18,13,15,21,22,...all.slice(23).filter(i=>i!==30)]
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
 return {page:'library',from:'library',id:5,current:5,month:1,day:19,filter:0,sort:0,small:false,saved:[7,8,9,16,22],ratings:{},popup:'',query:'',reader:0,scroll:{},ret:[],tab:0,metric:0,mode:0,expanded:false}
}
let state=initial(), direction='chrome',pad=false,compare=false,zoom=false
const url=new URLSearchParams(location.hash.slice(1))
if(directions.includes(url.get('dir')))direction=url.get('dir')
if(pages.includes(url.get('page')))state.page=url.get('page')
pad=url.get('device')==='pad'
compare=url.has('compare')||(!location.hash&&innerWidth>=1060)
if(all.includes(+url.get('id')))state.id=+url.get('id')
if(all.includes(+url.get('current')))state.current=+url.get('current')
function navigation(d){
 const tabs=[['library','home','Library'],['saved','save','Saved'],['journal','journal','Journal'],['search','search','Search']]
 const rail=pad?`<span class="emblem">${signature(d,true)}</span>`:''
 return `<nav>${rail}${tabs.map(([a,k,t])=>btn(a,icon(k,22)+'<span>'+t+'</span>',a===state.page&&!state.popup||state.popup===a?'selected':'')).join('')}</nav>`
}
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
 for(const el of $$('[data-scroll]'))state.scroll[el.closest('.frame').dataset.style+el.dataset.scroll]=[el.scrollLeft,el.scrollTop]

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
 ${d==='liquid'?ambient():''}<div class="surface" ${state.popup?'inert':''}>${!pad?statusBar:''}
 ${state.page==='details'?'':navigation(d)}
 <div class="view">${({library,details,journal})[state.page](d)}</div></div>${panel()}${pad?'':'<i class="homebar"></i>'}
 </div></div></div>`).join('')
 if(!reason||['book','back','journal','library','direction','page','device','month','visit'].includes(reason))stage.classList.add('appear')
 for(const e of $$('[data-scroll]')){
   const xy=state.scroll[e.closest('.frame').dataset.style+e.dataset.scroll]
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
 finishLayout(reason)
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

const motion=()=>!matchMedia('(prefers-reduced-motion: reduce)').matches
const wrap=(idx,length)=>(idx+length)%length
const session=()=>data[state.month].find(r=>r[0]===state.day)||data[state.month].at(-1)
const recent=()=>[...data[state.month]].reverse()
const sentence=r=>`${short(state.month)} ${r[0]} · pp. ${r[2]}–${r[3]} · ${time(r[4])}`
const progress=id=>get(id).percent===100?'Finished':get(id).percent?pageText(id):get(id).pages+' pages'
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
function dispatch(cmd){
 remember()
 const [a,v,w]=cmd.split(':'),n=+v,ids=catalog()
 let next
 if(a==='book'){
   if(state.page==='details')state.ret.push({id:state.id,scroll:{...state.scroll}})
   else state.from=state.page
   state.tab=0;state.id=n;state.page='details';state.popup='';for(const d of directions){delete state.scroll[d+'details'];delete state.scroll[d+'related']}
 }else if(a==='back'){
   const prev=state.ret.pop()
   if(prev){state.id=prev.id;state.scroll=prev.scroll}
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
 else if(a==='month'||a==='visit'){
   state.month=a==='month'?1-state.month:n;state.day=a==='visit'?+w:data[state.month].at(-1)[0];navigate('journal')
 }else if(a==='day')state.day=n
 else if(a==='metric')state.metric=n
 else if(a==='switch')state.mode=1-state.mode
 else if(a==='cue')next=n
 else if(a==='step')next=ids[wrap(ids.indexOf(currentBook())+n,ids.length)]
 else if(a==='filter'||a==='order'||a==='dense'){
   if(a==='dense')state.small=!state.small
   else state[a==='order'?'sort':'filter']=n
   state.popup='';state.scroll={};next=catalog()[0]
 }
 if(next){state.delta=a==="step"?n:Math.sign(ids.indexOf(next)-ids.indexOf(state.current));state.current=state.id=next}
 render(a)
}
Object.assign(icons,{
 rows:'M3 5h3m4 0h11M3 12h3m4 0h11M3 19h3m4 0h11',
 skip:'M5 5l10 7-10 7ZM19 5v14',last:'M19 5 9 12l10 7ZM5 5v14',
 adjust:'M3 7h3m4 0h11M3 17h11m4 0h3M6 4v6m12 4v6',chart:'M4 20v-6m5 6V7m6 13V4m5 16v-9'
})
const signature=(d,mini=false)=>{
 const id=d+(mini?'rail':'head')
 const metal=d==='chrome'
 const gradient=metal?`<defs><linearGradient id="${id}" x1="0" x2="0" y1="0" y2="1"><stop stop-color="#fff"/><stop offset=".18" stop-color="#c5e1ff"/><stop offset=".425" stop-color="#6285ae"/><stop offset=".48" stop-color="#f6feff"/><stop offset=".53" stop-color="#162155"/><stop offset=".72" stop-color="#63c7ff"/><stop offset="1" stop-color="#fff"/></linearGradient></defs>`:''
 const fill=metal?'url(#'+id+')':'currentColor'
 const word=`<path fill-rule="evenodd" d="M37 24 48 3H65L70 24H60L59 20H48L46 24ZM51 15H59L57 8H55ZM71 24 74 3H98Q104 3 103 8L102 11 99 13Q103 14 102 18L101 21Q100 24 95 24ZM82 11H93L94 8H83ZM81 19H93L93 16H81ZM102 24 113 3H130L135 24H125L124 20H113L111 24ZM116 15H124L122 8H120ZM137 24 140 3H150L147 24Z"/>`
 return `<svg class="word" aria-label="Yabai" viewBox="0 0 ${mini?42:161} 29">${gradient}<g transform="translate(7 0) skewX(-12)" fill="${fill}" stroke="${metal?'#caf1ff':'none'}" stroke-width=".55" stroke-linejoin="round"><path d="M0 3H12L18 11 27 3H39L22 18 21 24H11L12 17Z"/>${mini?'':word}</g></svg>`
}
const controls=()=>`<div class="ctrl">${ib('catalog','grid','All books')}${ib('filters','adjust','Filter books',!!state.filter)}</div>`
const header=d=>`<header class="masthead">${signature(d)}${controls()}</header>`
const go=(id,small=false)=>btn('read:'+id,(small&&status(id)==='In progress'?'Resume':readingText(id))+icon('next',20),'go')
const bookName=(id,level='h1')=>`<${level}>${get(id).title}</${level}><p>${get(id).author}</p>`
const percentage=id=>get(id).percent+'%'
const amount=id=>`<div class="amount"><span>${progress(id)}</span><b>${percentage(id)}</b></div>${mark(id)}`
const special=(d,id)=>`<div class="readRow">${go(id)}${saveButton(id)}</div>`
function collection(d,ids){
 const mode=d==='alloy'?state.mode===0:state.mode===1
 const list=()=>ids.map(id=>{
 const b=get(id)
 return btn('book:'+id,`${cover(id)}<div class="indexName"><strong>${b.title}</strong><small>${b.author}</small></div><code>${b.percent===100?icon('tick',18):b.percent?percentage(id):b.format}</code>${icon('right',17)}`,'indexRow',b.title)
 }).join('')
 return `<section class="collection ${pad?'scroll':''}" data-scroll="collection"><div class="catalogHead"><h2>${groups[state.filter]}<sup>${ids.length}</sup></h2>
  <div class="ctrl">${ib('switch',mode?'grid':'rows',mode?'Show grid':'Show list')}${ib('sort','sort','Sort books',!!state.sort)}</div></div>
  ${mode?list():grid(ids)}</section>`
}
function library(d){
 const id=currentBook(),ids=catalog()
 if(!ids.length)return `<div class="empty"><h2>No saved titles</h2>${btn('filter:0','Clear filter','go')}</div>`
 return `<div class="library ${pad?'split':'scroll'}" data-scroll="library"><section class="feature ${pad?'scroll':''}" data-scroll="feature">
 ${header(d)}${({chrome:chromeHome,liquid:liquidHome,alloy:alloyHome})[d](id,ids)}</section>${collection(d,ids)}</div>`
}
function stack(id,ids){
 const at=ids.indexOf(id)
 return `<div class="flow" data-drag>${ids.map((i,k)=>{
 let diff=k-at
 if(diff>ids.length/2)diff-=ids.length
 if(diff<-ids.length/2)diff+=ids.length
 if(Math.abs(diff)>3)return ''
 return btn(diff?'cue:'+i:'book:'+id,cover(i),'album offset'+Math.abs(diff)+(diff<0?' l':' r')+(diff===0?' focusBook':''),get(i).title,'data-delta="'+diff+'"')
 }).join('')}</div>`
}
function chromeHome(id,ids){
 return `<div class="chromeHero">
 <div class="sequence">${label(status(id))}<code>${num(ids.indexOf(id)+1)} / ${num(ids.length)}</code></div>
 ${stack(id,ids)}
 <div class="albumInfo">${btn('book:'+id,bookName(id),'heroTitle')}${amount(id)}</div>
 <div class="deckKeys">${ib('step:-1','last','Previous book')}${go(id,true)}${ib('step:1','skip','Next book')}</div></div>`
}
function ambient(){
 const id=state.page==='details'?state.id:state.page==='journal'?session()[1]:currentBook()||state.id
 const c=get(id).colours
 return `<div class="aura" style="--shine:${c.accent};--base:${c.cloth}">${cover(id)}<i></i></div>`
}
function liquidHome(id,ids){
 return `<div class="liquidHero">
 <div class="floating" data-drag>${ib('step:-1','left','Previous title')}${openCover(id,'focusBook')}${ib('step:1','right','Next title')}</div>
 <section class="lens nameLens">${btn('book:'+id,bookName(id),'heroTitle')}${amount(id)}${special('liquid',id)}</section>
 </div>`
}
function alloyHome(id,ids){
 const b=get(id),at=ids.indexOf(id)
 return `<div class="rack">
 <div class="headPlate">${label(status(id))}<span class="vent"></span><code>${num(at+1)} / ${num(ids.length)}</code></div>
 <div class="module" data-drag>${openCover(id,'focusBook')}
 <div class="display">${label(b.format+' / '+b.year)}<div class="digits ${b.percent===100?"hundred":""}">${b.percent}<small>%</small></div>${mark(id)}<code>${pos(id)} / ${b.pages} pp.</code></div></div>
 ${btn('book:'+id,bookName(id),'heroTitle')}
 <div class="deckKeys">${go(id,true)}${ib('step:-1','left','Previous book')}${ib('step:1','right','Next book')}</div></div>`
}
function details(d){
 const id=state.id,b=get(id),view=state.tab
 const back=backBar(id,label('Book details'))
 const feat=btn('flip',cover(id)+`<span class="reverseSide"><b>${b.title}</b><span>${b.genres.join(' / ')}</span><small>${b.moods.join(' · ')}</small>${label(b.format+' / '+b.year+' / '+b.pages+' pp.')}</span>`,'turnBook'+(view?' turned':''),'Flip book')
 const info=`<div class="recordInfo">${bookName(id)}${amount(id)}${go(id)}</div>`
 let lead=`<div class="exhibit">${feat}</div>${info}`
 if(d==='liquid')lead=`<div class="exhibit">${feat}</div><div class="lens detailLens">${info}</div>`
 if(d==='alloy')lead=`<div class="headPlate">${label('Grimmory')}<i class="vent"></i>${label(b.format)}</div>
 <div class="pressBed"><div class="ruler"></div>${feat}<div class="ruler"></div></div>${info}`
 return `<div class="details scroll" data-scroll="details">${back}<div class="folio"><section class="lead">${lead}</section>${endpaper(id)}</div></div>`
}
function journal(d){
 const {minutes,count,list,m}=logInfo(),r=session(),i=r[1],pages=state.metric===1
 const values=list.map(s=>pages?s[3]-s[2]+1:s[4]),max=Math.max(...values)
 const bars=list.map((s,k)=>{
 const v=values[k],current=s[0]===state.day
 return btn('day:'+s[0],`<span style="--height:${100*v/max}%"></span>`,'column'+(current?' lit':''),m+' '+s[0]+' · '+v+(pages?' pages':' minutes'),'aria-pressed="'+current+'"')
 }).join('')
 const selected=btn('book:'+i,cover(i)+`<div><code>${short(state.month)} ${state.day} · ${num(r[5])}:00</code>${bookName(i,'h2')}<small>${time(r[4])} · pp. ${r[2]}–${r[3]}</small></div>${icon('right')}`,'selectedBook')
 const total=pages?`${count}<em>pp.</em>`:`${Math.floor(minutes/60)}<em>h</em> ${num(minutes%60)}<em>m</em>`
 const chart=`<div class="graph ${d==='liquid'?'lens':''}"><div class="stats"><div class="total">${total}</div>${label(list.length+' sessions')}</div>
 <div class="columns" data-scrub>${bars}</div><div class="axis"><code>${short(state.month)} ${list[0][0]}</code><code>${short(state.month)} ${list.at(-1)[0]}</code></div></div>`
 const rows=recent().map(s=>btn('book:'+s[1],`<code>${num(s[0])}</code>${cover(s[1])}<div class="indexName"><strong>${get(s[1]).title}</strong><small>pp. ${s[2]}–${s[3]}</small></div><b>${time(s[4])}</b>`,'indexRow'+(s===r?' activeDay':''))).join('')
 return `<div class="logPage ${pad?'split':'scroll'}" data-scroll="journal"><section class="analysis ${pad?'scroll':''}" data-scroll="analysis">
 <div class="journalHead"><h1>Journal</h1>${btn('month',m+icon('swap',17),'monthKey','Switch month')}</div>
 <div class="metrics">${['Time','Pages'].map((t,k)=>btn('metric:'+k,t,state.metric===k?'isOn':'')).join('')}</div>
 ${chart}${selected}</section><section class="history ${pad?'scroll':''}" data-scroll="history"><div class="catalogHead"><h2>Sessions</h2>${label(m+' 2026')}</div>${rows}</section></div>`
}
function showHint(){
 const copy={library:'Swipe the featured book or use the arrows. Tap a cover for details.',details:'Tap the book to turn it over. Select a reading session to open the journal.',journal:'Drag across sessions to inspect them. Switch between minutes and pages.'}
 $('#hint').textContent=copy[state.page]
}


// A rounded lens displaces the background only. The flat centre leaves type and icons crisp.
const lenses=new Map()
function fitGlass(){
 if(!CSS.supports('backdrop-filter','url(#glass)'))return
 let defs=$('#optics')
 if(!defs){
   defs=document.createElementNS('http://www.w3.org/2000/svg','svg')
   defs.setAttribute('id','optics');defs.setAttribute('width',0);defs.setAttribute('height',0)
   defs.style.position='absolute';document.body.append(defs)
 }
 for(const el of $$('.liquid .lens,.liquid.phone nav,.liquid .masthead .ctrl,.liquid .floating .ib,.liquid .metrics,.liquid .backBar .ib')){
   const w=el.offsetWidth,h=el.offsetHeight
   if(!w||!h)continue
   const r=Math.min(w/2,h/2,parseFloat(getComputedStyle(el).borderTopLeftRadius))
   const key=[w,h,r].join('-')
   if(!lenses.has(key)){
     const canvas=document.createElement('canvas'),ctx=canvas.getContext('2d')
     canvas.width=w;canvas.height=h
     const buf=ctx.createImageData(w,h),a=buf.data,edge=Math.min(17,r*.72)
     for(let y=0;y<h;y++)for(let x=0;x<w;x++){
       const u=x+.5-w/2,v=y+.5-h/2,dx=Math.max(0,Math.abs(u)-w/2+r),dy=Math.max(0,Math.abs(v)-h/2+r)
       const length=Math.hypot(dx,dy),depth=(r-length)/edge,j=4*(y*w+x)
       const k=depth>0&&depth<1?Math.pow(1-Math.sqrt(depth),1.2)*126/Math.max(.5,length):0
       a[j]=128-Math.sign(u)*dx*k;a[j+1]=128-Math.sign(v)*dy*k;a[j+2]=128;a[j+3]=255
     }
     ctx.putImageData(buf,0,0)
     const id='refraction-'+lenses.size
     const f=document.createElementNS(defs.namespaceURI,'filter')
     f.setAttribute('id',id);f.setAttribute('x','0');f.setAttribute('y','0')
     f.setAttribute('width','100%');f.setAttribute('height','100%');f.setAttribute('color-interpolation-filters','sRGB')
     f.innerHTML=`<feImage href="${canvas.toDataURL()}" preserveAspectRatio="none" width="100%" height="100%" result="map"/><feDisplacementMap in="SourceGraphic" in2="map" xChannelSelector="R" yChannelSelector="G" scale="31"/>`
     defs.append(f);lenses.set(key,id)
   }
   el.style.setProperty('--bend','url(#'+lenses.get(key)+')')
 }
}
function finishLayout(reason){
 fitGlass()
 if(reason==='step'||reason==='cue'){
   for(const node of $$('.focusBook')){
     if(!motion())break
     node.animate([{opacity:.3,translate:(state.delta||1)*40+'px 0'},{opacity:1,translate:'0 0'}],{duration:285,easing:'cubic-bezier(.15,.75,.22,1)'})
   }
 }
}
let ignore=false,drag=null
document.addEventListener('pointerdown',e=>{
 ignore=false
 const box=e.target.closest('[data-drag],[data-scrub]')
 if(!box)return
 direction=box.closest('.frame').dataset.style
 const r=box.getBoundingClientRect()
 drag={x:e.clientX,y:e.clientY,box,scale:scaleOf(box),scrub:box.hasAttribute('data-scrub'),left:r.left,width:r.width}
})
function selectColumn(x){
 const list=data[state.month]
 const k=Math.max(0,Math.min(list.length-1,Math.floor((x-drag.left)/drag.width*list.length)))
 if(state.day!==list[k][0])dispatch('day:'+list[k][0])
}
document.addEventListener('pointermove',e=>{
 const frame=e.target.closest?.('.frame')
 if(frame&&motion()){
   const r=frame.getBoundingClientRect()
   frame.style.setProperty('--light',Math.round((e.clientX-r.left)*100/r.width)+'%')
 }
 if(!drag)return
 const dx=(e.clientX-drag.x)/drag.scale
 if(Math.abs(dx)<6)return
 ignore=true
 if(drag.scrub)selectColumn(e.clientX)
 else if(motion())$('.focusBook',drag.box).style.translate=Math.max(-90,Math.min(90,dx*.68))+'px 0'
})
function release(e){
 if(!drag)return
 const {x,scrub,box,scale}=drag
 drag=null
 if(scrub)return
 $('.focusBook',box).style.translate=''
 if(e.type==='pointerup'&&Math.abs(x-e.clientX)>33*scale)dispatch('step:'+(e.clientX<x?1:-1))
}
document.addEventListener('pointerup',release)
document.addEventListener('pointercancel',release)
document.addEventListener('keydown',e=>{
 if(e.key==='Escape'){
   if(state.popup)dispatch('close')
   else if(state.page==='details')dispatch('back')
   else if(zoom){zoom=false;render()}
 }
 if(state.popup||state.page==='details')return
 if(['ArrowRight','ArrowLeft'].includes(e.key)){
   const n=e.key==='ArrowRight'?1:-1
   const days=data[state.month]
   dispatch(state.page==='library'?'step:'+n:'day:'+days[wrap(days.indexOf(session())+n,days.length)][0])
 }
})
window.addEventListener('resize',fit)
render()
document.fonts.ready.then(fitGlass)
