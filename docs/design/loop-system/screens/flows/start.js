const params=new URLSearchParams(location.search)
// Scroll the content under the dock. Its position never changes the scroll range.
let revealPhoneDock=()=>{}
function mountPhoneDock(d){
 const sc=select('.scroller'),nav=select('nav'),motion=matchMedia('(prefers-reduced-motion: reduce)')
 let anchor=sc.scrollTop
 nav.style.setProperty('--dock-duration',LOOP.motion.surface+'ms')
 revealPhoneDock=()=>{
  anchor=sc.scrollTop
  d.classList.remove('dockAway')
 }
 motion.addEventListener('change',revealPhoneDock)
 nav.addEventListener('focusin',revealPhoneDock)
 window.addEventListener('keydown',e=>{if(e.key==='Tab')revealPhoneDock()},true)
 sc.addEventListener('scroll',()=>{
  const y=Math.max(0,Math.min(sc.scrollTop,sc.scrollHeight-sc.clientHeight))
  const jump=select('.toTopY')
  if(y>300&&!jump)d.insertAdjacentHTML('beforeend',btn('↑',"Y.up()",'round floatY toTopY','Back to top'))
  if(y<=300&&jump)jump.remove()
  if(form||screenId!==0||trail.length||motion.matches||d.classList.contains('highContrast')||y<=8||nav.matches(':has(:focus-visible)')){
   revealPhoneDock()
   return
  }
  // Accumulate small trackpad deltas. Ignore jitter and rubber-band overscroll.
  if(d.classList.contains('dockAway')){
   anchor=Math.max(anchor,y)
   if(anchor-y>=8)revealPhoneDock()
  }else{
   anchor=Math.min(anchor,y)
   if(y-anchor>=24){anchor=y;d.classList.add('dockAway')}
  }
 },{passive:true})
}
async function start(){
 await boot
 const d=D2();d.insertAdjacentHTML('beforeend','<div id="flows"></div>')
 platform=params.get('os')||(+params.get('size')?'Android':'iOS')
 $('aside').insertAdjacentHTML('beforeend','<select id="os" aria-label="Platform"><option>iOS</option><option>Android</option></select>')
 $('#os').value=platform;$('#os').onchange=e=>{platform=e.target.value;paint()}
 $('#jump').innerHTML=Object.entries(groups).map(([g,a])=>'<optgroup label="'+g+'">'+Object.entries(a).map(([v,t])=>'<option value="'+v+'">'+t+'</option>').join('')+'</optgroup>').join('')
 const scene=params.get('view')||'book';$('#jump').value=scene
 $('#jump').onchange=e=>{location.search=new URLSearchParams({view:e.target.value,size:form,mode:V.system?'system':themes[theme].key,os:platform})}
 catalog=catalogFull;library=changeSource;go=home;details=(n,i)=>detail(i,source==='Kavita'&&i===25&&!has('issues'));read=(n,i)=>openReader(i)
 seeAll=()=>push('shelf',{tab:states[1].finished?'Finished':'In progress'})
 sorting=()=>push('sort');choice=(n,k)=>k?sorting():filterOpen()
 updateActions=drawTools
 select('.paneBtn').onclick=()=>{if(dock)closeTo();toggle6()}
 aux=(n,k)=>k<4?home(k):push(['search','switcher','downloads','options'][k-4])
 searchMode=()=>push('search',{q:term});themePanel=()=>home(3)
 Y.add=()=>push('start',{add:true});rebuildRail();bindJournal()
 const appearance=matchMedia('(prefers-color-scheme: dark)')
 const updateMode=value=>{
   V.system=value==='system'
   const key=V.system?LOOP.system[appearance.matches?'dark':'light']:LOOP.aliases[value]||value
   const index=themes.findIndex(t=>t.key===key)
   nativeTheme(index<0?0:index)
   if(d.classList.contains('highContrast'))revealPhoneDock()
   if(V.system)$('#theme').value='system'
   if(embedded&&window.studyReady)parent.postMessage({type:'loop-mode',mode:V.system?'system':themes[theme].key},'*')
   paint()
 }
 appearance.addEventListener('change',()=>{if(V.system)updateMode('system')})
 V.resolveMode=updateMode
 size=i=>{nativeSize(i);paint()}
 pickTheme=i=>updateMode(themes[i]?.key||i)
 $('#theme').add(new Option('System','system'))
 $('#theme').onchange=e=>pickTheme(e.target.value)
 if(LOOP.papers[params.get('paper')])V.paper=params.get('paper')
 size(dims[+params.get('size')]?+params.get('size'):0)
 pickTheme(params.get('mode')||params.get('theme')||0)
 if(embedded)window.addEventListener('message',e=>{
   if(e.source!==parent||e.data?.type!=='loop-preview')return
   const {mode,paper,still}=e.data
   if(LOOP.papers[paper]){V.paper=paper;if(R()&&isText())RP().paper=paper}
   if(!reduced&&typeof still==='boolean'&&paused!==still)pause()
   if(mode==='system'||themes.some(t=>t.key===mode))updateMode(mode)
   else paint()
 })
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
 mountPhoneDock(d)
 Y.up=()=>select('.scroller').scrollTop=0
 window.addEventListener('keydown',e=>{
 if(e.key==='Escape'){e.stopImmediatePropagation();if(top()?.key==='reader')exitReader();else if(top()?.key==='settings'&&top().tab){top().tab=null;paint()}else if(top()?.key==='shelf'&&top().q){top().q='';paint()}else if(top())pop();else if(term){term='';paint()}else home()}
 if(!e.target.matches('input,textarea')&&top()?.key==='reader'&&['ArrowLeft','ArrowRight'].includes(e.key))turn(e.key==='ArrowRight'?1:-1)
 },true)
 const run=scenes[scene]||(()=>push(scene))
 run();resize();window.studyReady=true
 Y.state=()=>({scene,trail:trail.map(t=>t.key),form,theme,mode:V.system?'system':themes[theme].key})
}
start()
