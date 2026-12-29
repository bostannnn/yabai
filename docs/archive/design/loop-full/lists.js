function makeList(name,ids,kind='List',place='Your lists',extra={}){return {name,ids,kind,place,order:place==='Grimmory'||kind==='Smart'?'Date added':'Your order',...extra}}
const want=makeList('Want to read',[17,15,6,26,23],'Built-in'),stalled=makeList('Stalled',[23,30],'Smart','Your lists',{locked:true}),manual=makeList('Across the meridian',[1,5,17,3,9,20],'List','Your lists',{description:'An atlas of crossings, real and imagined.'})
const serverList=makeList('Courier run',issues.slice(),'Reading list','Kavita'),shared=makeList('Space stories',[25,12],'Collection','Kavita',{locked:true}),magic=makeList('Short nights',[1,15,16,30],'Magic shelf','Grimmory',{foreign:true})
const collections=[want,stalled,manual,makeList('Book club 2026',[5,3,9,1,7,12],'Shelf','Grimmory'),magic,makeList('Coastlines',[3,20,4],'Shelf','Grimmory'),serverList,shared,makeList('Winter reading',[]),makeList('Lanterns',[1,15],'Shelf','Grimmory')]
const places=['All','Your lists','Grimmory','Kavita'],visibility={Grimmory:{shared:true,empty:true},Kavita:{shared:true,empty:true,collections:true}}
const editable=l=>!l.locked&&!l.foreign,manualList=l=>editable(l)&&!l.rules&&!l.saved
const mosaic=l=>'<div class="mosaic">'+(l.ids.length?l.ids.slice(0,4).map(i=>cover(i)).join(''):I('list',28))+'</div>'
const listFacts=l=>l.kind+' · '+l.ids.length+' titles'
function openList(l){l.recent=Date.now();push('list',{l,narrow:{}})}
function manage(l){push('manage',{l})}
function listRail(a,rows=false){
 return rows?a.map(l=>tools(row(esc(l.name),()=>openList(l),listFacts(l),'',mosaic(l)),icon('more',()=>manage(l),'Manage '+l.name))).join(''):'<div class="listRail">'+a.map(l=>'<div>'+act(mosaic(l)+'<b>'+esc(l.name)+'</b><small>'+listFacts(l)+'</small>',()=>openList(l),'coverBtn')+icon('more',()=>manage(l),'Manage '+l.name)+'</div>').join('')+'</div>'
}
function canShow(l){const v=visibility[l.place];if(v?.finished==='Hide'&&l.ids.length&&l.ids.every(i=>pct(i)===100))return false;return !v||((!l.locked||v.shared)&&(l.kind!=='Collection'||v.collections)&&(l.ids.length||v.empty))}
views.lists=o=>{
 const place=o.place||'All',q=normalize(o.q||''),a=collections.filter(l=>canShow(l)&&!l.hidden&&(place==='All'||l.place===place)&&normalize(l.name).includes(q))
 const body=heading('Lists',tools(icon('plus',()=>push('newmenu'),'New list'),icon('more',()=>push('visible'),'What Lists shows')))+field('Find a list or book',o,'q','Search lists and books','search',true)+seg(places,place,x=>{o.place=x;o.kind='All';paint()})
 let rest=''
 if(place==='All'){
 for(const name of ['Pinned',...places.slice(1)]){
 const lists=a.filter(l=>name==='Pinned'?l.pinned:l.place===name&&!l.pinned)
 if(lists.length)rest+=band(name,name!=='Pinned'?act('See all '+lists.length,()=>{o.place=name;paint()},'linkY'):'')+listRail(lists)
 }
 }else{
 const kinds=['All',...new Set(a.map(l=>l.kind))],rows=a.filter(l=>!o.kind||o.kind==='All'||l.kind===o.kind)
 if(o.sort==='Year')rows.sort((a,b)=>(B(b.ids[0])?.year||0)-(B(a.ids[0])?.year||0));if(o.sort==='Name')rows.sort((a,b)=>a.name.localeCompare(b.name));if(o.sort==='Most books')rows.sort((a,b)=>b.ids.length-a.ids.length)
 const end=visibility[place]?.finished!=='Hide'&&visibility[place]?.finished!=='With rest'?rows.filter(l=>l.ids.length&&l.ids.every(i=>pct(i)===100)):[]
 const recent=rows.filter(l=>l.recent).slice(0,6)
 rest=seg(kinds,o.kind||'All',x=>{o.kind=x;paint()})+tools(act(o.sort||'Recently opened',()=>push('placeSort',{parent:o}),'linkY'),icon(o.rows?'grid':'list',()=>{o.rows=!o.rows;paint()},'Change layout'))+(recent.length?band('Recent')+listRail(recent)+band('All lists'):'')+listRail(rows.filter(l=>!end.includes(l)),o.rows)+(end.length?'<details><summary>Finished · '+end.length+'</summary>'+listRail(end,true)+'</details>':'')
 }
 if(q){const ids=searched(all,q).filter(i=>collections.some(l=>l.ids.includes(i)))
 rest+=band('Books in your lists')+(ids.map(i=>item(i,()=>detail(i),collections.filter(l=>l.ids.includes(i)).map(l=>esc(l.name)+' · '+(l.ids.indexOf(i)+1)+' of '+l.ids.length).join(' / '))).join('')||hint('No matching books'))}
 return pageView('',body+rest+row('What Lists shows',()=>push('visible'),collections.filter(l=>l.hidden).length+' hidden'))
}
views.placeSort=({parent})=>sheet('Sort lists',['Recently opened','Name','Most books',...(parent.place==='Kavita'?['Year']:[])].map(v=>check(v,v===parent.sort,()=>{parent.sort=v;pop()})).join(''))
views.manage=({l})=>sheet('List actions','<div class="bookLabel">'+mosaic(l)+'<div><b>'+esc(l.name)+'</b><small>'+listFacts(l)+'</small></div></div>'+menuLink('save',l.pinned?'Unpin':'Pin to top',()=>{l.pinned=!l.pinned;l.hidden=false;pop()})+menuLink('eyeY',l.hidden?'Show again':'Hide from Lists',()=>{l.hidden=!l.hidden;l.pinned=false;pop()})+menuLink('finish','Select several',()=>replace('several',{ids:[l]}))+menuLink('pencil','Edit',editable(l)?()=>{trail.pop();editList(l)}:null,editable(l)?'':l.foreign?'Change these rules in Grimmory.':'Read only'))
views.several=o=>pageView('Select lists',collections.map(l=>check(esc(l.name),o.ids.includes(l),()=>flip(o.ids,l),listFacts(l))).join(''),act('All',()=>{o.ids=collections.slice();paint()},'linkY'),tools(...['Pin','Hide'].map(x=>act(x,()=>{o.ids.forEach(l=>{l.hidden=x==='Hide';l.pinned=!l.hidden});pop();toast(x==='Hide'?'Lists hidden':'Pinned',x==='Hide'?'Undo':'',()=>{o.ids.forEach(l=>l.hidden=false);paint()})},'minor'))))
views.visible=o=>{
 const s=o.server||'Grimmory',v=visibility[s]
 return sheet('What Lists shows',seg(['Grimmory','Kavita'],s,t=>{o.server=t;paint()})+toggle(s==='Kavita'?'Shared reading lists':'Public shelves',v,'shared')+(s==='Kavita'?toggle('Collections',v,'collections'):'')+toggle('Empty lists',v,'empty')+chooseSetting(v,'finished','Finished lists',['At end','Hide','With rest'])+band('Hidden')+(collections.filter(l=>l.hidden).map(l=>row(esc(l.name),()=>{l.hidden=false;paint()},'','Show')).join('')||hint('No hidden lists.')),primary('Done',pop))
}
function removeBooks(l,ids){
 const old=l.ids.slice();l.ids=l.ids.filter(i=>!ids.includes(i));paint();toast('Removed from list','Undo',()=>{l.ids=old;paint()})
}
function startAdding(l){push('add',{l,ids:l.ids.slice(),f:{}})}
views.list=o=>{
 const l=o.l
 if(l.rules)l.ids=smartMatches(l)
 if(l.saved)l.ids=matching(all,l.saved)
 const ids=sorted(l.ids,l.order),next=ids.find(i=>pct(i)!==100),shown=matching(ids,o.narrow).filter(i=>!l.hide||pct(i)<100)
 const readItem=i=>l.kind==='Collection'?push('issues',{i}):openReader(i,l.order==='Your order'?l:null)
 const details=over(l.place+(l.kind==='List'?'':' · '+l.kind))+heading(esc(l.name))+(l.description?hint(esc(l.description)):'')+'<div class="listStats">'+ids.length+' books · '+ids.filter(i=>pct(i)===100).length+' read</div>'
 const resume=next?act(cover(next)+'<span class="grow"><small>'+(pct(next)?'Continue · page '+page(next):'Read next')+'</small><b>'+esc(B(next).title)+'</b></span><span class="openNext">'+I('next',20)+'</span>',()=>readItem(next),'resumeY'):''
 const hero='<div class="listHero">'+mosaic(l)+'<div>'+details+'</div>'+resume+'</div>'
 const action=manualList(l)?act(I('plus',18)+'Add books',()=>startAdding(l),'minor'):editable(l)?act('Change filters',()=>editList(l),'minor'):hint(l.foreign?'Change the rules in Grimmory’s web app.':l===stalled?'Started, then left for 21 days.':'Shared collection · Read only')
 const opts=tools(action,editable(l)?act(I('pencil',17)+'Edit',()=>editList(l),'minor'):'')+(l.place==='Your lists'&&manualList(l)?toggle('Keep the next 3 downloaded',l,'keep',l.keep?ids.filter(i=>pct(i)<100).slice(0,3).filter(i=>readyBooks.has(i)).length+' ready on this device':'In reading order, including offline',()=>{if(l.keep)enqueue(ids.filter(i=>pct(i)<100&&!localIds.includes(i)).slice(0,3),true)}):'')
 const toolsY=band('Books · '+shown.length,tools(catalogTools(countPicks(o.narrow),l.order,()=>filterOpen({f:o.narrow,ids}),()=>push('listSort',{l}),true),icon('check',()=>{o.selected=o.selected?null:[];paint()},'Select books')))
 return pageView('Lists',hero+opts+toolsY+(o.selected?'<div class="selectActions">'+tools('<b class="grow">'+o.selected.length+' picked</b>',act('Add to list',o.selected.length?()=>membership(o.selected):null,'linkY'),manualList(l)?act('Remove',o.selected.length?()=>{removeBooks(l,o.selected);o.selected=null;paint()}:null,'linkY danger'):'')+'</div>':'')+
 (shown.length?grid(shown,i=>o.selected?flip(o.selected,i):readItem(i),i=>(l.order==='Your order'?ids.indexOf(i)+1+' · ':'')+(i===next?'Next':status(i)),o.selected||[]):empty(ids.length?'Nothing matches':'No books yet',ids.length?'Change the filters to see the rest.':'Pick titles from your library.',ids.length?'Clear filters':'Add books',()=>{if(!ids.length)return startAdding(l);l.hide=false;o.narrow={};paint()}))+(l.missing?row('Star Courier #4',null,'Not in your library'):'')
 ,icon('more',()=>manage(l),'List options'))
}
views.listSort=({l})=>sheet('List order',[...(l.place==='Grimmory'||l.rules?[]:['Your order']),'Date added','Title',...(l.rules?['Published']:[])].map(t=>check(t,l.order===t,()=>{l.order=t;paint()},t==='Your order'?'Read next follows this order.':'')).join('')+toggle('Hide finished',l,'hide'),primary('Done',pop))
function editList(l){if(l.rules)return push('smart',{draft:structuredClone(l),l});if(l.saved)return smartFilters(l.saved,l);push('edit',{l,d:structuredClone(l)})}
function deleteList(l){ask(l===want?'Empty Want to read?':'Delete this list?','The books will stay in your library.',l===want?'Empty':'Delete',()=>{if(l===want)l.ids=[];else collections.splice(collections.indexOf(l),1);home(1)})}
views.edit=({l,d})=>pageView('Edit list',split((l===want?'':field('List name',d,'name')+area('Description',d,'description','What belongs here?'))+row('Order',()=>push('listSort',{l:d}),d.order)+act(l===want?'Empty list':'Delete list',()=>deleteList(l),'danger linkY'),band('Reading order',bookCount(d.ids.length))+hint('Drag a title to move it. Tap for more options.')+reorder(d.ids,(i,k)=>row(esc(B(i).title),()=>push('move',{d,k}),B(i).author,'','<span class="positionY">'+pad2(k+1)+'</span>'+cover(i)))),act('Cancel',pop,'linkY'),primary('Done',()=>{if(!d.name.trim())return toast('Name your list');if(offline&&l.place!=='Your lists')return toast('Couldn’t save to '+l.place);Object.assign(l,d);pop()}))
views.move=({d,k})=>sheet('Reading order',bookLabel(d.ids[k],'Book '+(k+1)+' of '+d.ids.length)+menuLink('sequenceY','Move to top',()=>{trail.pop();d.order='Your order';move(d.ids,k,0)})+menuLink('close','Remove book',()=>{d.ids.splice(k,1);pop()}))
views.add=o=>pageView('Adding to '+esc(o.l.name),field('Search library',o,'q','Book or author','search',true)+grid(matching(searched(all,o.q),o.f),i=>flip(o.ids,i),i=>status(i),o.ids),icon('filter',()=>filterOpen({f:o.f,ids:all}),'Filters'),primary('Done · '+o.ids.length+' picked',()=>{o.l.ids=o.ids;pop()}),'fullscreen')
views.membership=({ids})=>sheet('Add to list',hint(ids.length===1?B(ids[0]).title:ids.length+' books')+collections.filter(l=>manualList(l)&&(l.place==='Your lists'||l.place===source)).map(l=>check(esc(l.name),ids.every(i=>l.ids.includes(i)),()=>{
 if(offline&&l.place!=='Your lists')return toast('Couldn’t save to '+l.place)
 if(ids.every(i=>l.ids.includes(i)))l.ids=l.ids.filter(i=>!ids.includes(i));else l.ids=[...new Set([...l.ids,...ids])];paint()
 },l.place+(ids.length===1&&l.ids.includes(ids[0])?' · Number '+(l.ids.indexOf(ids[0])+1)+' of '+l.ids.length:''),mosaic(l))).join('')+(source==='Kavita'?hint('Want to read also adds the series on Kavita.'):'')+row('New list',()=>push('create',{ids}),'','',I('plus'),'newListY'),primary('Done',pop))
views.newmenu=()=>sheet('New',menuLink('listsY','List',()=>replace('create'),'Pick the books yourself')+menuLink('refineY','Smart list',()=>replace('smart',{draft:newSmart()}),'Updates when books match your rules')+menuLink('importY','Import a reading list',()=>replace('importcbl'),'ComicBookLover · .cbl'))
views.create=o=>sheet('New list',field('Name',o,'name','Weekend reading')+band('Save to')+['Your lists',...connected.filter(x=>x!=='Local')].map(v=>check(v==='Your lists'?'On this device':v,(o.place||'Your lists')===v,()=>{o.place=v;paint()},v==='Grimmory'?'Shelf':v==='Kavita'?'Reading list':'Books from any source',sourceMark(v==='Your lists'?'Local':v))).join(''),primary('Create list',()=>{
 if(!o.name?.trim())return toast('Enter a list name')
 const l=makeList(o.name,o.ids?.slice()||[],o.place==='Grimmory'?'Shelf':o.place==='Kavita'?'Reading list':'List',o.place);collections.push(l)
 if(o.ids)pop();else{trail.pop();openList(l);startAdding(l)}
}))
views.importcbl=()=>sheet('Import reading list',row('Courier run.cbl',()=>{const l=makeList('Courier run · Imported',issues.slice(),'List','Your lists',{missing:true});collections.push(l);trail.pop();openList(l);toast('Imported 3 of 4 issues')},'4 issues · 1 missing')+row('Archive.cbl',()=>toast('Couldn’t read this list. Choose another CBL file.'),'Invalid file'))
views.listwin=({l=manual})=>sheet('List finished',mosaic(l)+heading(esc(l.name))+hint('2 – 12 December 2026')+info('Titles',l.ids.length)+info('Series','2')+info('Reading time','12 h 41 min')+info('Reading days','8')+hint('Saved in your December journal.')+act('Delete the list',()=>deleteList(l),'linkY danger'),primary('Done',pop),'finishY')

function newSmart(){return makeList('',[],'Smart','Your lists',{rules:[],match:'All',limit:'All'})}
function testRule(i,r){
 if(r.rules)return !r.rules.length||r.rules[r.match==='Any'?'some':'every'](x=>testRule(i,x))
 const {key:k,op,v}=r
 if(['Pages','Published'].includes(k)){const n=k==='Pages'?B(i).pages:B(i).year;return op==='Between'?n>=+r.low&&n<=+r.high:op==='Under'?n<+r.low:n>+r.low}
 if(['Last read','Added'].includes(k))return (i*3<=+r.low*({Weeks:7,Months:30}[r.unit]||1))===(op==='In last')
 let tags=values(i,k);return op==='All of'?v.every(x=>tags.includes(x)):v.some(x=>tags.includes(x))!==(op==='None of')
}
const smartMatches=d=>sorted(all.filter(i=>testRule(i,d)),d.order).slice(0,+d.limit||36)
function ruleLine(d,r,k){
 const many=r.v.length>1, exclude=r.op==='None of'
 const op=r.v.length?(exclude?'is not':many?(r.op==='Any of'?'is one of':'includes all'):'is'):r.op.toLowerCase()
 const values=r.v.length?r.v.join(', '):r.low+(r.op==='Between'?' – '+r.high:'')+(['Added','Last read'].includes(r.key)?' '+(r.unit||'days').toLowerCase():'')
 const title=esc(r.key)+' '+op+' <strong>'+esc(values)+'</strong>'
 return '<div class="ruleLine">'+act('<span>'+title+'</span>'+I('down',17),()=>push('rule',{d,k,r:structuredClone(r)}),'editRule')+icon('close',()=>{d.rules.splice(k,1);paint()},'Remove rule')+'</div>'
}
function ruleBlock(d,nested=false){
 const showMatch=d.rules.length>1||nested
 const match=showMatch?chooseSetting(d,'match',nested?'Within this group':'Match rules',['All','Any']):''
 const rows=d.rules.map((r,k)=>r.rules?'<div class="nest">'+ruleBlock(r,true)+act('Remove group',()=>{d.rules.splice(k,1);paint()},'linkY')+'</div>':ruleLine(d,r,k))
 return '<div class="rulesY">'+match+rows.join('<div class="joinRule">'+(d.match==='Any'?'or':'and')+'</div>')+tools(act(I('plus',17)+'Add rule',()=>push('rule',{d}),'linkY'),nested?'':act(I('layerY',17)+'Add group',()=>{d.rules.push({rules:[],match:'Any'});paint()},'linkY'))+'</div>'
}
function smartChoice(d,k,label,choices){
 const current=d[k]||choices[0]
 return act('<span>'+label+'</span><b>'+esc(current)+'</b>'+I('down',17),()=>push('smartOption',{d,k,label,choices,current}),'smartChoice')
}
views.smartOption=({d,k,label,choices,current})=>sheet(label,choices.map(v=>check(v,v===current,()=>{d[k]=v;pop()})).join(''))
views.smart=({draft:d,l})=>{
 const ids=smartMatches(d)
 return pageView('Smart list',split(field('Name',d,'name','My smart list')+ruleBlock(d)+'<div class="smartOptions">'+smartChoice(d,'limit','Limit',['10','25','50','All'])+smartChoice(d,'order','Sort by',['Date added','Title','Published'])+'</div>'+(l?act('Delete list',()=>deleteList(l),'linkY danger'):''),band(ids.length+(ids.length===1?' match':' matches'))+(ids.length?grid(ids.slice(0,12),detail,i=>status(i),[],form?3:2):empty('Nothing matches','Try removing '+(d.rules.find(r=>!all.some(i=>testRule(i,r)))?.key||'a rule')+' or matching any rule.'))),act('Discard',pop,'linkY'),primary('Save list',()=>{if(!d.name.trim()||!d.rules.length)return toast('Add a name and a rule');if(l)Object.assign(l,d);else collections.push(d);trail.pop();if(!l)openList(d);else paint()}),'fullscreen')
}
views.rule=o=>{
 const keys=['Author','Series','Genre','About','Set in','When','Mood','Language','Publisher','Pages','Published','Reading status','Last read','Added','Format','Grimmory shelf','Downloaded','Source']
 if(!o.r)return sheet('Add a rule',keys.map(k=>row(k,()=>{o.r={key:k,v:[],op:['Pages','Published'].includes(k)?'Under':['Last read','Added'].includes(k)?'In last':'Any of'};paint();select('#flows>.flow:last-child .roll').scrollTop=0})).join(''))
 const r=o.r,k=r.key,num=['Pages','Published'].includes(k),time=['Last read','Added'].includes(k)
 return sheet(k,chooseSetting(r,'op','Condition',num?['Under','Over','Between']:time?['In last','Not in last']:['Any of','All of','None of'])+(num||time?field('Value',r,'low','','number')+(r.op==='Between'?field('To',r,'high','','number'):'')+(time?chooseSetting(r,'unit','Unit',['Days','Weeks','Months']):''):valuePicker(o,all,k,r.v,t=>flip(r.v,t))),primary('Apply rule',()=>{if(!r.v.length&&!r.low)return toast('Choose a value');o.d.rules[o.k??o.d.rules.length]=r;pop()}))
}
function smartFilters(f,l){push('saved',{f:structuredClone(f),name:l?.name,l})}
views.saved=o=>sheet('Smart list',field('List name',o,'name','Saved search')+row('Change filters',()=>filterOpen({f:o.f,ids:all}),matching(all,o.f).length+' match now · '+(o.l?.ids.length||0)+' before')+Object.entries(o.f).map(([k,a])=>info(k,a.join(', '))).join('')+act('Discard',pop,'linkY'),primary('Save changes',()=>{if(!o.name?.trim())return toast('Name your list');const l=o.l||newSmart();delete l.rules;l.saved=o.f;l.name=o.name;if(!o.l)collections.push(l);home(1);openList(l)}))
for(const [k,l] of Object.entries({want,stalled,manual,magic,shared,serverlist:serverList,blanklist:collections[8],partial:makeList('Courier run',issues,'Imported','Your lists',{missing:true})}))scenes[k]=()=>{home(1);openList(l)}
Object.assign(scenes,{lists:()=>home(1),placeLists:()=>push('lists',{place:'Grimmory'}),listsearch:()=>push('lists',{q:'glass'}),manage:()=>{home(1);manage(manual)},several:()=>{home(1);push('several',{ids:[want,manual]})},edit:()=>{scenes.manual();editList(manual)},add:()=>{scenes.manual();startAdding(manual)},deleteList:()=>{scenes.edit();deleteList(manual)},listpick:()=>{scenes.manual();top().selected=[5,17];paint()},smart:()=>{home(1);let draft=newSmart();draft.name='A little mystery';draft.rules.push({key:'Genre',op:'Any of',v:['Mystery']});push('smart',{draft})},rule:()=>{scenes.smart();push('rule',{d:top().draft,k:0,r:{key:'Genre',v:['Mystery'],op:'Any of'}})},group:()=>{scenes.smart();top().draft.rules.push({match:'Any',rules:[{key:'Format',op:'Any of',v:['EPUB']},{key:'Pages',op:'Under',v:[],low:200}]});paint()},zero:()=>{scenes.smart();top().draft.rules.push({key:'Pages',op:'Under',v:[],low:1});paint()},saved:()=>smartFilters({Genre:['Fantasy']}),shelferror:()=>{offline=true;home(1);editList(collections[3]);toast('Couldn’t save to Grimmory · Offline')},orderend:()=>{begin(5,{l:manual,p:10});push('end',{i:5,l:manual})},listend:()=>{scenes.orderend();push('listwin',{l:manual})}})
for(let k of ['newmenu','create','visible','importcbl'])scenes[k]=()=>{home(1);push(k)}

scenes.smartLimit=()=>{scenes.smart();push('smartOption',{d:top().draft,k:'limit',label:'Limit',choices:['10','25','50','All'],current:'All'})}
scenes.smartOrder=()=>{scenes.smart();push('smartOption',{d:top().draft,k:'order',label:'Sort by',choices:['Date added','Title','Published'],current:'Date added'})}
