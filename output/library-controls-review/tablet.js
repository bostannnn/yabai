const wideModes={
 Home:['Native capture','Proposed · expanded','Next to Search','The source rail leaves room for a 48 dp eye and 12 dp of separation before the existing 640 dp field. Search stays centered. Downloads and More keep their positions. Try the eye on the right-hand tablet.'],
 Restore:['Current · reconstructed','Proposed · collapsed','Give the space back to books','The inline Show shelves row disappears. The open eye stays in the exact position of the crossed eye. Both screens use the same synthetic collection.'],
 Shelves:['Expanded','Collapsed','One control for both directions','The grid gains the width of the reading pane when hidden. Preserve the selected shelf, the anchor book, the current query, active filters and sort.'],
 Options:['Current · reconstructed','Proposed · anchored','Five actions, one small menu','The current detail sheet is reconstructed for this layout. A 272 dp menu replaces it. The field, reading pane and most of the grid stay visible. The menu closes before the next panel opens.'],
 Scroll:['Scrolled · pane visible','Scrolled · pane hidden','The field stays put','Scroll the grid independently. Keep the glass toolbar, the rail and the eye in place. When the grid gains columns, hold the first visible book and its offset.'],
 Filters:['Date added · no filters','Date added · two filters','Three panes can coexist','The reading pane narrows while the 400 dp filter panel is open. The heading wraps above both buttons if needed. Close Filters to see the same two choices over the wider grid.'],
 'Large text':['160% · stacked content hidden','160% · menu open','Retain the field in rail layouts','Above 1.3×, the reading pane becomes inline content. Keep one field beside the eye even when the reading card returns. Try Show shelves and the long sort label. Keep quick actions scrollable on shorter screens.'],
 Context:['Server · refreshing','Local · display only','Only applicable actions','Retain Android’s server selection tip and refresh ring. Local has no refresh. This display-only example has no shelves or selectable items, so only Sort and display and Import a file remain.']
}
function wideBooks(s){
 let arr=['The Salt Orchard','A Summer Atlas','Ochre','Night Crossing','Juniper','Low Tide','Signal Flags','Harbour Lights','Channel Markers','North Passage','Tidal Atlas','Island Notes'].map((title,j)=>({title,percent:[33,39,45,51,57,63,69,75,0,100,0,100][j],color:['#96344f','#3a3386','#605d57','#75223b','#625e58','#94344f','#141619','#6a2234','#12674e','#314774','#194849','#404965'][j],format:j%3===2?'EPUB':'PDF',index:j}))
 if(s.filters.includes('In progress'))arr=arr.filter(b=>b.percent>0&&b.percent<100)
 if(s.filters.includes('PDF'))arr=arr.filter(b=>b.format==='PDF')
 if(s.filters.includes('On device'))arr=arr.slice(0,5)
 if(s.big)arr=arr.map((b,j)=>({...b,title:['Star Courier','Island Notes','Northern Passage','Tidal Atlas','Small Craft','Offshore','Headlands','Harbour Lights','Last Voyage','Quiet Engines','Storm','Crossing'][j],format:(16-j)+' issues'}))
 if(s.key==='Title')arr.sort((a,b)=>a.title.localeCompare(b.title))
 if(s.key==='Date added')arr.reverse()
 return arr
}
function wideGrid(s){
 const seq=wideBooks(s)
 return `<div class="wgrid">${seq.slice(s.scrolled?3:0).map(b=>`<div class="book"><div class="sheetbook" style="background-color:${b.color}"><b>${b.title}</b><small>Mira Kalden</small><span>${b.format}</span><div><i style="width:${b.percent}%"></i></div></div><div class="meta"><span>${b.title}</span>${icon('more',18)}</div><small>Mira Kalden<br>${b.percent}%</small></div>`).join('')}</div>`
}
function drawWide(p,s,focus){
 const sourceRail=(local)=>`<div class="rail drawn">${[['book','Kavita'],['book','Local'],['add','Add'],['list','Lists'],['journal','Journal'],['settings','Settings']].map(([ic,t],n)=>`<div class="${n===Number(local)?'active':''}">${icon(ic,24)}${t}</div>`).join('')}</div>`
 const base=gallery+'android/home-wide.png',before=!s.variant&&(s.mode==='Restore'||s.mode==='Options')
 if(s.mode==='Home'&&s.before){p.innerHTML=`<img class="original" alt="Android landscape native gallery" src="${base}">`;return}
 const {scrolled,hidden,big,local,docked}=s
 const eye=`<button class="tool wideEye" data-do="eye" title="${hidden?'Show shelves':'Hide shelves'}" aria-label="${hidden?'Show shelves':'Hide shelves'}">${icon(hidden?'eye':'hide',23)}</button>`
 const oldTools=`<div class="catalog"><div class="heading">All books <small>12</small></div><div class="oldGroup">${icon('filter',17)} Filters <span>│</span> ${icon('sort',16)} Last read</div></div>`
 const drawer=`<div class="filterDock"><button data-do="undock" aria-label="Close filters" class="tool">${icon('close')}</button><h2>Filters</h2>Showing ${results(s).length} of 12<div class="field">${icon('search')}Find a page, tag, mood or author</div>
 ${['In progress','PDF'].map((v,j)=>`<h3>${j?'Format':'Reading status'}</h3><button data-do="dockChoice" data-value="${v}" aria-pressed="${s.filters.includes(v)}">${s.filters.includes(v)?icon('select'):''}${v}</button>`).join('')}
 <button class="showAll" data-do="undock">Show ${results(s).length} books</button></div>`
 p.style.setProperty('--native','url("'+base+'")')
 p.classList.toggle('hasDock',!!docked);p.classList.toggle('was',before)
 p.innerHTML=`${big||local?sourceRail(local):'<div class="rail" role="img" aria-label="Sources, Lists, Journal and Settings"></div>'}
 <div class="wideBar ${scrolled?'glass':''}">${!before&&!local?eye:''}<div class="field">${icon('search',20)} Search ${local?'Local':big?'Kavita':'Grimmory'}</div><div class="end">${before&&!hidden?eye:''}<span class="tool">${icon('download',22)}</span><button aria-label="More options${s.busy?', refreshing the library':''}" class="tool dots ${s.busy?'busy':''}" aria-expanded="${s.menu}" aria-haspopup="menu" data-do="menu">${icon('more',22)}</button></div></div>
 <div class="wideBody">${!hidden&&!big?'<div class="readingPane" role="img" aria-label="Continue reading, In progress and Finished"></div>':''}
 <div class="booksArea">${!hidden&&big?'<div class="inlineShelf"><b>Continue reading</b><strong>Star Courier</strong>33% · Page 66 of 200<hr>In progress &nbsp; 7 &nbsp; &nbsp; Finished &nbsp; 1</div>':''}
 ${before&&hidden?'<div class="oldRestore">'+icon('book')+' Show shelves</div>':''}
 ${before?oldTools:controls(s)}${wideGrid(s)}</div>${docked?drawer:''}</div>
 ${s.menu?menu(s):s.panel?panel(s):''}${s.message?`<div class="message" role="status">${s.message}</div>`:''}`
 if(docked)p.querySelector('.filters').setAttribute('aria-label','Close filters, '+s.filters.length+' applied')
 if(before&&!hidden)p.insertAdjacentHTML('beforeend',menu(s).replace('class="catch"','class="catch shade"').replace('class="popup" role="menu" aria-label="Library options">','class="popup former"><h2>Library options <span style="float:right">×</span></h2>'))
 p.inert=before
 if(s.menu||s.panel)for(let e of p.querySelectorAll('.wideBar,.wideBody'))e.inert=true
 if(focus)p.querySelector(s.menu?'.popup button':s.panel?'.panel button':`[data-do="${focus==='dockChoice'?'dockChoice':focus==='undock'?'filter':focus}"]`)?.focus({preventScroll:true})
}
