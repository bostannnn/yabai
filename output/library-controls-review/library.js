const doc='../../docs/design/loop-system/',gallery=doc+'implementation/native/acceptance/',src='../../', $=s=>document.querySelector(s)
const paths={
 eye:'M2 12Q12 -3 22 12Q12 27 2 12ZM15 12a3 3 0 1 1-6 0a3 3 0 1 1 6 0',
 hide:'M3 3L21 21M9 5Q17 4 22 12L19 16M5 8L2 12Q8 21 16 18M10 10Q8 15 14 14',
 down:'M6 9l6 6 6-6',download:'M12 3v12m-5-5 5 5 5-5M4 16v4h16v-4',more:'M5 12h.2M12 12h.2M19 12h.2',
 filter:'M3 6h18M6 12h12M10 18h4',asc:'M12 20V4m-6 6 6-6 6 6',desc:'M12 4v16m-6-6 6 6 6-6',
 select:'M3 12l6 6L21 5',add:'M12 4v16M4 12h16',refresh:'M20 5v6h-6M20 10a8 8 0 1 0-1 7',close:'M5 5l14 14M19 5 5 19',
 search:'M18 10a7.5 7.5 0 1 1-15 0 7.5 7.5 0 1 1 15 0M16 16l5 5',drawer:'M3 6h18M3 12h18M3 18h18',
 sort:'M7 4v16m-4-4 4 4 4-4M17 20V4m-4 4 4-4 4 4',book:'M3 6v15h15M7 3h14v14H7zM12 3v8l2-2 2 2V3',list:'M3 6l2 2 4-4M3 16l2 2 4-4M13 7h8M13 17h8',journal:'M3 12a9 9 0 1 1 3 7M3 6v6h5M12 7v6l4 2',
 settings:'M9 3h6l1 3 4 1 2 5-3 3 1 3-5 3-3-2-3 2-5-3 1-3-3-3 2-5 4-1zM15 12a3 3 0 1 1-6 0 3 3 0 1 1 6 0',
 top:'M4 4h16M12 21V8m-6 6 6-6 6 6',lock:'M5 10h14v11H5zM8 10V7a4 4 0 0 1 8 0v3'}
function icon(i,n=21){return `<svg aria-hidden="true" width="${n}" height="${n}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="${i==='more'?4:2}" stroke-linecap="round" stroke-linejoin="round"><path d="${paths[i]}"/></svg>`}
const orders={'Last read':'most recent first','Date added':'newest first',Title:'A to Z',Author:'A to Z',Series:'A to Z',Pages:'shortest first','Number of issues':'most first'}
const modes={
 Home:['Native capture','Proposed · expanded','Same shelf, same reach','Search is in the glass tab bar on iPhone. The eye stays before Downloads. The heading and both buttons fit beside each other at these widths.'],
 Shelves:['Expanded','Collapsed','Only the content moves','The crossed eye hides the whole reading area. An open eye restores it. Preserve the source, shelf tab, reading position, Filters, Sort and navigation.'],
 Restore:['Current · reconstructed','Proposed · collapsed','Restoring shelves','iPhone keeps its place at default type but swaps in a bookmark. Use an open eye on both. The current view is reconstructed from source.'],
 Options:['Native sheet · earlier build','Proposed · anchored','Five actions at most','The Local menu includes Select and has no refresh. The shelf command mirrors the eye. Only Sort and display opens a deeper settings surface.'],
 Scroll:['Scrolled · visible shelves above','Scrolled · hidden shelves','Keep the book under your finger','iPhone keeps its source menu and minimizes the glass tabs.'],
 Filters:['Date added · no filters','Date added · two filters','A query and an order','The count reports applied values. Remove one chip, change the order or clear the filters. Each button keeps its own state.'],
 'Large text':['320 · large text','320 · menu open','Keep every action available','A 320-unit stress sample at 160% control text. Labels wrap, rows grow, and the menu scrolls within the safe area. The long order is a comic-series example.'],
 Context:['Server · refreshing','Local · display only','Match the source','Show a busy ring and prevent a second refresh. Local omits Refresh. In a display-only context keep View and hide unavailable shelf actions. iPhone currently supplies Select in both contexts.'],
}
const native=(i,menu=false)=>gallery+(i?'iphone/'+(menu?'walk84-p84e-options':'walk113-banner-start'):'android/'+(menu?'review-options':'walk106-library-standard'))+'.png'
function state(i,variant,mode){
 const big=mode==='Large text',local=mode==='Context'&&variant,scrolled=mode==='Scroll'
 return {i,big,variant,mode,local,scrolled,before:!variant&&['Home','Options'].includes(mode),hidden:variant&&['Shelves','Scroll'].includes(mode)||['Filters','Context','Restore'].includes(mode)||big,
 busy:mode==='Context'&&!variant,menu:mode==='Context'||variant&&['Options','Large text'].includes(mode),
 server:!i&&!local||mode==='Context'&&!variant||big,
 key:big?'Number of issues':mode==='Filters'?'Date added':'Last read',filters:(mode==='Filters'&&variant||big)?['In progress',big?'On device':i?'PDF':'EPUB']:[],panel:'',tip:mode==='Context'&&!variant&&!i}
}
const deck=$('#board')
let iphone=false,scene='Home'
for(let [n,b] of [...$('#devices').children].entries())b.onclick=()=>{iphone=!!n;show(scene)}

function show(mode){
 scene=mode
 for(let [n,b] of [...$('#devices').children].slice(0,2).entries())b.setAttribute('aria-pressed',!!n===iphone)
 if($('.bigger'))$('.bigger').hidden=iphone
 deck.className=iphone?'phones':$('.bigger')?.textContent==='Compare side by side'?'tablets enlarge':'tablets'
 const [first,second,title,note]=!iphone&&wideModes[mode]||modes[mode]
 $('#caption').textContent=title;$('#note').textContent=note
 for(let b of $('#modes').children)b.setAttribute('aria-pressed',mode===b.textContent)
 deck.replaceChildren()
 for(let i of [iphone])for(let v of [false,true]){
 let s=state(i,v,mode),w=s.big?320:i?402:412,h=s.big?670:i?874:893
 if(!i){w=1280;h=776;Object.assign(s,{tablet:true,server:!s.local,docked:mode==='Filters'&&v,hidden:mode==='Restore'||mode==='Shelves'&&v||mode==='Scroll'&&v||mode==='Context'||s.big,filters:mode==='Filters'&&v?['In progress','PDF']:s.big?['In progress','On device']:[]})}
 const column=document.createElement('article')
 column.innerHTML=`<h3>${i?'iPhone':'Android · 1280 × 776'} <span>${v?second:first}</span></h3><div class="frame"><div class="phone ${i?'ios':'android tablet'} ${s.big?'big':''}" style="width:${w}px;height:${h}px;--shot:url('${native(i)}')"></div></div>`
 deck.append(column);const p=column.querySelector('.phone')
 p.data=s;draw(p)
 const resize=()=>p.style.zoom=Math.min(1,p.parentElement.clientWidth/w)
 resize()
 new ResizeObserver(resize).observe(p.parentElement)
 }
}
function toolbar(s,top){
 const {i,hidden,scrolled,local,big,server,busy}=s,name=server?big?'Kavita':'Grimmory':'Local'
 const eye=hidden?'Show shelves':'Hide shelves'
 return `<div class="bar ${top?'lit':''} ${scrolled?'stuck':''}">
 <div class="status"></div><div class="barrow">
 ${scrolled&&!i?`<span class="tool">${icon('drawer')}</span><span class="field">${icon('search',17)} Search ${name}</span>`:
 `<div class="source">${name}${icon('down',17)}</div>${server&&!big&&!busy&&!i?'<span class="offline">○ &nbsp;Offline</span>':''}<i></i>`}
 ${local?'':`<button class="tool" data-do="eye" aria-label="${eye}" title="${eye}">${icon(hidden?'eye':'hide',23)}</button>`}
 <span class="tool" title="Downloads">${icon('download',22)}</span>
 <button class="tool dots ${busy?'busy':''}" data-do="menu" aria-haspopup="menu" aria-expanded="${s.menu}" aria-label="More options${busy?', refreshing the library':''}">${icon('more',22)}</button></div></div>`
}
function menu(s){
 const item=(ic,label,id,desc='')=>`<button role="menuitem" data-do="${id}" ${id==='busy'?'disabled':''}>${icon(ic)}<span>${label}${desc?`<small>${desc}</small>`:''}</span></button>`
 return `<div class="catch" data-do="dismiss"></div><div class="popup" role="menu" aria-label="Library options">
 ${s.local?'':item(s.hidden?'eye':'hide',s.hidden?'Show shelves':'Hide shelves','eye')}
 ${item('sort','Sort and display','sort',(s.local?'View':s.key)+(s.tablet?' · Large covers':s.big?' · Huge covers':' · Small covers'))}
 ${!s.local||s.i?item('select','Select','select'):''}
 ${item('add','Import a file','import')}
 ${s.server?item('refresh',s.busy?'Refreshing library':'Refresh library',s.busy?'busy':'refresh'):''}
 ${s.tip?'<small class="tip">Long-press a cover to select books for download.</small>':''}</div>`
}
function controls(s){
 const {filters,key,local,i,big}=s,n=filters.length,down=['Last read','Date added','Number of issues'].includes(key)
 return `<div class="catalog ${!s.tablet&&(big||n)?'wrap':''}"><div class="heading">${n?'Results':big?'All comics':i?'All titles':'All books'} <small>${results(s).length}</small></div>
 <div class="actions"><button class="filters" data-do="filter" aria-label="Filters, ${n} applied">${icon('filter',19)} Filters${n?`<b>${n}</b>`:''}</button>
 <button class="sorting" data-do="sort" aria-label="${local?'View':`Sort and display, ${key}, ${orders[key]}`}">${local?'View':`<span>Sort</span> <strong>${key}</strong>${icon(down?'desc':'asc',18)}`}</button></div></div>
 ${n?`<div class="applied">${filters.map(x=>`<div><button data-do="filter" aria-label="Edit ${x}">${x}</button><button data-do="remove" data-value="${x}" aria-label="Remove ${x}">${icon('close',16)}</button></div>`).join('')}</div>`:''}`
}
function results(s){
 if(s.tablet)return wideBooks(s)
 const simple=s.i&&!s.server
 let list=simple?[['Signal Flags','#090909',30],['Harbour Lights','#76243c',25],['Channel Markers','#12674e',3]].map(([title,color,percent],j)=>({title,color,percent,format:j==1?'EPUB':'PDF',id:j})):
 (s.big?[25,6,26,1,7]:[5,3,20,4,...books.map(b=>b.id).filter(k=>![5,3,20,4].includes(k))]).map(id=>books[id-1])
 if(s.filters.includes('PDF'))list=list.filter(b=>b.format==='PDF')
 if(s.filters.includes('EPUB'))list=list.filter(b=>b.format==='EPUB')
 if(s.big)list=list.map((b,j)=>({...b,percent:45-j*5}))
 if(s.filters.includes('In progress')&&!s.big)list=list.filter(b=>b.percent>0&&b.percent<100)
 if(['Author','Series','Title'].includes(s.key))list.sort((a,b)=>(a[s.key.toLowerCase()]||a.title).localeCompare(b[s.key.toLowerCase()]||b.title))
 if(s.key==='Pages')list.sort((a,b)=>(a.pages||0)-(b.pages||0))
 if(s.key==='Date added')list.reverse()
 return list
}
function grid(s){
 const list=results(s),simple=s.i&&!s.server
 return `<div class="grid">${list.map(b=>`<div class="book"><div class="jacket" style="background:${b.color||'#24232a'}">${simple?b.id===0?'<em>1</em>':b.title:`<img src="${doc}screens/base/covers/${b.id}.jpg" alt="">`}<div style="width:${b.percent}%"></div></div><div class="meta"><span>${b.title}</span>${icon('more',17)}</div><small>${b.author||b.title}<br>${b.percent}%</small></div>`).join('')}</div>`
}
function dock(s){
 if(!s.big&&(!s.i||!s.scrolled&&!s.hidden&&!s.filters.length))return '<div class="dock native"></div>'
 return `<div class="dock ${s.scrolled&&s.i?'mini':''}">${['book','list','journal','settings','search'].map((k,j)=>`<div>${icon(k,22)}${s.i&&!s.scrolled?`<small>${['Library','Lists','Journal','Settings','Search'][j]}</small>`:''}</div>`).join('')}</div>`
}
function panel(s){
 const sort=s.panel==='sort'
 const opts=sort?(s.local?[]:Object.keys(orders).filter(k=>k!=='Number of issues'||s.big)):['In progress',s.big?'On device':s.tablet||s.i&&!s.server?'PDF':'EPUB']
 return `<div class="catch shade" data-do="dismiss"></div><div class="panel" role="dialog" aria-label="${sort?'Sort and display':'Filters'}"><button class="tool" aria-label="Close" data-do="dismiss">${icon('close')}</button><h2>${sort?'Sort and display':'Filters'}</h2>
 ${opts.map(x=>`<button data-do="${sort?'order':'apply'}" data-value="${x}" aria-pressed="${sort?s.key===x:s.filters.includes(x)}">${x} ${sort?`<small>${orders[x]}</small>`:''}${(sort?s.key===x:s.filters.includes(x))?icon('select'):''}</button>`).join('')}
 <p>${sort?'Cover size · ' + (s.tablet?'Large':s.big?'Huge':'Small') + '<br>Fade read items · Off<br>Cover proportions · As printed':'Sample filters only'}</p><button class="done" data-do="dismiss">Done</button></div>`
}
function draw(p,focus=''){
 const s=p.data,top=!s.hidden&&!s.scrolled
 if(s.tablet){drawWide(p,s,focus);return}
 if(s.before){p.innerHTML=`<img class="original" alt="Native Library ${s.mode==='Options'?'options sheet':'home'}" src="${native(s.i,s.mode==='Options')}">`;return}
 if(s.mode==='Restore'&&!s.variant){
 p.innerHTML=toolbar(s,false)+`<div class="body">${s.i?'':'<div class="oldRestore">'+icon('book')+' Show shelves</div>'}<div class="catalog"><div class="heading">All titles <small>${s.i?3:36}</small></div><div class="oldGroup">${icon('filter',17)} Filters <span>│</span> ${icon('sort',16)} Last read</div></div>${grid(s)}</div>`+dock(s)
 if(s.i)p.querySelector('[data-do=eye]').innerHTML=icon('book')
 else p.querySelector('[data-do=eye]').remove()
 p.inert=true
 return
 }
 p.innerHTML=toolbar(s,top)+`<div class="body">${s.scrolled&&s.i&&!s.hidden?'<div class="tail"></div>':''}${top&&s.big?'<div class="bigHero"><img src="'+doc+'screens/base/covers/25.jpg" alt=""><b>Continue reading</b><strong>Star Courier #1</strong><small>45% · Page 18 of 40</small><hr>In progress · 5</div>':top?`<div class="shelves" role="img" aria-label="Continue reading and reading shelves"></div>`:''}${controls(s)}${grid(s)}</div>`+dock(s)+(s.menu?menu(s):s.panel?panel(s):'')+(s.message?`<div role="status" class="message">${s.message}</div>`:'')
 if(s.menu||s.panel)for(let e of p.querySelectorAll('.bar,.body'))e.inert=true
 if(focus)p.querySelector(s.menu?'.popup button':s.panel?'.panel button':`[data-do="${focus}"]`)?.focus({preventScroll:true})
}
deck.onclick=e=>{
 const b=e.target.closest('[data-do]');if(!b)return
 const p=b.closest('.phone'),s=p.data,k=b.dataset.do,v=b.dataset.value,from=s.menu?'menu':s.panel||k
 s.menu=false;s.panel='';s.message=''
 if(k==='eye')s.hidden=!s.hidden
 if(k==='menu')s.menu=true
 if(k==='undock')s.docked=false
 if(k==='dockChoice'){s.filters=s.filters.includes(v)?s.filters.filter(x=>x!==v):[...s.filters,v]}
 if(k==='filter'&&s.tablet&&!s.big){s.docked=!s.docked;draw(p,'filter');return}
 if(['filter','sort'].includes(k))s.panel=k
 if(k==='apply'||k==='remove'){s.filters=s.filters.includes(v)?s.filters.filter(x=>x!==v):[...s.filters,v];s.panel=k==='apply'?'filter':''}
 if(k==='order')s.key=v
 if(k==='refresh')s.busy=true
 if(k==='select'||k==='import')s.message=k==='select'?'Selection bar follows in the app':'The system file picker opens in the app'
 draw(p,k==='remove'?'filter':from)
 if(s.message)setTimeout(()=>{s.message='';p.querySelector('.message')?.remove()},2300)
}
deck.onkeydown=e=>{
 const p=e.target.closest('.phone');if(!p)return
 let s=p.data
 if(!s.menu&&!s.panel)return
 if(e.key==='Escape'){let from=s.menu?'menu':s.panel;s.menu=false;s.panel='';draw(p,from);return}
 let items=[...p.querySelectorAll('.popup button:enabled,.panel button:enabled')]
 if(['ArrowDown','ArrowUp','Tab'].includes(e.key)){e.preventDefault();items[(items.indexOf(e.target)+(e.shiftKey||e.key==='ArrowUp'?-1:1)+items.length)%items.length].focus()}
}
for(let mode of Object.keys(modes)){let b=document.createElement('button');b.textContent=mode;b.onclick=()=>show(mode);$('#modes').append(b)}
show('Home')
const zoomButton=document.createElement('button')
zoomButton.className='bigger'
zoomButton.textContent='Enlarge tablets'
zoomButton.onclick=()=>{deck.classList.toggle('enlarge');zoomButton.textContent=deck.classList.contains('enlarge')?'Compare side by side':'Enlarge tablets'}
$('#devices').append(zoomButton)
