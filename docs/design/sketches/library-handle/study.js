'use strict'
// Local Loop glyphs shared with the reading-status drawings.
// Corresponding LoopIcons paths, in a 24-unit view box.
const paths = {
  EmptyRing:'M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0',
  Addlist: 'M4 5h16M4 11h10M4 17h6M18 14v8m-4-4h8',
  Book: 'M12 6Q8 3 2 5v14q6-2 10 1 4-3 10 1V5q-6-2-10 1v14',
  Check: 'M4 12l5 5L20 6',
  Close: 'M6 6l12 12M6 18L18 6',
  Down: 'M5 9l7 7 7-7',
  Download: 'M12 3v12m-5-5 5 5 5-5M4 16v2a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-2',
  Finish: 'M21 12a9 9 0 1 1-9-9q2 0 3.5.7M8 11l4 4 9-10',
  Gear: 'M10 2h4l.7 2.4 2 .8 2.3-1.1L21 6l-1 2.3.8 2L23 11v2l-2.2.7-.8 2 1 2.3-2 2-2.3-1.1-2 .8L14 22h-4l-.7-2.3-2-.8L5 20l-2-2 1.1-2.3-.8-2L1 13v-2l2.3-.7.8-2L3 6l2-1.9 2.3 1.1 2-.8ZM8.1 12a3.9 3.9 0 1 0 7.8 0 3.9 3.9 0 1 0-7.8 0',
  HidePane: 'M5.8 4h12.4a3.3 3.3 0 0 1 3.3 3.3v9.4a3.3 3.3 0 0 1-3.3 3.3H5.8a3.3 3.3 0 0 1-3.3-3.3V7.3A3.3 3.3 0 0 1 5.8 4ZM9 4v16 M17 9l-3 3 3 3',
  History: 'M3.5 8.5a9.3 9.3 0 1 1-.2 6.5M2 4v5h5m5-2v5l3.5 2',
  Left: 'M15 5l-7 7 7 7',
  ListsY: 'M5 6h12v15H5zM8 3h12v15M9 10h4M9 14h2',
  More: 'M5 12h.2M12 12h.2M19 12h.2',
  Next: 'M4 12h16M13 5l7 7-7 7',
  Pause: 'M8 5v14M16 5v14',
  PileN: 'M8 4.5h8v15H8ZM4.5 7.5v9M1.8 9.5v5M19.5 7.5v9M22.2 9.5v5',
  Play: 'M6 4l13 8-13 8Z',
  RefineY: 'M3 7h3m6 0h9M3 17h9m6 0h3M12 7a3 3 0 1 1-6 0 3 3 0 0 1 6 0M18 17a3 3 0 1 1-6 0 3 3 0 0 1 6 0',
  Right: 'M9 5l7 7-7 7',
  Saved: 'M5 4v16h14M5 4h14v16M9 10l2 2 4-4M5 16h14',
  Search: 'M16 16l5 5M18 10.5a7.5 7.5 0 1 1-15 0 7.5 7.5 0 1 1 15 0',
  SequenceY: 'M3 5h11M3 11h8M3 17h5M18 5v15l-4-4m4 4 4-4',
  ShelfY: 'M4 4v16M8 4v16M13 5l4-1 4 15-4 1Z',
  StopY: 'M7 7h10v10H7Z',
  SyncY: 'M3 10a9 9 0 0 1 16-4l2 3M21 4v5h-5M21 14a9 9 0 0 1-16 4l-2-3M3 20v-5h5',
}

// From screens/base/catalog.json. Reading order and sample states belong to this drawing.
const books = [
  [3,"The Salt Orchard","Ines Marlow","EPUB",276,71,false],
  [5,"Glass Meridian","J. R. Okafor","EPUB",684,33,true],
  [20,"How to Lose a Moon","Dee Calloway","EPUB",308,88,false],
  [23,"A Parliament of Ravens","Pip Hallow","EPUB",376,24,true],
  [9,"A Field Guide to Fog","Mae Blake","EPUB",232,45,false],
  [17,"Brass Equator","J. R. Okafor","EPUB",712,12,true],
  [30,"Nine Rooms in the Dark","Liv Reed","EPUB",266,18,false],
  [2,"Moths of Lisbon","Paulo Serra","EPUB",318,100,false],
  [1,"The Lantern Keepers","Oona Fitch","EPUB",412,100,true],
  [14,"Orchard of Bones","Liv Reed","EPUB",298,100,true],
  [15,"The Lantern Road","Oona Fitch","EPUB",448,100,true],
  [16,"The Last Lantern","Oona Fitch","EPUB",502,0,true],
  [33,"Hollow Mountain","Wren Ashby","EPUB",468,0,true],
  [7,"Paper Cranes","Hana Moriya","PDF",196,0,false],
  [28,"Winter Arithmetic","Sabine Kroll","EPUB",288,0,false],
  [8,"Quiet Engines","Neil Voss","PDF",388,0,false],
  [35,"The Thursday Orchestra","Tomas Reyes","EPUB",336,0,false],
  [18,"Small Weather","Tomas Reyes","EPUB",244,100,false],
  [19,"The Mapmaker’s Daughter","Wren Ashby","EPUB",432,100,false],
  [21,"Bread and Static","Noor Halabi","EPUB",208,100,false],
  [24,"Low Tide Kitchen","Marguerite Sol","PDF",264,0,false],
  [29,"The Honey Thieves","Abel Quist","EPUB",302,100,false],
  [31,"Letters to a Lighthouse","Rae Moore","EPUB",318,100,false],
  [32,"The Slow Machine","Neil Voss","EPUB",252,0,false],
  [36,"Ink & Anchor","Hana Moriya","PDF",180,0,false],
  [13,"Saltwater Psalms","Rae Moore","EPUB",112,100,false],
  [11,"The Glass Hours","Jacinta Hill","EPUB",356,100,false],
  [27,"A Short History of Doors","Felix Arden","EPUB",324,100,false]
].map(([id,title,author,format,pages,pct,fantasy])=>({id,title,author,format,pages,pct,fantasy}))

// The one BookOrbit fixture has two set-aside titles. All counts come from these rows.
const states = ['All titles','In progress','On hold','Dropped','Not started','Finished']
const glyphs = ['ShelfY','Book','Pause','StopY','EmptyRing','Finish']
for(const b of books){
  if (b.id===2 || b.id===11) b.pct = b.id===2 ? 40 : 25
  b.state = b.id===2 ? 2 : b.id===11 ? 3 : b.pct===100 ? 5 : b.pct ? 1 : 4
}
const reading = books.filter(b=>b.state===1)
const ideas = {
  resume:['A','Back to reading','Bring back just the front book. Continue without losing a search, a filter or a place in the grid.','The front book can be outside the results. Its source stays visible.','Try Fantasy. The Salt Orchard stays within reach, even though it isn’t fantasy.'],
  view:['B','Change the view','See what narrows the grid. Remove one choice or switch reading status and keep the other filters.','Fast for comparing counts. A second place to edit filters needs to stay in sync.','Choose Not started, or remove a value. The counts follow the remaining filters.'],
  focus:['C','Book in focus','Pull for the first book in view. Check its place, read it or act on it without leaving the grid.','Useful for browsing. The target needs to stay put while columns change.','Use the arrows to compare books. Close the pane, scroll and pull again to change the starting book.']
}
const key = document.body.dataset.study
const params = new URLSearchParams(location.search)
const $ = (sel,root=document)=>root.querySelector(sel)
const all = (sel,root=document)=>[...root.querySelectorAll(sel)]
const icon = (name,n=20)=>`<svg aria-hidden="true" width="${n}" height="${n}" viewBox="0 0 24 24" stroke-width="${name==='More'?3:1.9}"><path d="${paths[name]}"/></svg>`
const cover = (b,mark=false)=>`<span class="cover"><img alt="${mark?'':b.title}" src="../../loop-system/screens/base/covers/${b.id}.jpg">${mark?`<i>${icon(glyphs[b.state],16)}</i>`:''}</span>`
const progress = b=>`<span class="progress"><i style="width:${b.pct}%"></i></span>`
const cmd = (action,face,cls='',label='',attrs='')=>`<button type="button" class="${cls}" data-do="${action}" ${label?`aria-label="${label}"`:''} ${attrs}>${face}</button>`
const link = (id,name)=>`<a href="${id}.html" ${id===key?'aria-current="page"':''}>${name}</a>`
const entries = Object.entries(ideas)
$('header').innerHTML=`<a class="word" href="index.html">yabai <span>/ &nbsp;Library handle</span></a><nav>${link('index','Compare')}${entries.map(([id,[letter,name]])=>link(id,letter+' · '+name)).join('')}</nav>`
const root = $('#examples')
let mode = params.get('mode')==='paper'?'paper':'graphite'
let scene = ['filtered','all','progress'].includes(params.get('scene'))?params.get('scene'):'progress'
let status, filters, focus, front, results, total, home
const choices = ['Fantasy','300–500 pages']
const matches = b=>(!filters.has(0)||b.fantasy)&&(!filters.has(1)||(b.pages>=300&&b.pages<=500))
const count = i=>books.filter(b=>matches(b)&&(!i||b.state===i)).length
const time = b=>Math.round(b.pages*b.pct/100)
const readLabel = b=>b.state===5?'Read again':b.pct?'Continue':'Read'
const clock = `<div class="clock"><b>9:41</b><svg width="68" height="16" viewBox="0 0 68 16" stroke-width="1.6">
  <path d="M2 12v-2m4 2V8m4 4V6m4 6V3" stroke-width="2.6"/><path d="M21 6q7-6 14 0m-11 3q4-4 8 0m-5 3q1-1 2 0M66 7v2"/>
  <rect x="42" y="3" rx="3" width="21" height="10"/><rect x="44" y="5" rx="1" width="15" height="6" fill="currentColor" stroke="none"/></svg></div>`
function nav(wide){
  const tabs=wide?[['ShelfY','BookOrbit'],['Book','Kavita'],['ShelfY','Grimmory'],['Saved','Local']]:[['ShelfY','Library']]
  tabs.push(['ListsY','Lists'],['History','Journal'],['Gear','Settings'])
  return `<div class="${wide?'rail':'dock'}">${tabs.map(([glyph,title],i)=>`<span ${i?'':'aria-current="page"'}>${icon(glyph,23)}${title}</span>`).join('')}</div>`
}
const tools = `<span class="round">${icon('Download',18)}</span><span class="round">${icon('More',18)}</span>`
const source = `<div class="source">BookOrbit ${icon('Down',16)}<span class="grow"></span>${tools}</div>`
function chip(i){
  const name = i===2?states[5]:choices[i]
  return cmd('remove'+i,name+icon('Close',15),'chip','Remove '+name)
}
function grid(wide){
  const applied=[...filters,...(status===5?[2]:[])]
  const title=status===5?states[0]:states[status]
  const num=results.length+(applied.length?' of '+total:'')
  return `<div class="sheet catalog ${wide?'side':''}">
    ${cmd('grip','','grip','Close pane')}
    ${wide?'':source}
    <div class="commands"><div class="heading">${title} ${icon('Down',15)} <small>${num}</small></div>
      <span class="grow"></span>
      ${wide&&home?cmd('pane',icon('HidePane',18),'round','Toggle reading pane'):''}
      <div class="joined"><span>${icon('Search',18)}${wide?'Search':''}</span>
      <span>${icon('RefineY',18)}${wide?'Filter':''}${applied.length?' '+applied.length:''}</span>
      <span>${icon('SequenceY',18)}${wide?'Last read':''}</span></div>${wide?tools:''}</div>
    ${applied.length?`<div class="chips">${applied.map(chip).join('')}</div>`:''}
    <div class="scroll"><div class="grid">${results.map((b,i)=>`<div class="tile" data-i="${i}" aria-label="${b.title}, ${states[b.state]}">
      ${cover(b,true)}<div class="line">${b.pct&&b.pct<100?progress(b):''}</div>
      <div class="caption"><span>${b.title}</span>${icon('More',17)}</div>
      <div class="by">${b.author}</div><div class="by">${[2,3].includes(b.state)?states[b.state]+' · ':''}${b.state===5?'Finished':b.pct?b.pct+'%':''}</div>
    </div>`).join('')}</div></div></div>`
}
function resume(wide){
  const b=reading[front]
  const countButton=cmd('progress',icon('PileN')+reading.length+(wide?' in progress':''),'glass count','Show In progress')
  const label=results.includes(b)?'Reading now':'Outside this view'
  const where=home?`${front+1} of ${reading.length}`:'BookOrbit · '+label
  const top=wide?`<span>${where}</span>${home?countButton:''}`:
    `<b>BookOrbit ${icon('Down',14)}</b><span class="grow"></span>${home?countButton:label}${tools}`
  const pile=home?[-2,-1,0,1,2].map(offset=>{
    const item=reading[(front+offset+reading.length)%reading.length]
    return cmd(offset?'turn'+offset:'read',cover(item),'jacket',offset?'Bring '+item.title+' forward':'Continue '+item.title)
  }).join(''):cmd('read',cover(b),'jacket','Continue '+b.title)
  return `<div class="resume">${home&&!wide?cmd("read",cover(b)+"<span>"+b.title+progress(b)+"</span>","mini-book"):""}<div class="over">${top}</div><div class="pile">${pile}</div>
    <div class="facts"><div class="name ${b.title.length>17?"long":""}">${b.title} ${icon('More')}</div>${b.author}${progress(b)}
    <div class="place"><b>${b.pct}%</b><span>Page ${time(b)}</span><span>${Math.ceil((b.pages-time(b))/40)} hr left</span></div>
    ${wide?cmd('read','Continue','glass go'):home?`<div class="position">${where}</div>`:''}</div></div>`
}
function changeView(){
  const rows=[4,1,5,2,3].map(i=>cmd('status'+i,icon(glyphs[i],24)+`<span>${states[i]}</span><b>${count(i)}</b>`,'setting','',`aria-pressed="${status===i}" ${!count(i)&&status!==i?'disabled':''}`)).join('')
  return `<div class="change"><div class="section">BookOrbit <span>${results.length} of ${books.length} titles</span></div>
    <div class="chips">${[...filters].map(chip).join('')}${cmd('all','Clear all','clear')}</div>
    <div class="group">Reading status</div>${rows}</div>`
}
function inspect(){
  const b=results[focus]
  const acts=[['Finish',b.state===5?'Mark unread':'Mark finished'],['Download','Download'],['Addlist','Add to list']]
  return `<div class="inspect"><div class="step">${cmd('previous',icon('Left'),'round glass','Previous book',focus===0?'disabled':'')}
    ${focus+1} of ${results.length} ${cmd('next',icon('Right'),'round glass','Next book',focus===results.length-1?'disabled':'')}</div>
    <div class="jacket-head">${cover(b)}<div><small>${b.format} · ${b.pages} pages</small><div class="t-book">${b.title}</div>${b.author}</div></div>
    <div class="status"><b>${b.pct}%</b>${icon(glyphs[b.state],18)} ${states[b.state]} ${icon('Down',15)}</div>${progress(b)}
    <div class="keys">${acts.map(([i,t])=>`<div><span class="glass">${icon(i,23)}</span>${t}</div>`).join('')}</div>
    ${cmd('read',readLabel(b)+(b.state===1?' · page '+time(b):''),'glass go')}</div>`
}
function back(id,wide){
  const content=home||id==='resume'?resume(wide):id==='view'?changeView():inspect()
  const strip=wide&&home?`<div class="strip">${[...reading.slice(front),...reading.slice(0,front)].map(b=>`<div>${cover(b)}${progress(b)}</div>`).join('')}</div>`:''
  return `<section class="behind">${content}</section>${strip}`
}

function device(id,wide){
  return `<div class="frame"><div class="screen back-layer ${home?'home':''} ${wide?'tablet':'phone'}" data-id="${id}">
    ${clock}<div class="safe">${wide?nav(true):''}${back(id,wide)}${grid(wide)}${wide?'':nav(false)}</div></div></div>`
}
const wideOf = el=>el.classList.contains('tablet')
const stops = el=>wideOf(el)?home?[0,88,196,488]:[0,88,488]:[home?59:12,!home&&el.dataset.id==='view'?472:432]
const last = arr=>arr[arr.length-1]
function position(el,x){
  const wide=wideOf(el), open=x===last(stops(el))
  el.style.setProperty('--edge',x+'px')
  el.dataset.edge=x
  el.classList.toggle('open',open)
  el.classList.toggle('full',wide&&x===0)
  el.classList.toggle('narrow',wide&&x===196)
  $('.behind',el).inert=!open
  if(wide) $('.rail',el).inert=x===0
  if(home&&!wide) $('.behind',el).inert=false
  const label=home?'reading pane':ideas[el.dataset.id][1]
  const grip=$('.grip',el)
  grip.setAttribute('aria-label',wide&&!x?'Show navigation':(open?'Close ':'Show ')+label)
  grip.setAttribute('aria-expanded',open)
  if(home&&!wide) $('.resume',el).classList.toggle('mini',!open)
  if(wide&&home) $('[data-do=pane]',el).setAttribute('aria-label',open?'Hide reading pane':'Show reading pane')
  if(wide) $('.grid',el).style.gridTemplateColumns=`repeat(${x>342?4:x>142?5:6},minmax(0,1fr))`
  if(key!=='index'){
    const name=wide?({0:'Full window',88:'Rail',196:'Strip',488:'Pane'})[x]:open?'Open':'Up'
    all('[data-stop]',el.closest('article')).forEach(b=>b.setAttribute('aria-pressed',b.textContent===name))
  }
}
function anchor(el){
  const area=$('.scroll',el),top=area.getBoundingClientRect().top
  const item=all('.tile',area).find(t=>t.getBoundingClientRect().top>=top-1)||$('.tile',area)
  return item?+item.dataset.i:0
}
function settle(el,x,i=anchor(el)){
  if(!home&&el.dataset.id==='focus'&&x===last(stops(el))&&!el.classList.contains('open')){
    focus=i
    all('.behind').forEach(p=>p.innerHTML=inspect())
  }
  position(el,x)
  const area=$('.scroll',el)
  if(wideOf(el)&&area.scrollTop&&i) area.scrollTop=all('.tile',el)[i].offsetTop
}
function drag(el){
  const grip=$('.grip',el), wide=wideOf(el)
  let start, moved=false, x, from, lastAt, before, v, initialBook
  const point=e=>(wide?e.clientX:e.clientY)/Number(el.dataset.scale)
  grip.onpointerdown=e=>{
    if(!e.isPrimary||e.button!==0)return
    grip.setPointerCapture(e.pointerId)
    initialBook=anchor(el)
    before=start=point(e); lastAt=e.timeStamp
    from=x=+el.dataset.edge; moved=false; v=0
  }
  grip.onpointermove=e=>{
    if(start===undefined||!grip.hasPointerCapture(e.pointerId))return
    const here=point(e), delta=here-start
    if(!moved&&Math.abs(delta)<4)return
    moved=true
    const places=stops(el)
    v=(here-before)*1000/Math.max(1,e.timeStamp-lastAt)
    before=here; lastAt=e.timeStamp
    x=Math.max(places[0],Math.min(last(places),from+delta))
    el.classList.add('dragging')
    el.style.setProperty('--edge',x+'px')
    el.classList.toggle('full',wide&&x===0)
    if(!wide&&home) $('.resume',el).classList.remove('mini')
  }
  grip.onpointerup=grip.onpointercancel=e=>{
    if(start===undefined)return
    start=undefined
    el.classList.remove('dragging')
    if(!moved)return
    const places=stops(el)
    let target=places.reduce((a,b)=>Math.abs(x-a)<=Math.abs(x-b)?a:b)
    if(e.timeStamp-lastAt<90&&Math.abs(v)>(wide?250:120))
      target=(v>0?places.find(s=>s>=x):places.findLast(s=>s<=x))??target
    else if(!wide) target=x>places[1]-.42*(places[1]-places[0])?places[1]:places[0]
    settle(el,e.type==='pointercancel'?from:target,initialBook)
  }
  grip.onclick=e=>{
    if(moved&&e.detail){moved=false;return}
    const places=stops(el)
    settle(el,wide&&+el.dataset.edge===0?88:el.classList.contains('open')?(wide?88:places[0]):last(places))
  }
  grip.onkeydown=e=>{
    const dir=wide?['ArrowLeft','ArrowRight']:['ArrowUp','ArrowDown']
    if(!dir.includes(e.key))return
    e.preventDefault()
    const places=stops(el)
    settle(el,places[places.indexOf(+el.dataset.edge)+(e.key===dir[0]?-1:1)]??+el.dataset.edge)
  }
}
function fit(){
  all('.frame').forEach(frame=>{
    const el=frame.firstElementChild, scale=frame.clientWidth/(wideOf(el)?1280:390)
    el.dataset.scale=scale
    el.style.transform=`scale(${scale})`
    frame.style.height=scale*(wideOf(el)?800:844)+'px'
  })
}
function board(wide){
  const labels=wide?(home?['Full window','Rail','Strip','Pane']:['Full window','Rail','Pane']):['Up','Open']
  return `<article><div class="bar"><strong>${wide?'Landscape tablet':'Phone'}</strong>
    <div class="switch">${labels.map((t,i)=>cmd('stop',t,'','',`data-stop="${i}"`)).join('')}</div></div>
    ${device(key,wide)}</article>`
}
function draw(keep=false){
  const old=keep?all('.screen').map(el=>[+el.dataset.edge,$('.scroll',el).scrollTop]):[]
  document.body.dataset.mode=mode
  home=!status&&!filters.size
  total=books.filter(b=>!status||status===5||b.state===status).length
  results=books.filter(b=>matches(b)&&(!status||b.state===status))
  const themes=['graphite','paper'].map(m=>cmd(m,m==='graphite'?'Graphite':'Paper','','',`aria-pressed="${mode===m}"`)).join('')
  const options=[['progress','In progress'],['filtered','Fantasy · 300–500 pages'],['all','All titles']].map(([i,t])=>cmd(i,t,'','',`aria-pressed="${i===scene}"`)).join('')
  const control=`<div class="bar options"><div class="switch">${options}</div><div class="switch">${themes}</div></div>`
  if(key==='index'){
    $('.lead').textContent='At the rail, pulling right does nothing in a filtered library. Here are three things the sheet could uncover. Choose a drawing to try the handle on both sizes.'
    root.innerHTML=control+`<div class="compare">${entries.map(([id,[letter,title,desc]])=>`<a href="${id}.html?mode=${mode}&scene=${scene}">
      <div class="board-title"><b>${letter}</b> ${title} ${icon('Next')}</div>
      <div inert>${device(id,false)}</div><p>${desc}</p></a>`).join('')}</div>
      <p class="pick"><b>My pick · A</b> One familiar book and one way back to it. The filtered grid keeps its place.</p>`
  }else{
    $('.lead').textContent=ideas[key][2]
    root.innerHTML=control+`<div class="boards">${board(true)}${board(false)}</div>
      <div class="help"><p><b>Try the handle</b> · Tap or drag the sheet’s grip. Use the stops above each drawing or arrow keys on the grip.</p>
      <p>${home?'All three keep the regular pile here. Tap a neighbour or the number above the covers.':ideas[key][4]} <span role="status"></span></p></div>
      <p class="trade">${ideas[key][3]} The reader, toolbars and book actions are illustrations. No account is connected.</p>`
  }
  all('.screen').forEach((el,i)=>{
    const x=old[i]?.[0]
    position(el,stops(el).includes(x)?x:last(stops(el)))
    if(key!=='index')drag(el)
    if(old[i])$('.scroll',el).scrollTop=old[i][1]
  })
  fit()
}
function reset(s){
  scene=s;status=s==='progress'?1:0;filters=new Set(s==='filtered'?[0,1]:[])
  focus=front=0
  draw()
}
root.onclick=e=>{
  const button=e.target.closest('button')
  if(!button)return
  const action=button.dataset.do
  if(action==='grip')return
  if(action==='stop'){
    const el=$('.screen',button.closest('article'))
    return settle(el,stops(el)[+button.dataset.stop])
  }
  if(action==='pane'){
    const el=button.closest('.screen')
    return settle(el,+el.dataset.edge===488?196:488)
  }
  if(['graphite','paper'].includes(action)){mode=action;return draw(true)}
  if(['filtered','all','progress'].includes(action))return reset(action)
  if(action==='read'){
    const b=key==='focus'&&!home?results[focus]:reading[front]
    $('[role=status]').textContent=`Reader destination · ${b.title}, page ${b.state===1?time(b):1}.`
    return
  }
  if(action.startsWith('turn'))front=(front+Number(action.slice(4))+reading.length)%reading.length
  if(action==='next'||action==='previous')focus+=action==='next'?1:-1
  if(action.startsWith('remove')||action.startsWith('status')){
    const i=+action.at(-1)
    if(action.startsWith('status'))status=status===i?0:i
    else if(i===2)status=0
    else filters.delete(i)
    focus=0;scene=status===1&&!filters.size?'progress':!status&&!filters.size?'all':'custom'
    return draw()
  }
  draw(true)
}
window.addEventListener('resize',fit)
reset(scene)

