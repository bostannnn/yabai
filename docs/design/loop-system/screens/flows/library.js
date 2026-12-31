let libState='',picks={}, fade={}, facetOrder={},hiddenFacets={}, mapped={}, sortBy=0
const fields=['Reading status','Genre','Library','Format','Location','Language','About','Mood','Author','Series','Set in','When','Publisher','Pages']
const publisher=i=>['Tide Press','North Editions','Aster Books'][i%3]
const facets=s=>facetOrder[s]??=fields.filter(t=>s==='Local'?['Library','Reading status','Format','Location','Author','Series','Pages'].includes(t):s==='Kavita'?!['Mood','Author'].includes(t):true)
const pool=()=>source==='Local'?localIds:source==='Kavita'?[25,12,7,9,24,36]:order
function values(i,k){
 const b=B(i),n=b.pages
 const result={'Library':comic(i)?'Comics':i%2?'Fiction':'Collected works','Reading status':readingState(i),Language:b.language==='en'?'English':'Russian',Format:b.format,Location:local(i)||readyBooks.has(i)?'On device':'Server',Genre:b.genres,About:b.tags.filter(v=>!mapped[v]),Mood:b.moods,Author:b.author,Series:b.series,'Set in':[[['Portugal','Lisbon'],['Japan','Kyoto'],['England','London'],['Japan','Tokyo']][i%4],b.tags.filter(v=>mapped[v]==='Set in')].flat(),When:[[ '1800s','1920s','1960s','Present day'][i%4],...b.tags.filter(v=>mapped[v]==='When')],Publisher:publisher(i),Pages:n<150?'Short':n<300?'Medium':n<500?'Long':'Very long','Grimmory shelf':collections.filter(l=>l.place==='Grimmory'&&l.ids.includes(i)).map(l=>l.name),Source:localIds.includes(i)?'Local':comic(i)?'Kavita':'Grimmory',Downloaded:readyBooks.has(i)?'Yes':'No'}
 return [result[k]].flat().filter(Boolean)
}
const tagsFor=(ids,k)=>[...new Set(ids.flatMap(i=>values(i,k)))].sort()
const matching=(a,f,omit)=>a.filter(i=>Object.entries(f).every(([k,v])=>k===omit||!v.length||(k==='Range'?B(i).pages>=v[0]&&B(i).pages<=v[1]:v.some(x=>values(i,k).includes(x)))))
const normalize=t=>t.toLowerCase().normalize('NFKC').replaceAll('ё','е')
function searched(a,q){
 if(!q)return a
 const rank=i=>{const b=B(i),u=normalize(b.title+' '+(b.series||'')),t=normalize([u,b.author,b.genres,b.tags,b.moods,b.format,summaries[i]].join(' ')),v=normalize(q).trim()
 return u.includes(v)?1:v.split(/\s+/).every(w=>u.includes(w))?2:v.split(/\s+/).every(w=>t.includes(w))?3:4}
 return a.filter(i=>rank(i)<4).sort((a,b)=>rank(a)-rank(b))
}
const sortKey=(i,k)=>({Author:B(i).author.split(' ').pop(),Title:B(i).title,Series:B(i).series||'~',Pages:B(i).pages,'Date added':-i,Progress:-pct(i),'Number of issues':-siblings(i).length,Published:B(i).year}[k])
function sorted(a,k){return [...a].sort((x,y)=>String(sortKey(x,k)).localeCompare(String(sortKey(y,k)),undefined,{numeric:true})*(typeof sortKey(x,k)==='number'&&sortKey(x,k)<=0?-1:1))}
S=['Last read','Title','Author','Series','Pages','Date added','Number of issues']
function applyValue(k,v){term='';picks={[k]:[v]};focused=true;home()}
function filterOpen(opts={}){push('filters',{f:picks,...opts})}
function facetOpen(k,o=find('filters')){push('facet',{k,parent:o})}
function toggleValue(o,k,v){
 let a=o.f[k]??=[]
 if(k==='Pages'){delete o.f.Range;const b=['Short','Medium','Long','Very long'];if(a.length===1&&a[0]===v)a.length=0;else{let ns=[...a,v].map(v=>b.indexOf(v));o.f[k]=b.slice(Math.min(...ns),Math.max(...ns)+1)}paint()}
 else flip(a,v)
}
const countPicks=f=>Object.entries(f).reduce((n,[k,a])=>n+(k==='Range'?1:a.length),0)
const bookCount=n=>n+(n===1?' book':' books')
function jacketGroup(ids,n=3){
 return '<span class="jacketGroup" aria-hidden="true">'+ids.slice(0,n).map((i,j)=>'<span style="z-index:'+(n-j)+'">'+art(i)+'</span>').join('')+'</span>'
}
function valuePicker(o,ids,k,picked,toggle,filter=false){
 const q=normalize(o.q||''),options=[...new Set([...tagsFor(ids,k),...picked])]
 const items=options.map(t=>[t,ids.filter(i=>values(i,k).includes(t))]).filter(([t])=>normalize(t).includes(q))
 o.initialPicks??=[...picked]
 items.sort(([x],[y])=>Number(o.initialPicks.includes(y))-Number(o.initialPicks.includes(x)))
 if(k==='Pages')items.sort(([a],[b])=>['Short','Medium','Long','Very long'].indexOf(a)-['Short','Medium','Long','Very long'].indexOf(b))
 const search=options.length>7?field('Find',o,'q','Find '+({Genre:'a genre',Author:'an author'}[k]||'a value'),'search',true):''
 const choices=items.map(([t,a])=>pressed(act(jacketGroup(a,2)+'<span class="grow">'+esc(t)+'</span><small>'+bookCount(a.length)+'</small><span class="tick">'+I('check',15)+'</span>',()=>toggle(t),'choiceY pickerChoice',t+' · '+bookCount(a.length)),picked.includes(t))).join('')
 return search+(choices||hint('No matches for this search.'))+(filter&&k==='Pages'?pageRange(o.parent):'')
}
const pageRange=o=>row('Exact pages',()=>push('pages',{parent:o,low:o.f.Range?.[0]??0,high:o.f.Range?.[1]??1000}),o.f.Range?.join(' – ')||'0 – 1,000+')
function filterPool(o){
 return o.ids||searched(pool(),term)
}
function facetBlock(o,k){
 const a=matching(filterPool(o),k==='Pages'?{...o.f,Range:[]}:o.f,k),picked=o.f[k]||[],q=normalize(o.q||'')
 const tags=[...new Set([...tagsFor(a,k),...picked])].filter(t=>normalize(t).includes(q)||normalize(k).includes(q))
 if(!tags.length&&!(k==='Pages'&&o.f.Range))return ''
 const choices=tags.map(t=>[t,a.filter(i=>values(i,k).includes(t))])
 const open=()=>facetOpen(k,o)
 const status=k==='Reading status',genre=k==='Genre'
 if(status){
   const order=['Not started','In progress','Finished','On hold','Dropped']
   if(!q)for(const t of order)if(!tags.includes(t))choices.push([t,[]])
   choices.sort(([x],[y])=>order.indexOf(x)-order.indexOf(y))
   return '<div class="statusChart" role="group" aria-label="Reading status">'+choices.map(([t,b])=>pressed(act('<i style="--level:'+Math.round(100*b.length/Math.max(1,a.length))+'%"></i><b>'+b.length+'</b><span>'+I(statusIcons[t],15)+t+'</span>'+I('check',16),b.length||picked.includes(t)?()=>toggleValue(o,k,t):null,'part'+order.indexOf(t)),picked.includes(t))).join('')+'</div>'
 }
 if(!q&&!genre&&k!=='Format'&&k!=='Library'){
   const sub=k==='Pages'&&o.f.Range?o.f.Range.join(' – '):picked.join(', ')
   return act('<span class="grow">'+k+'</span><small>'+esc(sub||tags.length)+'</small>'+I('right',16),open,'browseFacet'+(sub?' active':''))
 }
 if(genre)choices.sort((a,b)=>b[1].length-a[1].length)
 const shown=choices.slice(0,6)
 if(genre){
  const used=new Set()
  for(const [,group] of shown){
   group.sort((i,j)=>Number(used.has(i))-Number(used.has(j)))
   if(group.length)used.add(group[0])
  }
 }
 const head=band(k,(choices.length>6||genre)?act('All '+choices.length+I('right',16),open,'linkY'):'')
 return head+'<div class="'+(genre?'genreChoices':'facetChoices')+'">'+shown.map(([t,b])=>pressed(act((genre?jacketGroup(b,2):'')+'<span>'+esc(t)+'</span><small>'+b.length+'</small>'+I('check',15),()=>toggleValue(o,k,t),'',t+' · '+bookCount(b.length)),picked.includes(t))).join('')+'</div>'
}
function filtersBody(o){
 const ids=matching(filterPool(o),o.f),n=ids.length,side=dock&&o===trail[0]
 const search=field('Find',o,'q','Genre, author, place or tag','search',true)
 const clear=act('Clear all',()=>{for(const k in o.f)delete o.f[k];o.q='';paint()},'linkY')
 const picked=Object.entries(o.f).flatMap(([k,a])=>(k==='Range'?[a.join('–')+' pages']:a).map(v=>act(esc(v)+I('close',14),()=>{if(k==='Range')delete o.f[k];else a.splice(a.indexOf(v),1);paint()},'','Remove '+v))).join('')
 const selected=picked?'<div class="chosenFacets">'+picked+clear+'</div>':''
 const blocks=facets(source).filter(k=>!hiddenFacets[source]?.includes(k)).map(k=>facetBlock(o,k)).join('')||hint('No matching filters')
 const main='<div class="discovery">'+search+selected+blocks+'</div>'
 const save=act(I('addlist',19)+'Save as list',()=>smartFilters(o.f),'linkY'),show=primary('Show '+bookCount(n),()=>{pop();if(!o.ids)select('.titlebar').scrollIntoView({block:'start'})})
 const preview=ids.length?jacketGroup(sorted(ids,S[states[1].sort])):''
 return side?'<div class="docktop">'+tools('<h3 class="grow">Filters</h3>',save,icon('close',pop,'Close filters'))+'</div>'+main:sheet('Filters'+preview,main,tools(o.ids?'':save,show),'discoverSheet')
}
views.filters=filtersBody
views.facet=o=>{
 const p=o.parent,k=o.k,a=matching(filterPool(p),k==='Pages'?{...p.f,Range:[]}:p.f,k)
 return sheet(k,valuePicker(o,a,k,p.f[k]||[],t=>toggleValue(p,k,t),true),primary('Done',pop))
}
function sortOrder(options,chosen,fn){
 const symbols=['clockY','titleY','authorY','stacksY','pageY','dateY','layerY']
 return '<div class="sortChoices">'+options.map(t=>pressed(act(I(symbols[S.indexOf(t)]||'sequenceY',19)+'<span>'+t+'</span>'+I('check',16),()=>fn(t)),t===chosen)).join('')+'</div>'
}
views.pages=o=>{
 const outside={...o.parent.f};delete outside.Range;delete outside.Pages
 const eligible=matching(filterPool(o.parent),outside)
 const max=Math.max(1000,...eligible.map(i=>Math.ceil(B(i).pages/50)*50))
 const bins=range(max/50).map(k=>eligible.filter(i=>Math.min(max/50-1,Math.floor(B(i).pages/50))===k).length)
 const count=()=>eligible.filter(i=>B(i).pages>=o.low&&B(i).pages<=o.high).length
 const histogram=bins.map((n,k)=>'<b class="'+(k*50<=o.high&&(k+1)*50>o.low?'inside':'')+'" style="height:'+(3+n*88/Math.max(1,...bins))+'%"></b>').join('')
 const update=(el,k)=>{
   const root=el.closest('.lengthY'), low=k==='low'
   const value=+el.value
   o[k]=low?Math.min(value,o.high):Math.max(value,o.low)
   if(el.type==='range')el.value=o[k]
   const pair=$('[data-limit="'+k+'"][type="'+(el.type==='range'?'number':'range')+'"]',root)
   pair.value=o[k]
   root.style.setProperty('--'+k,100*o[k]/max+'%')
   $$('.tinybar b',root).forEach((b,j)=>b.classList.toggle('inside',j*50<=o.high&&(j+1)*50>o.low))
   $('output',root).textContent=bookCount(count())
 }
 const controls=(type)=>['low','high'].map((k,i)=>{
   const title=i?'Maximum':'Minimum',name=title+(type==='range'?' slider':'')
   const input='<input data-limit="'+k+'" type="'+type+'" min="0" max="'+max+'" aria-label="'+name+'" value="'+o[k]+'" '+hook(el=>update(el,k),'input')+'>'
   return type==='range'?input:'<label>'+title+input+'</label>'
 }).join('')
 const submit=()=>{
   const [min,maxValue]=$$('.lengthY input[type=number]',select('#flows>.flow:last-child'))
   if(!min.value||!maxValue.value||!min.validity.valid||!maxValue.validity.valid||+min.value>+maxValue.value)return toast('Enter a range from 0 to '+max)
   delete o.parent.f.Pages;o.parent.f.Range=[+min.value,+maxValue.value];pop()
 }
 const body='<div class="lengthY" style="--low:'+100*o.low/max+'%;--high:'+100*o.high/max+'%"><div class="endsY">'+controls('number')+'</div><div class="tinybar">'+histogram+'</div><div class="spanY">'+controls('range')+'</div><div class="axisY"><span>0</span><output aria-live="polite">'+bookCount(count())+'</output><span>'+max+'</span></div></div>'
 return sheet('Page range',body,primary('Apply range',submit))
}
function catalogFull(){
 const d=D2(),active=reading.filter(i=>pool().includes(i)),activities=active.filter(i=>i!==current)
 const off=!!libState||!!term||!pool().includes(current)||!active.length
 d.classList.toggle('noActiveY',!active.length&&!libState&&!term&&source==='Grimmory');const save=focused;focused=save||off
 d.classList.toggle('docked',dock);d.classList.toggle('resultsOnly',dock||!!term)
 applyLayout();focused=save
 if(!off){
 shelfIds=activities;switchShelf(2,states[1].finished,true)
 const tabs=$$('.tabs button',d);$('span',tabs[0]).textContent=active.length;$('span',tabs[1]).textContent=done.length
 if(!states[1].finished&&!activities.length)select('.shelf').innerHTML='<p class="hint">Only one book in progress.</p>'
 }
 const so=S[states[1].sort],ids=matching(searched(pool(),term),picks)
 matches=term&&!states[1].sort?ids:sorted(ids,so)
 const emptyStates={empty:['Nothing here yet','Open an EPUB, PDF, CBZ or CBR file from this device.','Import a file',()=>push('files')],vacant:['No books yet','Books added to '+source+' will appear after the next sync.','Sync now',refreshLibrary],disconnected:[source+' isn’t connected','Sign in to browse this library.','Connect',()=>push('connect',{server:source})],unreachable:['Can’t reach '+source,'Check the address or your connection.','Try again',refreshLibrary]}
 let result=matches.map(i=>tile(2,i).replace('class="tile"','data-id="'+i+'" class="tile '+(fade.on&&pct(i)===100?'faded':'')+'"').replace('<small>'+B(i).author,'<small>'+(so==='Pages'?B(i).pages+' pages':B(i).author)).replace(B(i).title+'</b>',(source==='Kavita'&&i===25?'Star Courier · 3 issues':B(i).title)+'</b>')).join('')
 if(!result||libState){
 let notice=emptyStates[libState]||[term?'No search results':'No books match','Try a broader search or remove a filter.','Show all titles',()=>{term='';picks={};paint()}]
 result=libState==='loading'?'<div class="ghost"></div>'.repeat(12):'<div class="stateLib flow">'+empty(...notice)+(libState==='empty'?act('Connect a server',()=>push('start'),'minor'):'')+'</div>'
 }
 select('.grid').innerHTML=result
 select('.pastY')?.remove()
 if(d.classList.contains('noActiveY')&&done.length)select('.titlebar').insertAdjacentHTML('beforebegin','<div class="pastY flow">'+band('Recently finished',act('See all',()=>push('shelf',{tab:'Finished'}),'linkY'))+grid(done.slice(0,form?6:3),detail,i=>'Finished',[],form?6:3)+'</div>')
 for(const node of $$('.grid .tile',d)){
 const i=+node.dataset.id
 const badge=source==='Kavita'&&i===25?'3 issues':readyBooks.has(i)&&!local(i)?'↓':pct(i)===100&&score(i)?score(i)+' ★':''
 if(badge)node.insertAdjacentHTML('afterbegin','<span class="markY">'+badge+'</span>')
 if(zoom!==0&&platform==='Android')node.querySelector('b').insertAdjacentHTML('beforeend','<span class="itemMore" role="button" aria-label="Actions for '+B(i).title+'" '+hook(()=>detail(i,source==='Kavita'&&i===25))+'>'+I('more',18)+'</span>')
 }
 select('.titlebar h3').innerHTML=(term||countPicks(picks)?'Results':'All titles')+' <small>'+(libState?'':matches.length)+'</small>'
 updateActions()
 select('.context').innerHTML=(term?act(esc(term)+' ×',()=>{term='';paint()}):'')+Object.entries(dock?{}:picks).map(([k,a])=>(k==='Range'?[a.join('–')]:a).map(v=>act(esc(v)+' ×',()=>{if(k==='Range')delete picks[k];else a.splice(a.indexOf(v),1);paint()})).join('')).join('')

 select('.azY')?.remove();select('.syncY')?.remove()
 if(!term&&['Title','Series','Author'].includes(so)){
 let chars=new Set();d.insertAdjacentHTML('beforeend','<div class="azY">'+matches.map(i=>{let l=sortKey(i,so)[0].toUpperCase();if(chars.has(l))return '';chars.add(l);return act(l,()=>select('[data-id="'+i+'"]').scrollIntoView({block:'center'}))}).join('')+'</div>')}
 if((offline||V.checking)&&source!=='Local')d.insertAdjacentHTML('beforeend',act(V.checking?'Checking…':'Offline · Retry',refreshLibrary,'floatY syncY'))
 if(dock){let holder=select('.dock'),y=holder.scrollTop;holder.classList.add('flow');holder.innerHTML=filtersBody(trail[0]);holder.scrollTop=y}
}
function refreshLibrary(){libState='loading';V.checking=true;paint();setTimeout(()=>{libState='';V.checking=false;offline=false;paint();toast('Library up to date')},1400)}
views.options=()=>sheet('Library options',menuLink('book',(focused?'Show':'Hide')+' Continue reading',()=>{pop();toggle6()})+menuLink('sequenceY','Sort and display',()=>replace('sort'),S[states[1].sort]+' · '+sizes5[zoom]+' covers')+menuLink('finish','Select books',()=>replace('select',{ids:[]}))+menuLink('importY','Import a file',()=>replace('files'))+(source!=='Local'?menuLink('syncY','Refresh library',refreshLibrary):'')+hint('Long-press a cover to select books.'))
const resizeGrid=()=>band('Cover size',sizes5[zoom])+densityScale()
views.sort=()=>sheet('Sort and display',sortOrder(S,S[states[1].sort],v=>{states[1].sort=S.indexOf(v);paint()})+resizeGrid()+toggle('Fade finished titles',fade,'on')+chooseSetting(fade,'shape','Cover shape',['All the same','As printed']),primary('Done',pop))
views.search=o=>{
 const q=o.q||'',ids=searched(pool(),q)
 const suggest=q.length>1?['About','Genre','Mood','When','Set in'].flatMap(k=>tagsFor(pool(),k).filter(v=>normalize(v).includes(normalize(q))).map(v=>row(esc(v),()=>applyValue(k,v),k,I('diagonal',17),jacketGroup(matching(pool(),{[k]:[v]})),'suggestY'))).slice(0,6).join(''):''
 const recent=[...new Set([current,...reading,...pool()])].filter(i=>pool().includes(i)).slice(0,6)
 const books=q?(ids.map(i=>item(i,()=>detail(i),B(i).author+' · '+status(i))).join('')||empty('No matches','Try part of a name or a genre.','Clear search',()=>{o.q='';paint()})):grid(recent,detail,i=>B(i).author,[],form?4:3)
 const body=field('Title, creator or tag',o,'q','Title, author or tag','search',true)+(suggest?band('Filter by')+suggest:'')+band(q?'Books':'Recently opened',q?String(ids.length):'')+books
 return sheet('Search '+source,body,ids.length?primary('Show '+bookCount(ids.length)+' in Library',()=>{term=q;home()}):'','searchY')
}
views.select=o=>pageView(o.ids.length+' picked',grid(matches,i=>flip(o.ids,i),i=>status(i),o.ids),act('Select all',()=>{o.ids=matches.slice();paint()},'linkY'),tools(primary('Add to list',o.ids.length?()=>membership(o.ids):null),icon('download',o.ids.length&&source!=='Local'?()=>enqueue(o.ids):null,'Download'),statusButton(o.ids)))
views.bulk=o=>sheet('Reading status',Object.keys(statusIcons).filter(t=>['Grimmory','BookOrbit'].includes(source)||t==='Finished'||t==='Not started').map(t=>{
 const ids=o.ids.filter(i=>readingState(i)!==t&&(t!=='In progress'||B(i).aside))
 return menuLink(statusIcons[t],t,ids.length?()=>changeStatus(ids,t):null,'',commonState(o.ids)===t?I('check',16):o.ids.length>1?ids.length+'':'')
}).join(''))
const shelfPrefs={}
views.shelf=o=>{
 const k=o.tab||'In progress',prefs=shelfPrefs[k]??={layout:'Grid',sort:'Shelf order'},ids=k==='Finished'?done:k==='Up next'?[17,16,6]:reading
 const a=sorted(searched(ids,o.q),prefs.sort)
 return pageView('Reading shelves',seg(['In progress','Up next','Finished'],k,t=>{o.tab=t;paint()})+field('Search shelves',o,'q','Title or author','search',true)+band(k+' · '+a.length,act(prefs.sort+' ⌄',()=>push('shelfSort',{prefs,k}),'linkY'))+
 (!a.length?empty('Nothing here',o.q?'Try another title.':'This shelf is empty.',o.q?'Clear search':'Back to library',()=>{if(!o.q)return pop();o.q='';paint()}):prefs.layout==='Grid'?grid(a,detail,i=>status(i),[],[4,3,2,2,1][zoom]+form*(4-Math.floor(zoom/1.5))):a.map(i=>item(i,()=>detail(i),B(i).author+' · '+status(i))).join('')),icon('sort',()=>push('shelfSort',{prefs,k}),'Shelf display'))
}
views.shelfSort=({prefs,k})=>sheet('Shelf display',chooseSetting(prefs,'layout','View',['Grid','Rows'])+resizeGrid()+band('Sort by')+['Shelf order','Recent activity',...(k==='In progress'?['Progress']:[]),'Title','Series','Author','Date added'].map(t=>check(t,prefs.sort===t,()=>{prefs.sort=t;pop()})).join(''),primary('Done',pop))
Object.assign(scenes,{library:()=>{},small:()=>density(1),focus:()=>toggle6(),single:()=>{reading.splice(1);paint()},inactive:()=>{reading.length=0;paint()},shelf:()=>push('shelf'),next:()=>push('shelf',{tab:'Up next'}),rows:()=>{shelfPrefs['In progress']={layout:'Rows',sort:'Title'};push('shelf')},alpha:()=>{states[1].sort=1;focused=true;paint()},select:()=>push('select',{ids:[5,9]}),search:()=>push('search'),hits:()=>push('search',{q:'fan'}),miss:()=>push('search',{q:'Cascadia'}),results:()=>{term='glass';paint()},filters:()=>filterOpen(),refined:()=>{picks={Genre:['Fantasy']};filterOpen()},pages:()=>{filterOpen();push('pages',{parent:top(),low:150,high:500})},applied:()=>applyValue('Genre','Fantasy'),none:()=>{picks={Format:['PDF'],Series:['Meridian']};focused=true;paint()},empty:()=>{changeSource('Local');libState='empty';paint()}})
for(const [id,k] of Object.entries({facet:'Genre',place:'Set in',era:'When'}))scenes[id]=()=>{filterOpen();facetOpen(k)}
for(const k of ['loading','vacant','unreachable','disconnected'])scenes[k]=()=>{if(k==='disconnected')changeSource('Kavita');libState=k;paint()}
