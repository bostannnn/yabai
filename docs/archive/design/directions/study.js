'use strict';
const $=(s,d=document)=>d.querySelector(s), $$=(s,d=document)=>Array.from(d.querySelectorAll(s))
const names={press:'Independent publisher',room:'Japanese listening room',files:'Living archive'}
const directions=Object.keys(names), pages=['library','details','journal']
const all=books.map(b=>b.id), get=id=>books[id-1], num=n=>String(n).padStart(2,'0')
const order=[3,7,5,20,8,2,9,11,1,6,4,12,10,14,19,17,13,16,15,18,...all.slice(20)]
const art=b=>b.cover.startsWith('data:')?b.cover:'../../../design/loop-system/screens/base/'+b.cover
const pos=id=>Math.round(get(id).percent*get(id).pages/100)
const inProgress=[3,5,9,20,4,17,23,30]
const status=id=>get(id).percent===100?'Finished':get(id).percent?'In progress':'Unread'
const groups=['All titles','In progress','Finished','Unread','Saved']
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
 return {page:'library',from:'library',id:3,current:3,month:1,day:19,filter:0,shelf:1,sort:0,small:false,saved:[7,8,9,16,22],ratings:{},popup:'',query:'',reader:0,scroll:{},ret:[],session:false}
}
let state=initial(), direction='press',pad=false,compare=false,zoom=false
const url=new URLSearchParams(location.hash.slice(1))
if(directions.includes(url.get('dir')))direction=url.get('dir')
if(pages.includes(url.get('page')))state.page=url.get('page')
pad=url.get('device')==='pad'
compare=url.has('compare')||(!location.hash&&innerWidth>=1060)
if(all.includes(+url.get('id')))state.id=+url.get('id')
if(inProgress.includes(+url.get('current')))state.current=+url.get('current')
function navigation(d){
 const tabs=[['library','home','Library'],['saved','save','Saved'],['journal','journal','Journal'],['search','search','Search']]
 const rail=pad?`<span class="emblem">${d==='room'?icon('audio',32):d==='files'?icon('stack',32):'Y.'}</span>`:''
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
function browse(d){
 const ids=catalog()
 return `<section class="browse ${pad?'scroll':''}" data-scroll="catalog">${titleRow(ids)}${ids.length?(d==='files'&&!state.small?ids.map(fileRow).join(''):grid(ids)):'<p>No saved books yet.</p>'}</section>`
}
function shelves(){
 const ids=state.shelf===1?inProgress.filter(i=>i!==state.current):order.filter(i=>matches(i,state.shelf))
 return `<div class="shelfTabs">${[1,3,2].map(n=>btn('shelf:'+n,groups[n],state.shelf===n?'chosen':'')).join('')}</div><div class="strip" data-scroll="shelf">${ids.map(gridTile).join('')}</div>`
}
function library(d){
 const component={press:pressLibrary,room:roomLibrary,files:fileLibrary}[d]
 return `<div class="library ${pad?'parallel':'scroll'}" data-scroll="library"><section class="front ${pad?'scroll':''}" data-scroll="front">${component(state.current)}</section>${browse(d)}</div>`
}
function pressLibrary(id){
 const b=get(id)
 return head('<div class="mast">Yabai<i>.</i></div>')+`<div class="dateline">${label('Grimmory')}<em>19 December</em>${label('Vol. 12')}</div>
 <div class="feature"><div class="editorial"><i class="indexNo">01</i>
 ${btn('book:'+id,`<h1>${b.title}</h1>${b.author}`,'bigTitle')}
 ${mark(id)}<small>${pageText(id)}</small></div>${openCover(id)}</div>
 ${btn('read:'+id,'Continue reading'+icon('next',27),'cta')}${shelves()}`
}
function roomLibrary(id){
 const idx=inProgress.indexOf(id),b=get(id)
 const prev=inProgress[(idx+inProgress.length-1)%inProgress.length],next=inProgress[(idx+1)%inProgress.length]
 return `<div class="hiFi" style="--glow:${b.colours.accent};--cloth:${b.colours.cloth}">
 ${head('<div class="signal"><i></i> GRIMMORY</div>')}
 <div class="deck" data-swipe>
 ${btn('spin:-1',cover(prev),'behind before','Previous · '+get(prev).title)}
 ${btn('spin:1',cover(next),'behind after','Next · '+get(next).title)}
 ${openCover(id,'now')}<div class="plinth"></div></div>
 <div class="trackTitle">${ib('spin:-1','left','Previous title')}${btn('book:'+id,`<h1>${b.title}</h1>${b.author}`)}${ib('spin:1','right','Next title')}</div>
 <div class="transport">${btn('read:'+id,icon('play',18,true)+' Resume','resume','Continue reading')}<div>${mark(id)}<small>${pageText(id)}<span>${num(idx+1)} / 08</span></small></div></div>
 </div><div class="queue">${label('In rotation')}<div class="reel">${inProgress.map(i=>btn('cue:'+i,cover(i),i===id?'playing':'',get(i).title)).join('')}</div></div>`
}
const tabs=['#d7f56c','#c3b5ff','#ff997b','#9cdbfc','#ffdca1','#bde5dd','#f8b8da','#e5ebbb']
function fileLibrary(id){
 return head('<div class="filebrand">'+icon('stack',26)+' Grimmory</div>')+
 `<div class="fileTitle"><h1>Reading</h1><sup>08</sup></div>
 <div class="drawer">${inProgress.map((i,k)=>{
 const b=get(i),expanded=i===id
 return `<div class="folder ${expanded?'expanded':''}" style="--file:${tabs[k]}">
 ${btn(expanded?'book:'+i:'cue:'+i,`<code>${num(k+1)}</code><b>${b.title}</b><span>${b.percent}%</span>`,'tabline',b.title,'aria-expanded="'+expanded+'"')}
 ${expanded?`<div class="folderBody">${openCover(i)}<div><small>${b.author}</small>${label(b.format+' / '+b.year)}${mark(i)}${pageText(i)}${btn('read:'+i,'Resume'+icon('next'),'resume')}</div></div>`:''}</div>`
 }).join('')}</div>`
}
function fileRow(id){
 const b=get(id)
 return btn('book:'+id,`<code>${num(id)}</code>${cover(id)}<span><b>${b.title}</b><small>${b.author}</small></span><code>${b.percent===100?'✓':b.percent?b.percent+'%':b.format}</code>`,'fileRow')
}
function sessions(id){
 return data.flatMap((list,m)=>list.filter(r=>r[1]===id).map(r=>[...r,m])).reverse()
}
function entries(id){
 const list=sessions(id)
 return list.length?list.map(([day,,a,b,min,h,m])=>btn('visit:'+m+':'+day,`<b>${short(m)} ${day}</b><span>pp. ${a}–${b}</span>${time(min)}${icon('right',16)}`,'entry')).join(''):'<p>No sessions in November or December.</p>'
}
function edition(id){
 const b=get(id)
 return `<div class="edition">${[b.format,b.pages+' pages',b.year,b.language.toUpperCase()].map(v=>'<span>'+v+'</span>').join('')}</div>`
}
function details(d){
 const id=state.id, b=get(id), logs=sessions(id), stars=state.ratings[id]??b.rating
 const title=`<h1>${b.title}</h1><div class="author">${b.author}</div>`
 const action=btn('read:'+id,readingText(id)+icon(d==='room'?'play':'next',22,d==='room'),'cta')
 const stats=`<div class="stats"><span>${pageText(id)}</span><b>${b.percent}%</b></div>${mark(id)}`
 const back=`<div class="top">${btn('back',icon('back')+(state.ret.length?'Back':state.from==='journal'?'Journal':'Library'),'return')}${saveButton(id)}</div>`
 const more=`<section class="more"><div class="subject">${b.genres.join(' · ')}</div>${edition(id)}
 <div class="rating"><b>My rating</b><div>${range(5).map(k=>btn('rate:'+(k+1),icon('star',23,k<stars),k<stars?'rated':'',k+1+' stars')).join('')}</div></div>
 <div class="titleRow"><h2>Reading log</h2>${label(time(sum(logs,r=>r[4])))}</div>${entries(id)}
 <div class="titleRow"><h2>On the same shelf</h2></div>
 <div class="strip" data-scroll="related">${order.filter(i=>i!==id).sort((a,c)=>Number(get(c).genres.some(g=>b.genres.includes(g)))-Number(get(a).genres.some(g=>b.genres.includes(g)))).slice(0,6).map(gridTile).join('')}</div></section>`
 let lead=''
 if(d==='press')lead=`<div class="flyleaf"><div class="editionNo">${label('No. '+num(id))}<em>${b.year}</em></div>${cover(id)}</div><div class="detailTitle">${title}${stats}${action}</div>`
 if(d==='room')lead=`<div class="spotlight">${cover(id)}<div class="plinth"></div></div><div class="detailTitle">${title}${stats}${action}</div>`
 if(d==='files')lead=`<div class="record">${label('Grimmory / '+stamp(id))}${title}<div class="filePair">${cover(id)}<div><strong>${b.percent}<sup>%</sup></strong>${status(id)}${mark(id)}${pageText(id)}</div></div>${action}</div>`
 return `<div class="detail scroll" style="--cloth:${b.colours.cloth};--glow:${b.colours.accent};--file:${tabs[(id+6)%8]}" data-scroll="details">${back}<div class="spread"><section class="lead">${lead}</section>${more}</div></div>`
}
function logInfo(){
 const list=data[state.month],m=months[state.month]
 const minutes=sum(list,r=>r[4]), count=sum(list,r=>r[3]-r[2]+1)
 const titles=[...new Set(list.map(r=>r[1]))].map(id=>({id,t:sum(list.filter(r=>r[1]===id),r=>r[4])})).sort((a,b)=>b.t-a.t)
 return {list,m,minutes,count,titles}
}
function selectMonth(m){
 return `<div class="period">${btn('month:0',icon('left'),'ib','November',state.month?'':'disabled')}<h1>${m}</h1>${btn('month:1',icon('right'),'ib','December',state.month?'disabled':'')}</div>`
}
function dayRecord(row){
 const [day,id,a,b,min,h]=row,book=get(id)
 return btn('book:'+id,`<div class="when"><strong>${num(day)}</strong>${short(state.month)}</div>${cover(id)}<div class="by"><b>${book.title}</b><small>${num(h)}:00 · pp. ${a}–${b}</small></div><em>${time(min)}</em>`,'session'+(state.day===day?' focusDay':''),'','data-day="'+day+'"')
}
function logList(list){
 return `<section class="logList ${pad?'scroll':''}" data-scroll="log"><div class="titleRow"><h2>Sessions <sup>${list.length}</sup></h2>${btn('reverse',icon('sort',17)+(state.session?'Oldest':'Latest'),'reverse')}</div>${(state.session?list:list.slice().reverse()).map(dayRecord).join('')}</section>`
}
function pressJournal({list,m,minutes,count,titles}){
 const best=titles[0], b=get(best.id)
 return `<section class="month ${pad?'scroll':''}" data-scroll="month">
 <div class="dateline">${label('Reading journal')}<em>Yabai.</em>${label('2026')}</div>
 ${selectMonth(m)}<div class="headline">${Math.floor(minutes/60)}<i>h</i> ${num(minutes%60)}<i>m</i></div>
 <div class="summary">${count} pages <i>across</i> ${titles.length} books</div>
 ${btn('book:'+best.id,cover(best.id)+`<div>${label('Most read')}<h2>${b.title}</h2><i>${time(best.t)} with ${b.author}</i></div>`,'most')}
 </section>${logList(list)}`
}
function roomJournal({list,m,minutes,count,titles}){
 return `<section class="month ${pad?'scroll':''}" data-scroll="month">
 <div class="signal"><i></i> READING LOG &nbsp; / &nbsp; 2026</div>${selectMonth(m)}
 <div class="digital"><strong>${time(minutes)}</strong><span>${count} pages<br>${list.length} sessions</span></div>
 ${label('Heavy rotation')}
 <div class="ranks">${titles.map(({id,t},i)=>btn('book:'+id,`<code>${num(i+1)}</code>${cover(id)}<div><div class="stats"><b>${get(id).title}</b>${time(t)}</div>
 <span class="vu"><i style="width:${100*t/titles[0].t}%"></i></span></div>`,'track')).join('')}</div>
 </section>${logList(list)}`
}
function fileJournal({list,m,minutes,count,titles}){
 const idx=state.month,month=idx+10,offset=(new Date(2026,month,1).getDay()+6)%7
 const row=list.find(r=>r[0]===state.day)
 return `<section class="month ${pad?'scroll':''}" data-scroll="month">
 <div class="filebrand">${icon('stack',24)} Journal / 2026</div>${selectMonth(m)}
 <div class="calendar">${['M','T','W','T','F','S','S'].map(s=>'<small>'+s+'</small>').join('')}${'<span></span>'.repeat(offset)}
 ${range(30+idx).map(i=>{
 const hit=list.find(r=>r[0]===i+1)
 return btn('day:'+(i+1),'<span>'+(i+1)+'</span>'+(hit?cover(hit[1]):''),'date '+(state.day===i+1?'picked':''),m+' '+(i+1)+(hit?', '+get(hit[1]).title:', no reading'))
 }).join('')}</div>
 <div class="totals">${time(minutes)} &nbsp; / &nbsp; ${count} pages &nbsp; / &nbsp; ${titles.length} books</div></section>
 <div class="dayFile ${pad?'scroll':''}" data-scroll="day"><div class="fileTitle"><h2>${m} ${state.day}</h2>${label('2026')}</div>
 ${row?btn('book:'+row[1],cover(row[1])+`<div><h2>${get(row[1]).title}</h2>${get(row[1]).author}<div class="entry">${time(row[4])} · pp. ${row[2]}–${row[3]}</div>${icon('next',30)}</div>`,'daily'):'<p>No reading logged.</p>'}
 <div class="titleRow"><h2>By book</h2></div>${titles.map(({id,t})=>rowWithTime(id,t)).join('')}</div>`
}
function rowWithTime(id,t){return row(id,time(t)+' this month')}
function journal(d){
 return `<div class="journal ${pad?'parallel':'scroll'}" data-scroll="journal">${({press:pressJournal,room:roomJournal,files:fileJournal})[d](logInfo())}</div>`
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
 const unit=$('.frame.'+direction)||$('.frame')
 if(!unit)return
 for(const el of $$('[data-scroll]',unit))state.scroll[el.dataset.scroll]=[el.scrollLeft,el.scrollTop]
}
function navigate(page){
 state.popup=''
 state.ret=[]
 if(page==='details') {
   if(state.page!=='details'){state.from=state.page;state.id=state.current}
 }else state.from=page
 state.page=page
 state.scroll={}
}
function dispatch(cmd){
 remember()
 const [a,v,w]=cmd.split(':'),n=+v
 if(a==='book'){
   if(state.page==='details')state.ret.push({id:state.id,scroll:state.scroll.details,related:state.scroll.related})
   else state.from=state.page
   state.id=n;state.page='details';state.popup='';delete state.scroll.details;delete state.scroll.related
 }else if(a==='back'){
   const prev=state.ret.pop()
   if(prev){state.id=prev.id;state.scroll.details=prev.scroll;state.scroll.related=prev.related}
   else state.page=state.from
 }else if(a==='library'||a==='journal')navigate(a)
 else if(['saved','search','sort','filters'].includes(a)){state.popup=a;state.query=''}
 else if(a==='close')state.popup=''
 else if(a==='save')state.saved=saved(n)?state.saved.filter(i=>i!==n):[n,...state.saved]
 else if(a==='rate')state.ratings[state.id]=(state.ratings[state.id]??get(state.id).rating)===n?0:n
 else if(a==='read'){
   state.id=n;state.popup='reader';state.reader=get(n).percent===100?1:pos(n)||1
 }else if(a==='leaf')state.reader+=n
 else if(a==='cue'||a==='spin'){
   state.current=a==='cue'?n:inProgress[(inProgress.indexOf(state.current)+n+inProgress.length)%inProgress.length]
   if(state.page==='library')state.id=state.current
 }else if(a==='month'||a==='visit'){
   state.month=n;state.day=a==='visit'?+w:data[n].at(-1)[0];navigate('journal')
 }else if(a==='day'){state.day=n;delete state.scroll.day}
 else if(a==='reverse'){state.session=!state.session;delete state.scroll.log}
 else if(a==='shelf'){state.shelf=n;delete state.scroll.shelf}
 else if(a==='filter'||a==='order'||a==='dense'){
   if(a==='dense')state.small=!state.small
   else state[a==='order'?'sort':'filter']=n
   state.popup='';delete state.scroll.catalog
 }
 render(a)
 if(a==='visit'||a==='day'){
   for(const target of $$('.focusDay,.dayFile')){
     const pane=target.closest('.scroll')
     if(target!==pane)pane.scrollTop+=target.getBoundingClientRect().top/scaleOf(target)-pane.getBoundingClientRect().top/scaleOf(target)-92
   }
 }
 if(a==='cue'){
   for(const folder of $$('.expanded')){
     const pane=folder.closest('.scroll')
     const dy=(folder.getBoundingClientRect().bottom-pane.getBoundingClientRect().bottom)/scaleOf(folder)
     if(dy>(pad?-10:-103))pane.scrollTop+=dy+(pad?12:110)
   }
 }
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
 <div class="wrap"><div class="frame ${d} ${pad?'pad':'phone'}" data-style="${d}">
 <div class="surface" ${state.popup?'inert':''}>${!pad?statusBar:''}
 ${state.page==='details'?'':navigation(d)}
 <div class="view">${({library,details,journal})[state.page](d)}</div></div>${panel()}${pad?'':'<i class="homebar"></i>'}
 </div></div></div>`).join('')
 if(!reason||['book','back','journal','library','direction','page','device','month','visit'].includes(reason))stage.classList.add('appear')
 for(const e of $$('[data-scroll]')){
   const xy=state.scroll[e.dataset.scroll]
   if(xy){e.scrollTop=xy[1];e.scrollLeft=xy[0]}
 }
 for(const e of $$('.playing')){const r=e.parentNode;r.scrollLeft=e.offsetLeft-(r.clientWidth-e.offsetWidth)/2}
 if(reason==='spin'||reason==='cue')stage.classList.add('change')
 if(state.popup) {
   const frame=$('.frame.'+direction)||$('.frame')
   $('input,.sheet .top button',frame)?.focus({preventScroll:true})
   if(state.popup==='search')$('input',frame).focus({preventScroll:true})
 }
 for(const key of ['device','dir','page','tool']){
   const v={device:pad?'pad':'phone',dir:compare?'':direction,page:state.page}[key]
   for(const e of $$('[data-'+key+']'))e.setAttribute('aria-pressed',String(key==='tool'?(e.dataset.tool==='compare'?compare:e.dataset.tool==='zoom'?zoom:false):e.dataset[key]===v))
 }
 const hints={
 library:{press:'Open the cover or flip through In progress, Unread and Finished.',room:'Swipe the book or pick a jacket in the row below. Tap the centre book for details.',files:'Tap a file to unfold it. Open its cover for the full record.'},
 details:{press:'Save this edition, give it a rating or open a date in the reading log.',room:'Try the reading preview, then open a session in the log.',files:'Open a dated entry to jump to the calendar.'},
 journal:{press:'Change month or open a book from the session list.',room:'Explore your most-read titles or change the month.',files:'Select a day to see what you read. Tap the book to open it.'}}
 $('#hint').textContent=compare?'Compare the same selection across all three. Choose a heading to focus on one.':hints[state.page][direction]
 const u=new URLSearchParams({dir:direction,device:pad?'pad':'phone',page:state.page,id:state.id,current:state.current})
 if(compare)u.set('compare','1')
 try{history.replaceState(null,'','#'+u)}catch{}
 fit()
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
let startX=null,ignore=false
document.addEventListener('pointerdown',e=>{ignore=false;startX=e.target.closest('[data-swipe]')?e.clientX:null})
document.addEventListener('pointerup',e=>{
 if(startX!==null&&Math.abs(startX-e.clientX)>32){
   ignore=true;dispatch('spin:'+(startX>e.clientX?1:-1))
 }
 startX=null
})
document.addEventListener('pointercancel',()=>startX=null)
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
 else if(tool==='reset')state=initial()
 else if(tool==='compare'){compare=!compare;zoom=false;state.scroll={}}
 else if(tool==='zoom')zoom=!zoom
 render(dir?'direction':page?'page':device?'device':'')
})
document.addEventListener('keydown',e=>{
 if(e.key==='Escape'){
   if(state.popup)dispatch('close')
   else if(state.page==='details')dispatch('back')
   else if(zoom){zoom=false;fit();render()}
 }
 if(e.target.matches('input')||state.popup)return
 if(['ArrowRight','ArrowLeft'].includes(e.key)&&state.page==='library'&&(compare||direction==='room'))dispatch('spin:'+(e.key==='ArrowRight'?1:-1))
})
window.addEventListener('resize',fit)
render()
