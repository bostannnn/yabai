B(12).format='CBR'
const issues=[25,6,26],comic=i=>/^CB/.test(B(i).format),siblings=i=>all.filter(k=>B(i).series&&B(k).series===B(i).series).sort((a,b)=>B(a).seriesNumber-B(b).seriesNumber), local=i=>source==='Local'&&localIds.includes(i)
const summaries={
5:'On a river that changes course every winter, a surveyor inherits a ferry, a box of maps and a promise no one remembers making. At the last crossing before the thaw, a passenger asks for a town she drew as a child.',
17:'A brass compass arrives at the observatory with a needle pointing straight down. To find its maker, the youngest apprentice must follow an abandoned railway through the salt flats.',
20:'Two cities share one horizon and disagree about where the moon belongs. When the tide fails to turn, a reluctant astronomer sets off across the dry seabed.',
7:'A collection of letters, folding studies and short essays on the surprising distances a single sheet of paper can travel.',
3:'After seven years at sea, Elin returns to a coast where fruit grows white with salt and the orchards are slowly walking inland.'}
function detail(i,group=false){push('detail',{i,group})}
function detailClose(){while(has('detail'))trail.pop();paint()}
const statusIcons={'Not started':'emptyRing','In progress':'book','On hold':'pause','Dropped':'stopY','Finished':'finish'}
function readingState(i){return B(i).aside||(pct(i)===100?'Finished':pct(i)?'In progress':'Not started')}
function commonState(ids){return ids.every(i=>readingState(i)===readingState(ids[0]))?readingState(ids[0]):'Mixed'}
function statusButton(ids){
 if(!ids.length)return ''
 const t=commonState(ids)
 return act(I(statusIcons[t]||'book',19)+t+I('down',15),()=>push('bulk',{ids}),'linkY','Reading status, '+t)
}
function changeStatus(ids,t){
 ids.forEach(i=>{
   const b=B(i)
   delete b.aside
   if(t==='Finished'||t==='Not started'){b.percent=t==='Finished'?100:0;b.spot=b.percent?b.pages:1}
   else if(t!=='In progress')b.aside=t
 })
 syncShelves();pop();toast(ids.length+' · '+t)
}
function syncShelves(){
 const active=order.filter(i=>readingState(i)==='In progress')
 reading.splice(0,reading.length,...active);done=order.filter(i=>readingState(i)==='Finished')
 if(!active.includes(current)&&active.length)selectBook(active[0])
 shelfIds=active.filter(i=>i!==current);switchShelf(2,states[1].finished,true)
}
function deleteLocal(i){ask('Remove from library?',B(i).title+' will leave Local. The original file stays in Files.','Remove book',()=>{localIds=localIds.filter(k=>k!==i);if(!localIds.length)libState='empty';home();toast('Removed from Local')})}
function undownload(ids){
 ids=ids.filter(i=>readyBooks.has(i));ids.forEach(i=>{readyBooks.delete(i);delete job[i]});paint()
 toast('Removed from device','Undo',()=>{ids.forEach(i=>readyBooks.add(i));paint()})
}
function membership(ids){push('membership',{ids})}
function info(label,value){return '<div class="facts"><span>'+label+'</span><b>'+value+'</b></div>'}
views.detail=o=>{
 const {i,group}=o,b=B(i),s=siblings(i),ids=group?s:[i],p=pct(i),available=ids.filter(k=>readyBooks.has(k)),waiting=ids.some(k=>busy(k)),here=local(i)
 const title=group?b.series:b.title,head=group?s.length+' issues':b.format+'  ·  '+b.pages+' pages'
 const next=()=>push('issues',{i})
 const main=group?'Show issues':p===100?'Read again':p?'Continue · page '+page(i):'Start reading'
 const headline='<div class="bookTop">'+cover(i,group?'pile':'')+'<div>'+over(head)+'<h2>'+title+'</h2>'+hint(b.author)+(s.length&&!group?act(b.series+' · '+(s.indexOf(i)+1)+' of '+s.length+I('right',13),next,'linkY'):'')+'</div></div>'
 const actions='<div class="bookActions">'+
 (!here?actionKey(waiting?'history':available.length===ids.length?'saved':'download',waiting?'In queue':available.length===ids.length?'On device':'Download',()=>waiting||available.length===ids.length?push('downloads'):enqueue(ids)):'')+
 actionKey('addlist','Add to list',()=>membership(ids))+'</div>'
 const started=ids.filter(k=>pct(k)>0&&pct(k)<100)
 const progress=group?hint(available.length+' of '+ids.length+' issues on device')+(started.length?tools(hint(started.length+' started, unfinished '+(started.length===1?'issue':'issues')),statusButton(started)):''):'<div class="readMark">'+tools('<b>'+p+'%</b>',statusButton(ids))+bar(p)+'</div>'
 const about=summaries[i]||(comic(i)?'The last courier out of Port Meridian finds a message addressed to a star that went dark a hundred years ago. The delivery window closes at dawn.':'No description from '+source+'.')
 const metadata=[['Genre',b.genres],['About',b.tags],['Mood',b.moods]].map(([k,a])=>a?.length?'<div class="facts"><span>'+k+'</span><div>'+a.map(v=>act(v+I('diagonal',12),()=>applyValue(k,v),'linkY')).join('')+'</div></div>':'').join('')
 const names=collections.filter(l=>l.name!=='Stalled'&&l.ids.some(k=>ids.includes(k)))
 const used=new Set([i]),rel=(name,a,more=false)=>{
 const data=a.filter(k=>!used.has(k));data.forEach(k=>used.add(k))
 return data.length?band(name,more?act('See all',next,'linkY'):'')+grid(data.slice(0,6),detail,k=>B(k).author,[],3):''}
 return sheet(group?'Series':here?'Local file':source,headline+progress+actions+
 (group?chooseSetting(seriesPrefs,'direction','Direction',directions)+chooseSetting(seriesPrefs,'mode','Open as',modes):'')+
 band('About')+'<p class="synopsis">'+about+'</p>'+metadata+
 (!group?info('Format',b.format)+info('Pages',b.pages)+(b.format==='EPUB'?info('Chapters',10):''):'')+info('Language',b.language==='en'?'English':'Russian')+info('Publisher',publisher(i))+info('Published',b.year)+info('Added','8 October 2026')+
 (names.length?band('In your lists')+names.map(l=>row(esc(l.name),()=>openList(l),l.order==='Your order'?'Number '+(l.ids.indexOf(i)+1)+' of '+l.ids.length+' · Read next follows this list':l.kind,I('right',17),mosaic(l))).join(''):'')+
 (!group?row('Reading journal',()=>entry(i),score(i)?score(i)+' ★':'Rating, review and sessions'):'')+
 rel(group?'Issues':'More in this series',group?s.filter(x=>x!==i):s,true)+rel('More by '+b.author,all.filter(k=>B(k).author===b.author))+
 rel('Similar titles',all.filter(k=>[...b.tags,...b.genres].filter(v=>[...B(k).tags,...B(k).genres].includes(v)).length>=2))+
 (here?row('Remove from library',()=>deleteLocal(i),'','',I('close'),'danger'):available.length?row('Remove download',()=>undownload(ids),'Keep in '+source,'',I('close'),'danger'):''),
 primary(I(group?'grid':'book',21)+main,group?next:()=>openReader(i)),'detail',detailClose)
}
views.issues=o=>{
 const b=B(o.i),a=siblings(o.i),q=(o.q||'').toLowerCase(),items=a.filter(k=>B(k).title.toLowerCase().includes(q))
 return pageView('Series',heading(b.series)+hint(a.length+' titles · '+a.filter(i=>pct(i)===100).length+' finished · '+a.filter(i=>readingState(i)==='In progress').length+' in progress')+field('Search this series',o,'q','Title or number','search',true)+(items.length?grid(items):empty('Nothing found','Try another issue number','Clear search',()=>{o.q='';paint()})),icon('more',()=>detail(o.i,true),'Series details'))
}
views.quick=({i})=>sheet('Book actions',bookLabel(i,B(i).author+' · '+status(i))+menuLink('pageY','Book details',()=>replace('detail',{i}))+menuLink('book','Read',()=>openReader(i))+menuLink(statusIcons[readingState(i)],'Reading status',()=>push('bulk',{ids:[i]}),'',readingState(i)+I('down',16))+menuLink('addlist','Add to list',()=>membership([i]))+menuLink('finish','Select',()=>replace('select',{ids:[i]})))
Object.assign(scenes,{book:()=>detail(5),about:()=>{detail(5);select('.detail .roll').scrollTop=392},related:()=>{detail(5);detail(17)},long:()=>{B(19).title='The Mapmaker’s Daughter and the Vanishing Islands of the Southern Sea';detail(19)},missing:()=>{missing=true;detail(5);selectBook(5,true)},unread:()=>detail(10),complete:()=>detail(1),comic:()=>detail(6),series:()=>{connectDemo();detail(25,true)},issues:()=>{connectDemo();push('issues',{i:25})},local:()=>{changeSource('Local');detail(7)},remove:()=>{scenes.local();deleteLocal(7)},quick:()=>push('quick',{i:5}),membership:()=>{detail(5);membership([5])}})
