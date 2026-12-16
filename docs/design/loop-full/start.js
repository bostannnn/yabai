const params=new URLSearchParams(location.search)
async function start(){
 await boot
 const d=D2();d.insertAdjacentHTML('beforeend','<div id="flows"></div>')
 platform=params.get('os')||(+params.get('size')?'Android':'iOS')
 $('aside').insertAdjacentHTML('beforeend','<select id="os" aria-label="Platform"><option>iOS</option><option>Android</option></select>')
 $('#os').value=platform;$('#os').onchange=e=>{platform=e.target.value;paint()}
 $('#jump').innerHTML=Object.entries(groups).map(([g,a])=>'<optgroup label="'+g+'">'+Object.entries(a).map(([v,t])=>'<option value="'+v+'">'+t+'</option>').join('')+'</optgroup>').join('')
 const scene=params.get('view')||'book';$('#jump').value=scene
 $('#jump').onchange=e=>{location.search=new URLSearchParams({view:e.target.value,size:form,theme,os:platform})}
 catalog=catalogFull;library=changeSource;go=home;details=(n,i)=>detail(i,source==='Kavita'&&i===25&&!has('issues'));read=(n,i)=>openReader(i)
 seeAll=()=>push('shelf',{tab:states[1].finished?'Finished':'In progress'})
 sorting=()=>push('sort');choice=(n,k)=>k?sorting():filterOpen()
 updateActions=drawTools
 select('.paneBtn').onclick=()=>{if(dock)closeTo();toggle6()}
 aux=(n,k)=>k<4?home(k):push(['search','switcher','downloads','options'][k-4])
 searchMode=()=>push('search',{q:term});themePanel=()=>home(3)
 Y.add=()=>push('start',{add:true});rebuildRail();bindJournal()
 size=i=>{nativeSize(i);paint()};pickTheme=i=>{nativeTheme(i);paint()}
 size(params.has('size')?+params.get('size'):0);pickTheme(+params.get('theme')||0)
 if(params.has('still')&&!paused)pause()
 let down,held=false
 d.addEventListener('contextmenu',e=>{if(e.target.closest('.tile,.listRail,.coverBtn'))e.preventDefault()})
 d.addEventListener('pointerdown',e=>{
 const card=e.target.closest('.listRail>div,.listHero,.flow.stage .coverBtn')
 if(!card)return
 const l=find('list'),k=card.querySelector('b')?.textContent
 if(!l&&!has('lists'))return
 down=setTimeout(()=>{
 const list=collections.find(x=>x.name===k)
 if(list)manage(list)
 else if(l){const i=l.l.ids.find(i=>B(i).title===k);if(i){l.selected=[i];paint()}}
 },540)
 })
 d.addEventListener('pointerdown',e=>{const tile=e.target.closest('.tile');if(!tile)return
 const i=+tile.getAttribute('onclick')?.match(/,(\d+)/)?.[1];if(!i)return
 held=false;down=setTimeout(()=>{held=true;platform==='iOS'?push('quick',{i}):push('select',{ids:[i]})},510)})
 for(const ev of ['pointerup','pointercancel','pointermove'])d.addEventListener(ev,()=>clearTimeout(down))
 d.addEventListener('click',e=>{if(held&&e.target.closest('.tile')){e.stopImmediatePropagation();held=false}},true)
 select('.scroller').addEventListener('scroll',e=>{select('.toTopY')?.remove();if(e.target.scrollTop>300)d.insertAdjacentHTML('beforeend',btn('↑',"Y.up()",'round floatY toTopY','Back to top'))})
 Y.up=()=>select('.scroller').scrollTop=0
 window.addEventListener('keydown',e=>{
 if(e.key==='Escape'){e.stopImmediatePropagation();if(top()?.key==='reader')exitReader();else if(top()?.key==='settings'&&top().tab){top().tab=null;paint()}else if(top()?.key==='shelf'&&top().q){top().q='';paint()}else if(top())pop();else if(term){term='';paint()}else home()}
 if(!e.target.matches('input,textarea')&&top()?.key==='reader'&&['ArrowLeft','ArrowRight'].includes(e.key))turn(e.key==='ArrowRight'?1:-1)
 },true)
 const run=scenes[scene]||(()=>push(scene))
 run();resize();window.studyReady=true
 Y.state=()=>({scene,trail:trail.map(t=>t.key),form,theme})
}
start()
