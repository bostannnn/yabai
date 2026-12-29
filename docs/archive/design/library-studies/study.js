'use strict'
const $=(s,d=document)=>d.querySelector(s), $$=(s,d=document)=>[...d.querySelectorAll(s)]
const esc=s=>String(s).replaceAll('&','&amp;').replaceAll('"','&quot;').replaceAll('<','&lt;')
const dirs=['a','b','loop'], names={a:'A · Wide',b:'B · Stack',loop:'Loop · Refined'}
const devices={phone:[390,844],side:[844,390],tablet:[1280,800]}
const reduce=matchMedia('(prefers-reduced-motion: reduce)')
const byId=id=>books[id-1], src=b=>b.cover.startsWith('blob:')?b.cover:'../../../design/loop-system/screens/base/'+b.cover
const initQueue=[20,5,3,4,9,17,23,30], start=[12,7,8,2,16,6,9,22,32,14,26,10,1,11,24,17,28,21,4,35,3,20,5]
const all=[...new Set(start.concat(books.map(b=>b.id)))]
const times={20:37,5:309,3:72,4:128,9:110,17:553,23:290,30:225}
const initialPages=Object.fromEntries(books.map(b=>[b.id,({5:225,20:271,3:196,4:215,17:85})[b.id]??Math.round(b.pages*b.percent/100)]))
const fresh=()=>({current:20,queue:[...initQueue],pages:{...initialPages},saved:[16,10,22,24,28,33,35,36,8,7],downloaded:[20,5,12,8,1,3],recent:[20,5,3,4,9,17,23,30],sort:0,density:1,rows:false,hidden:false,source:0,shelf:0,filters:[],panels:[],query:'',select:null})
const hash=new URLSearchParams(location.hash.slice(1))
let device=Object.hasOwn(devices,hash.get('device'))?hash.get('device'):'phone'
let variant=[...dirs,'all'].includes(hash.get('dir'))?hash.get('dir'):innerWidth>=900?'all':'a'
let s=fresh(),zoom=false,scale=1,scrolls={},active=variant==='all'?'a':variant
const pad=()=>device==='tablet', phone=()=>device==='phone', side=()=>device==='side'
const shown=()=>variant==='all'?dirs:[variant]
const root=$('#stage')
const pct=id=>Math.min(s.pages[id]===byId(id).pages?100:99,Math.max(s.pages[id]?1:0,Math.round(100*s.pages[id]/byId(id).pages)))
const left=id=>{
 const n=byId(id).pages-s.pages[id]
 if(!times[id]||!s.pages[id])return n+' pages left'
 const m=Math.ceil(times[id]*n/(byId(id).pages-initialPages[id]))
 return (m>=60?Math.floor(m/60)+' h ':'')+m%60+' min left'
}
const count=n=>n+' book'+(n===1?'':'s')
const shelfNames=['In progress','Up next','Finished']
const status=id=>pct(id)===100?'Finished':pct(id)?'In progress':'Unread'
const sources=['Library','On device','Saved']
const pool=()=>[all,s.downloaded,s.saved][s.source]
const shelf=i=>[s.queue.filter(id=>status(id)==='In progress'),s.saved.filter(id=>pct(id)===0),all.filter(id=>pct(id)===100)][i].filter(id=>pool().includes(id))
const queue=()=>shelf(0).length?shelf(0):pool().slice(0,10)
const inc=(id,n)=>{const a=queue();return a[(a.indexOf(id)+n+a.length)%a.length]}
const orderNames=['Recently added','Title','Author','Progress','Length']
const facets=[['Unread','In progress','Finished'],['EPUB','PDF','CBZ'],['English','Russian']]
const filtered=(id,filters=s.filters)=>facets.every((f,k)=>!f.some(t=>filters.includes(t))||filters.includes([status(id),byId(id).format,byId(id).language==='ru'?'Russian':'English'][k]))
function catalog(){
 const a=pool().filter(i=>filtered(i)),b=byId
 return s.sort?a.sort((i,j)=>[null,()=>b(i).title.localeCompare(b(j).title),()=>b(i).author.localeCompare(b(j).author),()=>pct(j)-pct(i),()=>b(j).pages-b(i).pages][s.sort]()):a
}
Object.assign(icons,{
 rotate:'M4 6h16q2 0 2 2v8q0 2-2 2H4q-2 0-2-2V8q0-2 2-2ZM18.5 10v4',
 zoom:'M3 9V3h6m6 0h6v6m0 6v6h-6m-6 0H3v-6',fit:'M9 3v6H3m12-6v6h6M3 15h6v6m6 0v-6h6',
 shelf:'M3 5h18v6H3zM3 15h5v5H3zm9 0h4v5h-4zm8 0v5',
 more:'M5 12h.2M12 12h.2M19 12h.2',
 download:'M12 3v12m-5-5 5 5 5-5M4 16v4h16v-4',
 filter:'M3 7h3m5 0h10M3 17h10m5 0h3M11 7a2.5 2.5 0 1 1-5 0 2.5 2.5 0 0 1 5 0M18 17a2.5 2.5 0 1 1-5 0 2.5 2.5 0 0 1 5 0',
 sort:'M4 6h10M4 12h7M4 18h4M18 5v14l-3-3m3 3 3-3',
 journal:'M5 3h15v18H5zM3 8h4m-4 8h4m3-8h6m-6 4h4',
 lists:'M4 3h6v7H4zM14 3h6v7h-6zM4 14h6v7H4zM14 14h6v7h-6Z',
 home:'M4 4v16M9 4v16M14 5l5 15',
 gear:'M9 3h6l.6 2.3 2 1.2L20 6l2 4-2 1.6v1.2l2 1.6-2 4-2.4-.6-2 1.2-.6 2H9l-.6-2-2-1.2-2.4.6-2-4 2-1.6v-1.2L2 10l2-4 2.4.5 2-1.2ZM15.5 12a3.5 3.5 0 1 1-7 0 3.5 3.5 0 1 1 7 0',
 info:'M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0M12 11v5m0-9v.3'
})
const I=(k,n=22,on=false)=>`<svg width="${n}" height="${n}" viewBox="0 0 24 24" fill="${on?'currentColor':'none'}" stroke="currentColor" stroke-width="${k==='more'?3.4:k==='home'?2.6:1.75}" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="${icons[k]}"/></svg>`
const btn=(a,html,cl='',label='',extra='')=>`<button data-a="${esc(a)}" class="${cl}" ${label?'aria-label="'+esc(label)+'"':''} ${extra}>${html}</button>`
const ib=(a,k,title,cl='',n=22)=>btn(a,I(k,n),'ib '+cl,title)
const img=id=>`<img draggable="false" alt="" src="${src(byId(id))}">`
const book=id=>`<span class="jacket ${byId(id).format}" style="--cloth:${byId(id).colours.cloth}">${img(id)}</span>`
const track=id=>`<span class="track"><i style="width:${pct(id)}%"></i></span>`
const desc=id=>pct(id)===100?'Finished':pct(id)?pct(id)+'% read':byId(id).pages+' pages'
const resume=id=>pct(id)===100?'Read again':pct(id)?'Continue':'Read'
function navigation(d){
 const nav=[['home','Library'],['lists','Lists'],['journal','Journal'],['gear','Settings']]
 return `<nav>${!phone()?'<div class="sigil"><i></i><i></i><i></i></div>':''}<div class="tabs glass">${nav.map(([k,t])=>btn(k,I(k,24)+`<span>${t}</span>`,'nav-'+k,t)).join('')}</div>${ib('search','search','Search','glass',25)}</nav>`
}
function toolbar(d){
 const source=sources[s.source]
 if(s.select)return `<div class="toolbar">${ib('cancel','close','End selection')}<b>${s.select.length} selected</b>${btn('selectall','Select all','end')}</div>`
 return `<div class="toolbar">${btn('source',source+I('down',16),'source','Choose library · '+source)}
 <div class="end">${ib('hide','shelf',s.hidden?'Show shelves':'Hide shelves',s.hidden?'on':'')}${d==='loop'?ib('downloads','download','Downloads'):''}${pad()?ib('search','search','Search library'):''}${ib('more','more','Library options','glass')}</div></div>`
}
function tile(id,shelfItem=false,asRow=false){
 const b=byId(id), selected=s.select?.includes(id),reading=status(id)==='In progress'
 const line=shelfItem?desc(id):b.author
 return btn('book:'+id,`<span class="coverbox">${book(id)}${reading?track(id):''}${s.select?'<i>'+ (selected?I('check',16):'')+'</i>':''}</span><span class="meta"><strong>${b.title}</strong><small>${line}</small></span>${asRow?'<small>'+desc(id)+'</small>'+I('right',16):''}`,'tile '+(asRow?'row ':'')+(selected?'checked':''),b.title+' · '+b.author+' · '+desc(id))
}
const row=id=>tile(id,false,true)
const rows=ids=>ids.map(row).join('')||'<p class="empty">No books here yet.</p>'
function shelfBlock(d){
 const ids=shelf(s.shelf)
 return `<section class="shelf"><div class="sectionHead">${btn('shelves',shelfNames[s.shelf]+I('down',17),'shelfName','Choose shelf · '+shelfNames[s.shelf])}${btn('see','See all'+I('right',14),'see')}</div>
 <div class="strip" data-scroll="strip">${ids.map(i=>tile(i,true)).join('')||'<p class="empty">This shelf is empty.</p>'}</div></section>`
}
function grid(d){
 const list=catalog()
 return `<section class="catalog"><div class="sectionHead"><h2>All books <small>${list.length}</small></h2>
 <div class="end">${ib('filter','filter','Filter books',s.filters.length?'on':'',20)}${btn('sort',I('sort',20)+'<span>'+orderNames[s.sort]+'</span>','ib sorting','Sort and display')}</div></div>
 ${s.filters.length?'<div class="tags">'+s.filters.map(t=>btn('tag:'+t,t+I('close',13))).join('')+'</div>':''}
 <div class="grid ${s.rows?'rows':''}" style="--cols:${(phone()?[4,3,2]:side()?[4,3,2]:d==='a'||s.hidden?[7,6,5]:[5,4,3])[s.density]}">${list.map(i=>tile(i,false,s.rows)).join('')}</div>
 ${list.length?'':btn('clear','No matches · Clear filters','empty')}</section>`
}

function pager(d,id){
 const q=queue(), i=q.indexOf(id)
 if(q.length<2)return ''
 const dots=q.map((v,k)=>btn('pick:'+v,'<i></i>',v===id?'active':'',byId(v).title)).join('')
 return `<div class="pager">${ib('move:-1','left','Previous book','',16)}${d==='b'?'<b>'+String(i+1).padStart(2,'0')+' <em>/</em> '+String(q.length).padStart(2,'0')+'</b>':dots}${ib('move:1','right','Next book','',16)}</div>`
}
function hero(d){
 const id=s.current,b=byId(id),info=ib('book:'+id,'more','Details for '+b.title,'glass')
 const title=btn('book:'+id,`<strong>${b.title}</strong><span>${b.author}</span>`,'heroTitle')
 const action=btn('read:'+id,I('book',20)+resume(id),'primary',resume(id)+' '+b.title)
 const progress=`<div class="progress"><div><b>${pct(id)}%</b><span>${left(id)}</span></div>${track(id)}</div>`
 const jump=pager(d,id)
 const compact=b.title.length>20?'long':''
 let body
 if(d==='a'){
  const art=initQueue.includes(id)?`<button data-a="book:${id}" aria-label="View ${esc(b.title)}" class="art"><span>${img(id)}</span></button>`:`<div class="fallback">${book(id)}</div>`
  body=`${art}<div class="heroCopy"><span class="overline">${pct(id)?'Now reading':'Up next'}</span>${title}<div class="play">${action}${progress}${info}</div></div>${jump}`
 }else if(d==='b'){
  const deck=queue().length>1?[-2,-1,0,1,2]:[0]
  body=`<div class="deck">${deck.map(n=>{
   const i=inc(id,n)
   return btn(n?'move:'+Math.sign(n):'book:'+id,book(i),'slot step'+n,byId(i).title,'data-slot="'+i+'" '+(Math.abs(n)>1?'tabindex="-1" aria-hidden="true"':''))
  }).join('')}</div>${jump}<div class="heroCopy">${title}<div class="play">${action}${progress}</div></div>`
 }else{
  body=`<div class="ambient">${img(id)}</div><div class="kicker">${pct(id)===100?'Read again':pct(id)?'Continue reading':'Start reading'}${info}</div>${btn('read:'+id,`<span class="loopText"><strong>${b.title}</strong><span>${b.author}</span><small>Page ${s.pages[id]||1} of ${b.pages}</small></span>${book(id)}`,'loopCard',resume(id)+' '+b.title)}${progress}${jump}`
 }
 return `<section class="hero ${compact}" data-id="${id}" style="--cloth:${b.colours.cloth};--accent:${id===20?'#ff7850':b.colours.accent}">${body}</section>`
}
function scene(d){
 const focused=s.hidden||s.select||!pool().length,split=!phone()&&d!=='a'&&!focused
 const showShelf=!focused&&(d!=='b'||!phone())
 const reading=focused?'':hero(d)+(showShelf?shelfBlock(d):'')
 const main=split?`<div class="readingPane scroll" data-scroll="left">${reading}</div><div class="libraryPane scroll" data-scroll="right">${grid(d)}</div>`:`<div class="scroll combined" data-scroll="main">${reading}${grid(d)}</div>`
 const multi=s.select?`<div class="bulk glass">${btn('bulk:save','Save '+s.select.length)}${btn('bulk:download','Download')}${btn('bulk:finish','Finish')}</div>`:''
 return `<article><div class="viewport"><div class="frame ${d} ${device} ${focused?'focused':''} ${split?'split':''}" data-dir="${d}" aria-label="${names[d]}">
 <div class="surface" ${s.panels.length?'inert':''}>${toolbar(d)}<div class="content">${main}</div>${s.select?multi:navigation(d)}</div>
 ${panel(d)}${phone()?statusBar:''}<div class="homebar"></div></div></div>
 <button class="caption" data-dir="${d}">${names[d]}${I('zoom',13)}</button></article>`
}
const topPanel=()=>s.panels.at(-1)||''
function results(){
 const q=s.query.trim().toLowerCase()
 return rows(pool().filter(id=>{const b=byId(id);return [b.title,b.author,...b.genres].join(' ').toLowerCase().includes(q)}))
}
const option=(a,t,k='',chosen=false)=>btn(a,(k?I(k,20):'')+'<span>'+t+'</span>'+(chosen?I('check',19):''),'option')
const choices=(key,labels,val)=>labels.map((t,i)=>option(key+':'+i,t,'',i===val)).join('')
const toggle=(a,v)=>a.includes(v)?a.filter(t=>t!==v):[...a,v]
function panel(d){
 if(!s.panels.length)return ''
 const [key,arg]=topPanel().split(':'),id=+arg,b=byId(id)
 let title='',body='',foot=''
 switch(key){
  case 'book':
   title='Book details'
   body=`<div class="detail">${book(id)}<h2>${b.title}</h2><p>${b.author} · ${b.year}</p><small>${b.format} &nbsp; / &nbsp; ${b.pages} pages &nbsp; / &nbsp; ${b.genres[0]}</small>${track(id)}<p>${desc(id)}${pct(id)&&pct(id)<100?' · '+left(id):''}</p></div>`+
    option('save:'+id,s.saved.includes(id)?'Remove from saved':'Save to list','save',s.saved.includes(id))+
    option('download:'+id,s.downloaded.includes(id)?'Remove download':'Download','download',s.downloaded.includes(id))+
    option('finish:'+id,pct(id)===100?'Mark unread':'Mark finished','check')+option('select:'+id,'Select books','grid')
   foot=btn('read:'+id,I('book',20)+resume(id),'primary')
   break
  case 'read':{
   title=b.title
   const p=s.pages[id],m=p%3
   body=`<div class="reader"><small>${b.author}</small><h2>${['The crossing','A point of light','After midnight'][m]}</h2><p>${[
    'We left the harbour just before the light changed. Beyond the harbour wall, a thin silver line separated the sky from the water.',
    'At first I thought it was the lamp in the upstairs window. Then I watched it cross the dark from one end of the bay to the other.',
    'Nobody had thought to bring a clock. We sat on the steps and counted the seconds between the passing lights.'
   ][m]}</p><p>${['I turned back once. The houses on the hill had become a handful of stars.','“There,” she said. “Do you see it now?”','Far out on the water, the last boat was turning for home.'][m]}</p></div>`
   foot=`<div class="turn">${btn('leaf:-1',I('left'),'ib','Previous page',p<=1?'disabled':'')}${p} / ${b.pages}${btn('leaf:1',I('right'),'ib','Next page',p>=b.pages?'disabled':'')}</div><input aria-label="Page" type="range" min="1" max="${b.pages}" value="${p}">`
   break
  }
  case 'source':title='Choose library';body=choices('sourcePick',sources.map((t,i)=>t+' · '+[all,s.downloaded,s.saved][i].length),s.source);break
  case 'shelves':title='Shelves';body=choices('shelf',shelfNames.map((t,i)=>t+' · '+shelf(i).length),s.shelf);break
  case 'see':title=shelfNames[s.shelf];body=rows(shelf(s.shelf));break
  case 'downloads':title='On device';body=rows(s.downloaded);break
  case 'lists':title='Saved';body=rows(s.saved);break
  case 'journal':title='Reading journal';body=s.recent.map(i=>btn('book:'+i,book(i)+'<span><strong>'+byId(i).title+'</strong><small>Page '+s.pages[i]+' of '+byId(i).pages+'</small>'+track(i)+'</span>'+I('right',17),'entry')).join('');break
  case 'search':
   title='Search'
   body=`<input type="search" aria-label="Search books" placeholder="Title, author or genre" value="${esc(s.query)}"><div class="results">${results()}</div>`
   break
  case 'filter':
   title='Filters'
   body=facets.map((a,k)=>'<h3>'+['Reading status','Format','Language'][k]+'</h3><div class="chips">'+a.map(t=>btn('tag:'+t,t,s.filters.includes(t)?'on':'')).join('')+'</div>').join('')
   foot=btn('clear','Clear filters','clear')+btn('apply','Show '+count(catalog().length),'primary')
   break
  case 'sort':
   title='Sort and display'
   body='<h3>Sort by</h3>'+choices('sortBy',orderNames,s.sort)+'<h3>Display</h3><div class="chips">'+['Small','Medium','Large','List'].map((t,i)=>btn('density:'+i,t,(s.rows?3:s.density)===i?'on':'')).join('')+'</div>'
   break
  case 'gear':case 'more':
   title=key==='gear'?'Library settings':'Library options'
   body=option('hide',s.hidden?'Show shelves':'Hide shelves','shelf')+option('sort','Sort and display','sort')+option('filter','Filters','filter')+option('select','Select books','check')+option('downloads','Downloads','download')+option('source','Choose library','home')
   if(d==='b'&&phone())body+=option('see','Browse '+shelfNames[s.shelf].toLowerCase(),'lists')+option('shelves','Change shelf','swap')
   break
 }
 return `<div class="scrim" data-a="close"></div><section class="sheet panel-${key}" role="dialog" aria-modal="true" aria-label="${esc(title)}">
 <div class="sheetHead">${s.panels.length>1?ib('back','left','Back'):''}<h2>${title}</h2>${ib('close','close','Close')}</div>
 <div class="sheetBody scroll" data-scroll="panel-${esc(topPanel())}">${body}</div>${foot?'<div class="sheetFoot">'+foot+'</div>':''}</section>`
}
function remember(){
 for(const el of $$('[data-scroll]'))scrolls[el.closest('.frame').dataset.dir+device+el.dataset.scroll]=[el.scrollLeft,el.scrollTop]
}
function fit(){
 const [w,h]=devices[device],n=shown().length
 const stacked=n===3&&(device!=='phone'||innerWidth<880)
 const cols=stacked?1:n,gap=24
 const width=(root.clientWidth-32-gap*(cols-1))/cols
 const height=root.clientHeight-32-(n>1?36:0)
 scale=zoom?1:Math.min(1.25,width/w,height/h)
 root.style.setProperty('--sw',w*scale+'px')
 root.style.setProperty('--sh',h*scale+'px')
 root.style.setProperty('--scale',scale)
 root.style.setProperty('--w',w+'px')
 root.style.setProperty('--h',h+'px')
 root.classList.toggle('stacked',stacked)
 root.classList.toggle('solo',n===1)
}
function render(reset=false,motion=0){
 if(!reset)remember()
 const queueIds=queue()
 if(!queueIds.includes(s.current))s.current=queueIds[0]||20
 const old=motion?$$('.slot').map(el=>[el.dataset.slot,el.getBoundingClientRect()]):[]
 const oldDir=$('.frame')?.dataset.dir
 root.innerHTML=shown().map(scene).join('')
 if(oldDir!==shown()[0])root.scrollTop=0
 for(const el of $$('header button[data-dir],header button[data-device]'))el.setAttribute('aria-pressed',el.dataset.dir===variant||el.dataset.device===device)
 $('#zoom').innerHTML=I(zoom?'fit':'zoom',18)
 $('#zoom').setAttribute('aria-pressed',zoom)
 fit()
 for(const el of $$('[data-scroll]')){
  const frame=el.closest('.frame'),d=frame.dataset.dir
  const xy=scrolls[d+device+el.dataset.scroll]
  if(xy){el.scrollLeft=xy[0];el.scrollTop=xy[1]}
  if(el.classList.contains('combined')||el.classList.contains('readingPane')){
   let prev=el.scrollTop
   const onscroll=()=>{
    const y=el.scrollTop
    frame.classList.toggle('scrolled',y>14)
    if(phone()&&!reduce.matches&&Math.abs(y-prev)>2)frame.classList.toggle('hideNav',y>90&&y>prev)
    prev=y
   }
   onscroll()
   el.onscroll=onscroll
  }
 }
 if(motion&&!reduce.matches){
  const settings={duration:460,easing:'cubic-bezier(.18,.78,.2,1)'}
  for(const slot of $$('.slot')){
   const before=old.find(([i])=>i===slot.dataset.slot)?.[1],after=slot.getBoundingClientRect()
   if(!before||!after.width||queueIds.length<5)continue
   slot.animate([{transform:'translateX('+((before.x+before.width/2-after.x-after.width/2)/scale)+'px) scale('+(before.width/after.width)+')'},{transform:'none'}],settings)
  }
  for(const el of $$('.art,.fallback,.loopCard,.heroCopy,.ambient'))el.animate([{opacity:.15,transform:'translateX('+motion*(el.matches('.art,.fallback')?45:14)+'px)'},{opacity:1,transform:'none'}],settings)
 }
 const frame=$('.frame[data-dir="'+active+'"]')||$('.frame')
 if(topPanel()==='search')$('input',frame)?.focus({preventScroll:true})
}
const clearScroll=part=>{for(const k in scrolls)if(k.includes(part))delete scrolls[k]}
function reveal(){
 for(const el of $$('.combined,.libraryPane')){
  const y=el.scrollTop+($('.catalog',el).getBoundingClientRect().top-el.getBoundingClientRect().top)/scale
  el.scrollTop=Math.max(0,y-(el.classList.contains('combined')?(phone()?106:74):0))
 }
}
function action(a,d=active){
 active=d
 const [k,arg]=a.split(':'),id=+arg
 const close=()=>s.panels=[]
 const toggleField=(field,i)=>s[field]=toggle(s[field],i)
 const updatePage=(i,p)=>{
  s.pages[i]=Math.max(0,Math.min(p,byId(i).pages))
  s.queue=[i,...s.queue.filter(n=>n!==i)]
  s.recent=[i,...s.recent.filter(n=>n!==i)]
  if(status(i)==='In progress')s.current=i
 }
 let reset=false,move=0,toGrid=false
 switch(k){
  case 'move':move=id;s.current=inc(s.current,id);break
  case 'pick':move=queue().indexOf(id)>queue().indexOf(s.current)?1:-1;s.current=id;break
  case 'close':close();break
  case 'back':s.panels.pop();break
  case 'home':
   close();if(s.source)s.source=0
   scrolls={};reset=true;break
  case 'hide':s.hidden=!s.hidden;close();reset=true;scrolls={};break
  case 'shelf':s.shelf=id;close();clearScroll('strip');reset=true;break
  case 'sourcePick':s.source=id;s.shelf=0;s.filters=[];scrolls={};reset=true;close();break
  case 'sortBy':s.sort=id;close();toGrid=true;break
  case 'density':s.rows=id===3;if(!s.rows)s.density=id;close();toGrid=true;break
  case 'tag':toggleField('filters',arg);toGrid=!topPanel();break
  case 'clear':s.filters=[];toGrid=!topPanel();break
  case 'apply':close();toGrid=true;break
  case 'read':updatePage(id,pct(id)===100?1:s.pages[id]||1);s.panels=[a];break
  case 'leaf':case 'page':{
   const i=+topPanel().split(':')[1]
   updatePage(i,k==='page'?id:s.pages[i]+id)
   break
  }
  case 'save':toggleField('saved',id);break
  case 'download':toggleField('downloaded',id);break
  case 'finish':updatePage(id,pct(id)===100?0:byId(id).pages);close();break
  case 'select':s.select=id?[id]:[];close();toGrid=true;break
  case 'cancel':s.select=null;break
  case 'selectall':s.select=catalog();break
  case 'bulk':
   if(!s.select.length)break
   if(arg==='finish')s.select.forEach(i=>updatePage(i,byId(i).pages))
   else {const field=arg==='save'?'saved':'downloaded';s[field]=[...new Set([...s[field],...s.select])]}
   s.select=null;break
  default:
   if(k==='book'&&s.select){toggleField('select',id);break}
   if(k==='search')s.query=''
   if(!s.panels.length)clearScroll('panel-')
   s.panels.push(a)
 }
 render(reset,move)
 if(toGrid)reveal()
}
function switchView(dir,dev=device){
 remember()
 device=dev;variant=dir;active=shown()[0]
 zoom=false
 render(true)
 root.scrollTo(0,0)
}
$('[data-device="side"]').innerHTML=I('rotate',20)
$('#reset').innerHTML=I('redo',18)
let drag=null,blockClick=false
document.addEventListener('click',e=>{
 const el=e.target.closest('button,[data-a]')
 if(!el||blockClick)return
 if(el.dataset.dir)switchView(el.dataset.dir)
 else if(el.dataset.device)switchView(variant==='all'&&el.dataset.device!=='phone'?active:variant,el.dataset.device)
 else if(el.id==='reset'){s=fresh();scrolls={};render(true);root.scrollTo(0,0)}
 else if(el.id==='zoom'){zoom=!zoom;render()}
 else if(el.dataset.a)action(el.dataset.a,el.closest('.frame').dataset.dir)
})
root.addEventListener('input',e=>{
 if(e.target.type!=='search')return
 s.query=e.target.value
 for(const field of $$('input[type=search]'))if(field!==e.target)field.value=s.query
 for(const el of $$('.results'))el.innerHTML=results()
})
root.addEventListener('change',e=>{if(e.target.type==='range')action('page:'+e.target.value)})
root.addEventListener('pointerdown',e=>{
 blockClick=false
 const node=e.target.closest('.hero,.strip,.tile')
 if(!node||e.button!==0)return
 const strip=node.closest('.strip')
 drag={x:e.clientX,y:e.clientY,node,strip,hero:node.closest('.hero'),left:strip?.scrollLeft,d:node.closest('.frame').dataset.dir}
 if(node.matches('.tile')&&!s.panels.length&&!s.select)drag.timer=setTimeout(()=>{
  blockClick=true;const id=node.dataset.a.split(':')[1]
  action(pad()?'select:'+id:'book:'+id,drag.d);drag=null
 },520)
})
document.addEventListener('pointermove',e=>{
 if(!drag)return
 const dx=(e.clientX-drag.x)/scale,dy=(e.clientY-drag.y)/scale
 if(Math.hypot(dx,dy)>7)clearTimeout(drag.timer)
 if(Math.abs(dx)<=Math.abs(dy)||Math.abs(dx)<7)return
 if(drag.strip&&e.pointerType==='mouse'){drag.strip.scrollLeft=drag.left-dx;blockClick=true}
 if(drag.hero){
  blockClick=true
  const target=$('.deck,.art,.loopCard,.fallback',drag.hero)
  if(target&&!reduce.matches)target.style.translate=Math.max(-90,Math.min(90,dx*.65))+'px 0'
 }
})
document.addEventListener('pointerup',e=>{
 if(!drag)return
 const g=drag;drag=null;clearTimeout(g.timer)
 if(g.hero){
  const dx=e.clientX-g.x,dy=e.clientY-g.y
  const target=$('.deck,.art,.loopCard,.fallback',g.hero)
  if(target)target.style.translate=''
  if(Math.abs(dx)>Math.max(28*scale,Math.abs(dy))){blockClick=true;action('move:'+(dx<0?1:-1),g.d)}
 }
})
document.addEventListener('pointercancel',()=>{
 if(drag?.hero){const node=$('.deck,.art,.loopCard,.fallback',drag.hero);if(node)node.style.translate=''}
 clearTimeout(drag?.timer);drag=null;blockClick=false
})
document.addEventListener('keydown',e=>{
 blockClick=false
 if(e.key==='Escape'){if(s.panels.length)action('back');else if(s.select)action('cancel');else switchView('all');return}
 if(e.target.matches('input')||e.metaKey||e.altKey||e.ctrlKey)return
 if(['1','2','3'].includes(e.key))switchView(dirs[+e.key-1])
 if(e.key==='0')switchView('all')
 if(e.key==='ArrowRight'||e.key==='ArrowLeft'){
  const n=e.key==='ArrowRight'?1:-1
  if(!s.panels.length)action('move:'+n)
  else if(topPanel().startsWith('read:'))action('leaf:'+n)
  e.preventDefault()
 }
})
for(const b of books)if(b.cover.startsWith('data:')){
 const bytes=Uint8Array.from(atob(b.cover.split(',')[1]),c=>c.charCodeAt(0))
 b.cover=URL.createObjectURL(new Blob([bytes],{type:'image/jpeg'}))
}
window.addEventListener('resize',fit)
render(true)
