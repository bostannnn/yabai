'use strict'
// Local fixture captions from screens/base/catalog.json. Progress is illustrative.
const books = {
  1: ["The Lantern Keepers", "Oona Fitch"],
  2: ["Moths of Lisbon", "Paulo Serra"],
  3: ["The Salt Orchard", "Ines Marlow"],
  5: ["Glass Meridian", "J. R. Okafor"],
  6: ["Star Courier #2", "M. Aster"],
  7: ["Paper Cranes", "Hana Moriya"],
  8: ["Quiet Engines", "Neil Voss"],
  9: ["A Field Guide to Fog", "Mae Blake"],
  11: ["The Glass Hours", "Jacinta Hill"],
  12: ["Night Ferry", "Ken Lowe"],
  13: ["Saltwater Psalms", "Rae Moore"],
  14: ["Orchard of Bones", "Liv Reed"],
  15: ["The Lantern Road", "Oona Fitch"],
  16: ["The Last Lantern", "Oona Fitch"],
  17: ["Brass Equator", "J. R. Okafor"],
  18: ["Small Weather", "Tomas Reyes"],
  19: ["The Mapmaker’s Daughter", "Wren Ashby"],
  20: ["How to Lose a Moon", "Dee Calloway"],
  21: ["Bread and Static", "Noor Halabi"],
  23: ["A Parliament of Ravens", "Pip Hallow"],
  24: ["Low Tide Kitchen", "Marguerite Sol"],
  25: ["Star Courier #1", "M. Aster"],
  26: ["Star Courier #3", "M. Aster"],
  27: ["A Short History of Doors", "Felix Arden"],
  28: ["Winter Arithmetic", "Sabine Kroll"],
  29: ["The Honey Thieves", "Abel Quist"],
  30: ["Nine Rooms in the Dark", "Liv Reed"],
  31: ["Letters to a Lighthouse", "Rae Moore"],
  32: ["The Slow Machine", "Neil Voss"],
  33: ["Hollow Mountain", "Wren Ashby"],
  35: ["The Thursday Orchestra", "Tomas Reyes"],
  36: ["Ink & Anchor", "Hana Moriya"],
}
// Corresponding LoopIcons paths, in a 24-unit view box.
const paths = {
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

const scene = document.body.dataset.scene
const studies = {
  index: {
    prompt: 'Tap the status beside 42% or try the rows below the actions.',
    steps: ['In progress', 'On hold', 'Dropped'],
    a: ['By the percentage', 'The status opens a short menu. All three keys stay in reach.'],
    b: ['Two rows', 'The actions are easy to find, but push the synopsis down.']
  },
  series: {
    prompt: 'Set aside issues 2 and 3 together. Issue 1 is finished.',
    steps: ['In progress', 'On hold', 'Dropped'],
    a: ['In More', 'Show the scope once in Library options. Leave the grid in place.'],
    b: ['Above the issues', 'A visible row makes the scope clear but costs a row of space.']
  },
  filters: {
    prompt: 'Pick either state or both. Show books to try the chips.',
    steps: ['Filters', 'Results'],
    a: ['Count bars', 'Keep the counts visible after a pick. Wrap after three on phones.'],
    b: ['Facet buttons', 'Shorter, but a check takes the place of each selected count.']
  },
  library: {
    prompt: 'Compare the same two books under their covers and in Tagged books.',
    steps: ['Grid', 'Rows'],
    a: ['Name the state', 'Keep the art bright. The words explain why progress stopped.'],
    b: ['Leave it to details', 'The captions stay quiet, but both books still look active.']
  },
  pile: {
    prompt: 'One on hold and one dropped leave 31. Compare the heading menus.',
    steps: ['Before · 33', 'After · 31', 'Heading menu'],
    a: ['Keep the count', 'Use Filter to find both groups. The pile has one job.'],
    b: ['Add shortcuts', 'Two more choices in the heading save a tap but repeat Filters.']
  },
  offline: {
    prompt: 'This copy is on the device. Change its status while the server is offline.',
    steps: ['Waiting', 'Synced'],
    a: ['Keep a line', 'The note lasts until the server accepts the change.'],
    b: ['Show a toast', 'Less space, but someone who returns later could miss it.']
  }
}
const study = studies[scene]
const params = new URLSearchParams(location.search)
let wide = params.get('size') === 'tablet'
let mode = params.get('mode') === 'paper' ? 'paper' : 'graphite'
let view = ['a','b'].includes(params.get('view')) ? params.get('view') : 'both'
let step = scene === 'pile' ? 1 : 0
let state = scene === 'offline' ? 'hold' : 'active'
let picks = new Set(['hold','drop'])
let menu = scene === 'series' && view!=='b' ? 'a' : ''
let resumedIssue = false
let folded = false
let showToast = true
let toastTimer
const labels = {active:'In progress', hold:'On hold', drop:'Dropped', done:'Finished', fresh:'Not started'}
const moves = {active:['Play','Resume'], hold:['Pause','Put on hold'], drop:['StopY','Drop']}
const statuses = ['fresh','active','done','hold','drop']
const before = scene==='filters' && params.get('when')==='before'
const counts = {fresh:47, active:before?33:31, done:36, hold:before?3:4, drop:before?1:2}
const samples = {
  hold:[3,7,23,28], drop:[2,11], active:[5,9,20,13,17,21,30,35],
  done:[1,15,16,19,24,27], fresh:[8,14,18,29,31,32,33,36]
}
if(before){
  samples.active.unshift(samples.hold.shift(),samples.drop.shift())
}
const progress = {3:42, 2:18, 7:65, 23:12, 28:51, 11:35, 5:33, 9:19, 20:60, 13:83, 17:26, 21:71, 30:37, 35:29}
const order = [3,2,5,9,7,11,20,13,23,28,8,1,17,21,30,35,15,16,19,24,27,14,18,29,31,32,33,36]
const $ = selector => document.querySelector(selector)
const icon = (name,size=20) => `<svg aria-hidden="true" width="${size}" height="${size}" viewBox="0 0 24 24" stroke-width="${name==='More'?3:1.9}"><path d="${paths[name]}"/></svg>`
const button = (cmd, face, cls='', label='', attrs='') => cmd
  ? `<button type="button" class="${cls}" data-cmd="${cmd}" ${label?`aria-label="${label}"`:''} ${attrs}>${face}</button>`
  : `<span class="${cls}">${face}</span>`
const round = (name,cmd='',label='') => button(cmd,icon(name,wide?18:20),'round',label)
const bar = pct => `<span class="progress"><i style="width:${pct}%"></i></span>`
const pill = text => `<span class="neutral">${text}</span>`
const jacket = (id,cls='') => `<span class="cover ${[6,25,26].includes(id)?'comic':''} ${cls}"><img alt="" src="../../loop-system/screens/base/covers/${id}.jpg"></span>`
const fan = ids => `<span class="fan">${ids.map(i=>jacket(i)).join('')}</span>`
const choices = (group,options,selected,label) =>
  `<div class="switch" role="group" aria-label="${label}">${Object.entries(options).map(([v,t])=>
    button(`${group}:${v}`,t,'','',`aria-pressed="${v===selected}"`)).join('')}</div>`

function toolbar(){
  $('#view').innerHTML = choices('size',{phone:'Phone',tablet:'Tablet'},wide?'tablet':'phone','Frame')
    + choices('mode',{graphite:'Graphite',paper:'Paper'},mode,'Palette')
    + choices('view',{both:'Compare',a:'A',b:'B'},view,'Drawings')
  $('#prompt').textContent = study.prompt
  $('#steps').innerHTML = choices('step',study.steps,String(step),'Scene')
    + (closed ? button('reopen','Back to book','link') :
      (scene==='index' && view!=='b') || scene==='series' ? button(menu?'dismiss':'menu:'+(view==='b'?'b':'a'),menu?'Close menu':'Open menu','link') : '')
    + (scene==='pile' && !wide ? button('fold',folded?'Open pile':'Fold pile','link') : '')
  for(const a of document.querySelectorAll('nav a, footer a')){
    a.search = new URLSearchParams({size:wide?'tablet':'phone',mode,view})
  }
}
function clock(){
  return `<div class="clock"><b>9:41</b><svg width="68" height="16" viewBox="0 0 68 16" stroke-width="1.6">
    <path d="M2 12v-2m4 2V8m4 4V6m4 6V3" stroke-width="2.6"/>
    <path d="M21 6q7-6 14 0m-11 3q4-4 8 0m-5 3q1-1 2 0M66 7v2"/>
    <rect x="42" y="3" rx="3" width="21" height="10"/><rect x="44" y="5" rx="1" width="15" height="6" fill="currentColor" stroke="none"/>
  </svg></div>`
}
function navigation(){
  const tabs = wide ? [['ShelfY','BookOrbit'],['Book','Grimmory'],['ListsY','Lists'],['History','Journal'],['Gear','Settings']]
    : [['ShelfY','Library'],['ListsY','Lists'],['History','Journal'],['Gear','Settings']]
  return `<div class="${wide?'rail':'dock'}">${tabs.map(([glyph,title],i)=>
    `<span ${i?'':'aria-current="page"'}>${icon(glyph,23)}${title}</span>`).join('')}</div>`
}
function sheet(title,sub,body,foot='',cls='',close='',covers=''){
  return `<section class="panel-sheet ${cls}"><div class="handle"></div>
    <div class="panel-head">${covers}<div class="grow"><div class="t-panel">${title}</div>${sub?`<div class="t-caption">${sub}</div>`:''}</div>${round('Close',close,'Close')}</div>
    <div class="body-scroll">${body}</div>${foot?`<div class="foot">${foot}</div>`:''}</section>`
}
function commands(count=0,series=false){
  return `<div class="joined">
    ${button('',icon('Search',18)+(wide?'Search':''))}
    ${button(series?'':'filter',icon('RefineY',18)+(wide?'Filter':'')+(count?' '+count:''),'','Filters')}
    ${button('',icon('SequenceY',18)+(wide?(series?'Issue order':'Last read'):''))}
  </div>`
}
function chips(keys,inside=false){
  if(!keys.length) return ''
  return `<div class="chips">${keys.map(k=>`<div class="chip">${button('filter',labels[k])}${button('remove:'+k,icon('Close',15),'','Remove '+labels[k])}</div>`).join('')}
    ${inside?button('clear','Clear all','link'):''}</div>`
}
function tile(id,s,pct,quiet=false,issue=''){
  const title = issue || books[id][0]
  const aside = (s==='hold'||s==='drop') && !quiet
  const art = issue==='Issue 2' && wide
    ? button('read',jacket(id),'open-issue','Continue issue 2')
    : jacket(id)
  const caption = aside ? pill(labels[s]) : s==='done' ? 'Finished' : pct ? `${issue?'Reading · ':''}${pct}%` : ''
  return `<div class="tile" aria-label="${title}, ${labels[s]}${pct?', '+pct+'%':''}">
    ${art}<div class="strip">${pct && pct<100 ? bar(pct):''}</div>
    <div class="tile-name"><span>${title}</span>${icon('More',17)}</div>
    ${issue?'':`<div class="byline">${books[id][1]}</div>`}
    <div class="meta ${issue && s==='active'?'key':''}">${caption}${aside?`<span>${pct}%</span>`:''}</div>
  </div>`
}
function grid(ids,quiet=false,override={}){
  return `<div class="grid">${ids.map(id=>{
    const s = override[id] || statuses.find(k=>samples[k].includes(id))
    return tile(id,s,progress[id],quiet)
  }).join('')}</div>`
}


function pile(n,compact){
  const count = button('reading',icon('PileN')+n+(wide?' in progress':''),'glass count',`${n} in progress`)
  const tools = wide ? `<span>1 of ${n}</span>${count}` :
    `${compact?`<div class="mini">${jacket(5)}<div>Glass Meridian${bar(33)}</div></div>`:`<b>BookOrbit ${icon('Down',15)}</b>`}
     <span class="grow"></span>${count}${round('Download')}${round('More')}`
  return `<div class="reading ${compact?'folded':''}">
    <div class="pile-tools">${tools}</div>
    ${compact?'':`<div class="pile" aria-label="Glass Meridian, 1 of ${n}">
      ${[17,20,5,9,13].map(id=>jacket(id)).join('')}</div>
    <div class="facts">
      <div class="hero-name">Glass Meridian${icon('More',20)}</div>
      <div>J. R. Okafor</div>${bar(33)}
      <div class="places"><b>33%</b><span>Page 226 of 684</span><span>4 h left</span></div>
      ${wide?`<div class="glass go">${icon('Book')} Continue ${icon('Next')}</div>`:`<div class="position">1 of ${n}</div>`}
    </div>`}
  </div>`
}
function viewMenu(v,n){
  const shortcuts = v==='b' ? ['hold','drop'] : []
  const rows = ['all','active',...shortcuts,'fresh','device']
  const values = {...counts,active:n,all:120,device:18,hold:n===33?3:4,drop:n===33?1:2}
  return `<div class="popup heading-menu">${rows.map(k=>button(k==='all'?'dismiss':k==='device'?'':'quick:'+k,
    `${labels[k]|| (k==='all'?'All books':'On this device')} <small>${values[k]}</small>${k==='all'?icon('Check',16):''}`,'menu-row')).join('')}</div>`
}
function library(v,keys=[],n=31,showMenu=false,override={}){
  const filtered = keys.length>0
  const compact = !wide && folded
  const named = keys.length===1 && (['active','fresh'].includes(keys[0]) || (scene==='pile' && v==='b'))
  const total = filtered ? keys.reduce((a,k)=>a+(k==='active'?n:counts[k]),0) : 120
  const applied = named ? [] : keys
  const title = named ? labels[keys[0]] : 'All books'
  const ids = order.filter(id=>!filtered || (override[id]?keys.includes(override[id]):keys.some(k=>samples[k].includes(id))))
  const heading = `${title} ${icon('Down',15)} <small>${total}${filtered&&!named&&total<120?' of 120':''}</small>`
  const extra = `${round('Download')}${round('More')}`
  return `${filtered?'':pile(n,compact)}
    <div class="sheet catalog ${wide?'side':''} ${filtered?'alone':compact?'up':'open'}">
      ${!wide&&!filtered?'<div class="grab"></div>':''}
      ${!wide&&filtered?`<div class="source">BookOrbit ${icon('Down',15)}<span class="grow"></span>${extra}</div>`:''}
      <div class="command-line">
        ${button(scene==='pile'?'heading':'',heading,'heading')}
        <div class="grow"></div>
        ${wide&&!filtered?round('HidePane'):''}${commands(applied.length)}${wide?extra:''}
        ${showMenu?viewMenu(v,n):''}
      </div>
      ${chips(applied)}
      <div class="book-scroll">${grid(ids,scene==='library'&&v==='b',override)}</div>
    </div>${navigation()}`
}
function actions(inline=false){
  return Object.keys(moves).filter(k=>resumedIssue || k!==state).map(k=>{
    const [glyph,label]=moves[k]
    return button('set:'+k,icon(glyph,inline?24:20)+label+(resumedIssue && k==='active'?' issue 3':''),inline?'setting':'menu-row')
  }).join('')
}
function book(v){
  const offline = scene==='offline'
  const pending = offline && !step
  const inline = v==='b' && !offline
  const showing = menu===v
  const status = state==='active'?'In progress':pill(labels[state])
  const change = inline ? (state==='active'? 'Read yesterday':status) :
    button('menu:'+v,status+icon('Down',15),'change','Reading status, '+labels[state],`aria-expanded="${showing}"`)
  const keys = [['Finish','Mark finished'],offline?['Saved','On device']:['Download','Download'],['Addlist','Add to list']]
  const waiting = pending && v==='a' ? `<div class="setting waiting">${icon('SyncY',24)}
    <div>Reading status<div class="support">Saved here. Will sync when online.</div></div>${pill('Waiting')}</div>`:''
  const toast = pending && v==='b' && showToast ? button('hideToast','Saved here. Will sync when online.','toast','Dismiss saved message'):''
  const details = `<div class="details">
    <div class="jacket-head">${jacket(3)}<div>
      <div class="format">EPUB · 276 pages</div><div class="t-book">The Salt Orchard</div>Ines Marlow
    </div></div>
    <div class="progress-row"><strong>42%</strong>${change}<span class="grow"></span><span>Mark unread</span>
      ${showing?`<div class="popup">${actions()}</div>`:''}</div>${bar(42)}
    <div class="keys">${keys.map(([i,t])=>`<div><span>${icon(i,23)}</span>${t}</div>`).join('')}</div>
    ${inline?`<div class="inline-actions">${actions(true)}</div>`:''}
    ${waiting}
    <div class="about"><div class="t-section">About</div>
      <p>Every winter the tide comes through the orchard. This year it brings a letter from the house that used to stand across the bay.</p>
      <div class="fact">Genre <span>Fiction</span></div>
      <div class="fact">Language <span>English</span></div>
    </div>
  </div>`
  const foot = toast + button('read',icon('Book',21)+'Continue · page 116','action primary')
  return sheet('BookOrbit',offline && pending?'Offline':'',details,foot,'detail','closeBook')
}
function series(v){
  const line = resumedIssue ? `Issue 2 is 40% read · Issue 3 ${labels[state].toLowerCase()}` : state==='active'?'Issue 2 is 40% read · 1 more after it':`${labels[state]} · 2 issues`
  const more = round('More',v==='b'?'menu:moreB':'menu:a','Library options')
  const download = `<span class="download">${icon('Download',18)} 2</span>`
  const title = `<div class="series-title">${round('Left')}Star Courier ${wide?'':'<small>3</small>'}</div>`
  const scope = `2 started, unfinished issues`
  const inline = v==='b'?button('menu:b',`<span>Reading status<span class="support">${scope}</span></span>${pill(resumedIssue?'Mixed':labels[state])}${icon('Right',17)}`,'setting scope'):''
  const head = wide?`<div class="command-line">${title}${commands(0,true)}${more}</div>`:
    `<div class="command-line">${title}${download}${more}</div><div class="issue-line">${line}${commands(0,true)}</div>`
  const body = `<div class="sheet catalog alone series ${wide?'side':''}">${head}${inline}
    <div class="book-scroll"><div class="grid">
      ${tile(25,'done',100,false,'Issue 1')}${tile(6,resumedIssue?'active':state,40,false,'Issue 2')}${tile(26,state,12,false,'Issue 3')}
    </div></div>
  </div>${navigation()}${wide?'':button('read',jacket(6)+'Continue issue 2'+icon('Next'),'read-pill')}`
  const group = `<div class="scope-label">Star Courier · ${scope}</div>${actions()}`
  const options = `${wide?`<div class="menu-row">${icon('Download')}Download 2</div>`:''}
    <div class="menu-row">${icon('SequenceY')}<div>Sort and display<div class="support">Issue order · Large</div></div>${icon('Right',17)}</div>
    <div class="menu-row">${icon('Finish')}Select books</div>`
  const active = menu===v || (v==='b' && menu==='moreB')
  const generic = menu==='moreB'
  const content = v==='a'?group+'<hr>'+options:generic?options:group
  return [body,
    active ? sheet(v==='a'||generic?'Library options':'Reading status','',content,'','options','dismiss'):'']
}


function filters(v,keys){
  const n = keys.length?keys.reduce((sum,k)=>sum+counts[k],0):120
  const ids = order.filter(id=>!keys.length || keys.some(k=>samples[k].includes(id)))
  const bands = v==='a'
  const choices = statuses.map(k=>{
    const yes = picks.has(k)
    const count = counts[k]
    const tick = yes?icon('Check',16):''
    const face = bands ? `${bar(100*count/120)}<span><b>${count}</b>${tick}</span>${labels[k]}`
      : `${labels[k]} ${tick || `<small>${count}</small>`}`
    return button('toggle:'+k,face,bands?'band '+k:'facet',`${labels[k]}, ${count} books`,`aria-pressed="${yes}"`)
  }).join('')
  const genres = [['Fiction',42],['Mystery',18],['Fantasy',17],['Travel',14],['History',11],['Essays',8]]
  const examples = [0,1,2,3,4,5].map(i=>ids.filter((_,j)=>j%6===i))
  const genreGrid = genres.map(([g,c],i)=>`<span ${keys.length && !examples[i].length?'class="empty"':''}>${fan((keys.length?examples[i]:order.slice(i*2)).slice(0,2))}${g}<small>${keys.length?Math.min(c,Math.floor(n/6)+(i<n%6?1:0)):c}</small></span>`).join('')
  const pdf = keys.length?keys.reduce((sum,k)=>sum+({fresh:12,active:6,done:7,hold:1,drop:0})[k],0):26
  const facets = `<div class="label">Genre <span>All 12</span></div><div class="genres">${genreGrid}</div>
    <div class="label">Format</div><div class="facets"><span class="facet">EPUB <small>${n-pdf}</small></span><span class="facet ${pdf===0?'empty':''}">PDF <small>${pdf}</small></span></div>
    ${['Author','Series','Language'].map(t=>`<div class="setting minor">${t}${icon('Right',17)}</div>`).join('')}`
  const body = `<div class="filter-body"><div class="find">${icon('Search')}Genre, author, place or tag</div>
    ${chips(keys,true)}${bands?'':'<div class="label">Reading status</div>'}
    <div class="${bands?'bands':'facets'}" role="group" aria-label="Reading status">${choices}</div>${facets}</div>`
  const foot = (keys.length?'<span class="link">Save as list</span>':'')+button('results',`Show ${n} books`,'action')
  return sheet('Filters',`Showing ${n} of 120 books`,body,foot,'filters','results',fan(ids.slice(0,3)))
}
function tagged(v){
  const rows = [3,2,5,9,13].map(id=>{
    const status = samples.hold.includes(id)?'hold':samples.drop.includes(id)?'drop':'active'
    return `<div class="book-row">${jacket(id)}<div class="grow">
      <div class="row-title">${books[id][0]}</div><div class="t-caption">${books[id][1]} · Fiction</div>
    </div>${v==='a' && status!=='active'?pill(labels[status]):''}</div>`
  }).join('')
  return sheet('Coastlines','5 books · BookOrbit',`<div class="tag-body">
    <div class="label">Filters shows it in</div><div class="segment"><span>Set in</span><span>When</span><b>About</b></div>
    <div class="t-section">Tagged books</div>${rows}<div class="link">Filter by it · 5</div></div>`,
    button('step:0','Done '+icon('Check',17),'action'),'tags','step:0')
}
let closed = false
let quick = ''
function renderFrame(v){
  let base,overlay=''
  const keys = statuses.filter(k=>picks.has(k))
  if(scene==='index'||scene==='offline'){
    base = library(v,[],state==='active'?32:31,false,{3:state})
    if(!closed) overlay = book(v)
  } else if(scene==='series'){
    ;[base,overlay] = series(v)
  } else if(scene==='filters'){
    base = library(v,keys,counts.active)
    if(!step) overlay = filters(v,keys)
  } else if(scene==='library'){
    base = library(v,['hold','drop'])
    if(step) overlay = tagged(v)
  } else {
    const n = step===0?33:31
    base = library(v,quick?[quick]:[],n,step===2,n===33?{3:'active',2:'active'}:{})
  }
  return `<div class="screen loop back-layer ${wide?'tablet':'phone'} scene-${scene}" data-mode="${mode}">
    ${clock()}<div class="canvas ${overlay?'behind':''}" ${overlay?'inert':''}>${base}</div>
    ${overlay?`<div class="dim"></div>${overlay}`:''}
  </div>`
}
function fit(){
  for(const slot of document.querySelectorAll('.slot')){
    const ratio = slot.clientWidth / (wide?1280:412)
    slot.firstElementChild.style.transform = `scale(${ratio})`
    slot.style.height = `${ratio*(wide?800:892)}px`
  }
}
function draw(){
  toolbar()
  const boards = $('#boards')
  boards.className = (wide?'landscape':'portrait') + (view==='both'?' pair':' single')
  boards.innerHTML = (view==='both'?['a','b']:[view]).map(v=>`<article>
    <div class="legend"><span>${v.toUpperCase()}</span><div><h2>${study[v][0]}${v==='a'?'<small>My pick</small>':''}</h2><p>${study[v][1]}</p></div></div>
    <div class="slot">${renderFrame(v)}</div></article>`).join('')
  fit()
  clearTimeout(toastTimer)
  if(scene==='offline' && !step && showToast && view!=='a'){
    toastTimer=setTimeout(()=>{
      showToast=false
      $('.toast')?.remove()
    },5500)
  }
}
function run(cmd){
  const [action,value] = cmd.split(':')
  switch(action){
    case 'size': wide=value==='tablet'; break
    case 'mode': mode=value; break
    case 'view':
      view=value
      if(view!=='both' && menu) menu=view==='b' && scene==='index'?'':view
      break
    case 'step':
      step=Number(value)
      resumedIssue=false
      quick=menu=''
      closed=false
      showToast=true
      if(scene==='index'||scene==='series') state=['active','hold','drop'][step]
      break
    case 'menu':
      closed=false
      menu=menu===value?'':value
      break
    case 'dismiss': menu=''; if(scene==='pile') step=1; break
    case 'reopen': closed=false; break
    case 'read':
      if(scene==='series' && state!=='active'){
        resumedIssue=true
        menu=''
        step=0
        break
      }
      // Reading on from the saved place also resumes a single book.
    case 'set':
      resumedIssue=false
      state = value || 'active'
      if(scene==='offline'){step=0;showToast=true}
      else step=['active','hold','drop'].indexOf(state)
      menu=''
      break
    case 'closeBook': closed=true; menu=''; break
    case 'hideToast': showToast=false; break
    case 'toggle':
      if(picks.has(value)) picks.delete(value)
      else picks.add(value)
      break
    case 'remove':
      if(scene==='pile'){ quick=''; break }
      if(scene!=='filters') return openFilters(['hold','drop'].filter(k=>k!==value),true)
      picks.delete(value)
      break
    case 'clear': picks.clear(); break
    case 'filter':
      if(scene!=='filters') return openFilters(scene==='library'?['hold','drop']:quick?[quick]:[])
      step=0
      break
    case 'results': step=1; break
    case 'fold': folded=!folded; quick=''; break
    case 'heading': step=step===2?1:2; quick=''; break
    case 'reading':
    case 'quick':
      if(scene!=='pile') return openFilters(['active'],true)
      quick=value || 'active'
      if(step===2) step=1
      break
  }
  draw()
}
function openFilters(values,results=false){
  const link = new URL('filters.html',location.href)
  link.search = new URLSearchParams({size:wide?'tablet':'phone', mode,view})
  if(scene==='pile' && !step) link.searchParams.set('when','before')
  link.searchParams.set('picks',values.join(','))
  if(results) link.searchParams.set('results','1')
  location.href=link.href
}
if(scene==='filters' && params.has('picks')){
  picks = new Set(params.get('picks').split(',').filter(k=>statuses.includes(k)))
  step = params.has('results')?1:0
}
document.addEventListener('click',event=>{
  const btn = event.target.closest('[data-cmd]')
  if(btn){
    const cmd = btn.dataset.cmd
    const parent = btn.closest('article')
    const index = [...document.querySelectorAll('article')].indexOf(parent)
    run(cmd)
    if(!event.detail){
      const area = document.querySelectorAll('article')[index] || document
      const next = [...area.querySelectorAll('[data-cmd]')].find(el=>el.dataset.cmd===cmd)
      ;(next || area.querySelector('.change, .scope, .band, .facet, .heading'))?.focus({preventScroll:true})
    }
  } else if((menu || (scene==='pile' && step===2)) && event.target.closest('.screen')) run('dismiss')
})
document.addEventListener('keydown',e=>{
  if(e.key==='Escape'){
    if(menu || (scene==='pile' && step===2)) run('dismiss')
    else if(scene==='filters') run('results')
    else if(scene==='library') run('step:0')
  }
})
window.addEventListener('resize',fit)
draw()

