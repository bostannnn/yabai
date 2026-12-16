const $=q=>document.querySelector(q),all=q=>[...document.querySelectorAll(q)]
const pages=['Overview','Themes','Foundations','Components','Patterns','Screens','Roadmap']
const keys=pages.map(x=>x.toLowerCase()),pal=LOOP.palettes,device=matchMedia('(prefers-color-scheme: dark)'),motion=matchMedia('(prefers-reduced-motion: reduce)')
const names={...routes,...Object.fromEntries(components.filter(c=>c[1].endsWith('Kit')).map(c=>[c[1],c[0]]))}
const androidOnly=id=>work.at(-2).scenes.includes(id)
const titles=Object.keys(groups).map(t=>t.slice(4))
let scene='book',mode='graphite',size=0,still=motion.matches,paper='',section='overview',filter='',area='',part=0,pattern=0
const path=()=> 'screens/Yabai.html?view='+scene+'&mode='+mode+'&size='+size+(paper?'&paper='+paper:'')+(still?'&still=1':'')+(androidOnly(scene)?'&os=Android':'')
const picked=(x,y)=>' aria-pressed="'+(x===y)+'"'
const pad=n=>String(n).padStart(2,'0')
const chip=(label,attr,value,current)=>'<button data-'+attr+'="'+value+'"'+picked(value,current)+'>'+label+'</button>'
const chips=ids=>'<div class="chips">'+ids.split(' ').map(k=>chip(names[k],'scene',k,scene)).join('')+'</div>'
const title=(label,t,sub)=>'<div class="kicker">'+label+'</div><h1>'+t+'</h1><p class="lede">'+sub+'</p>'
const row=(k,detail='')=>'<button class="row" data-scene="'+k+'"'+picked(k,scene)+'><span class="index">'+(k.endsWith('Kit')?'Aa':pad(Object.keys(routes).indexOf(k)+1))+'</span><span><b>'+names[k]+'</b>'+(detail?'<small>'+detail+'</small>':'')+'</span><span>↗</span></button>'
function overview(){
 const lineup=[['book',5,'Book details','Start with the title, then follow its actions.'],['library',3,'Parallel','Explore the shelves and filter a library.'],['journal',9,'Aurora','Read a year through its books and sessions.'],['text',20,'Reading','Set type and paper against the open chapter.'],['manual',1,'Lists','Build a queue or describe a rule.'],['downloads',17,'Downloads','Stop a transfer, retry or read offline.'],['start',12,'Sources','Connect a library or open a local file.']]
 return title('Yabai design system　 /　 1.0','Loop<em>.</em>','A reading room that starts with the book. Explore the controls, the page and the journeys between them.')+
 '<div class="links"><a class="cta" href="#themes">Explore themes ↗</a><a href="#roadmap">Implementation plan ↗</a></div>'+
 '<h2>Seven starting points</h2>'+lineup.map(([k,i,t,sub])=>'<button class="row journey" data-scene="'+k+'"'+picked(k,scene)+'><img src="screens/base/covers/'+i+'.jpg" alt=""><span><b>'+t+'</b><small>'+sub+'</small></span><span>↗</span></button>').join('')+
 '<div class="links"><a href="#screens">All 192 scenes ↗</a><a href="README.md">Source guide ↗</a><a href="checks/README.md">Checks ↗</a></div>'
}
function themes(){
 const t=pal.find(t=>t.key===(mode==='system'?LOOP.system[device.matches?'dark':'light']:mode))
 const samples=pal.map(x=>'<button class="palette" data-mode="'+x.key+'" style="--paper:'+x.background+';--ink:'+x.action+'"'+picked(x.key,mode)+'><strong>Aa<i></i></strong>'+x.name+'</button>').join('')
 const colors=[['background','Canvas'],['onBackground','Text'],['muted','Secondary text'],['raised','Raised surface'],['primary','Library accent'],['action','Action'],['onAction','On action'],['positive','Success'],['alert','Attention'],['danger','Destructive']]
 return title('11 palettes　 /　 System　 /　 5 papers','Ink <em>&amp; paper</em>','Change the app around the book. Keep the reader’s chosen page intact.')+
 chips('book library journal text downloads themes')+
 '<button class="row" data-mode="system"'+picked(mode,'system')+'><span><b>Follow device appearance</b><small>Browser preview uses '+(device.matches?'Graphite':'Paper')+'. Android dynamic colour requires a device.</small></span><b>'+(mode==='system'?'On ✓':'Off')+'</b></button>'+
 '<div class="palettes">'+samples+'</div><h2>Reading paper</h2><p>Choose a paper to open a live chapter. Change the app theme above to compare the controls against it.</p><div class="paper">'+Object.entries(LOOP.papers).map(([v,c])=>'<button data-paper="'+v+'"'+picked(paper,v)+'><span style="background:'+c[0]+';color:'+c[1]+'">Aa</span>'+v+'</button>').join('')+'</div>'+
 '<h2>'+t.name+' roles</h2><p class="hint">Contrast is measured against the canvas. On action uses the action fill.</p>'+colors.map(([k,v])=>'<div class="swatch"><i style="background:'+t[k]+'"></i><span>'+v+'</span><code>'+t[k].toUpperCase()+'</code><small>'+(t.contrast[k]?t.contrast[k].toFixed(2)+'∶1':'')+'</small></div>').join('')+
 '<div class="links"><a href="foundations/THEMES.md">Native mapping ↗</a><a href="checks/contrast.csv">Contrast results ↗</a></div>'
}
function foundations(){
 const samples={display:'Glass Meridian',heading:'Continue reading',section:'In progress',body:'Keep the next three books downloaded',caption:'Chapter 3 · 225 pages read'}
 return title('Foundations','Type <em>&amp; rhythm</em>','Crimson Pro gives a book its voice. Manrope carries controls, labels and numbers.')+
 Object.entries(LOOP.type).map(([k,[a,b,w]])=>'<div class="spec"><small>'+k+'　/　'+a+(b!==a?' → '+b:'')+' px　/　'+w+'</small><div style="font:'+w+' '+(size?b:a)+'px/1.12 '+(k==='display'?'Crimson':'Manrope')+';letter-spacing:-.04em">'+samples[k]+'</div></div>').join('')+
 '<h2>Space</h2><div class="inline">'+LOOP.spacing.map(v=>'<span class="space"><i style="width:'+v+'px"></i>'+v+'</span>').join('')+'</div><p class="hint">Preferred intervals in logical units. Allow optical adjustments for covers, touch targets and text baselines.</p>'+
 '<h2>Shape and touch</h2>'+Object.entries(LOOP.dimensions).map(([k,v],i)=>'<div class="history"><span>'+['Minimum row height','Primary action height','Phone sheet radius','Detail panel maximum','Jacket radius','Pill radius'][i]+'</span><b>'+v+'</b></div>').join('')+
 '<h2>Adaptive layouts</h2><p>Phone sheets grow upward. Portrait keeps shelves below the current book. Landscape holds that book beside an independently scrolling grid.</p>'+chips('library filters book settings')+
 '<h2>Motion</h2><p>Sheets settle in '+LOOP.motion.surface+' ms. Choice marks move in '+LOOP.motion.choice+' ms and switches in '+LOOP.motion.toggle+' ms. Ambient motion belongs to the reading cover and Aurora. Pause from the preview toolbar or use reduced motion on your device.</p>'+chips('journal library choicesKit text')+
 '<div class="links"><a href="foundations/tokens.json">Edit token source ↗</a><a href="#components">Try components →</a></div>'
}
function catalog(isPattern){
 const items=isPattern?patterns:components,idx=isPattern?pattern:part
 const [name,id,note,examples,source]=items[idx]
 return (isPattern?title('Patterns','Connected <em>flows</em>','Trace a decision across screens and back to the book.'):title('Components','Working <em>parts</em>','Try the same controls used in the screens. Switch the theme or layout while keeping your place.'))+
 '<div class="chips">'+items.map(([t],i)=>chip(t,'entry',i,idx)).join('')+'</div>'+
 '<div class="panel"><h2>'+name+'</h2><p>'+note+'</p>'+(source?'<code>'+source+'</code>':'')+'</div><div class="kicker">Try it in context</div>'+[id,...examples.split(' ')].map(k=>row(k)).join('')
}
function results(){
 const q=filter.trim().toLowerCase()
 const items=Object.entries(groups).map(([group,records],i)=>{
   const matches=Object.entries(records).filter(([k,v])=>(!area||area===titles[i])&&(group+' '+k+' '+v).toLowerCase().includes(q))
   return matches.length?'<h2>'+titles[i]+' <small>'+matches.length+' scenes</small></h2>'+matches.map(([k])=>row(k,'Step '+work.find(w=>w.scenes.includes(k)).id+(androidOnly(k)?' · Android':'')+(k==='quick'?' · iOS menu':''))).join(''):''
 }).join('')
 $('#matches').innerHTML=items||'<p>No matching scenes. Try “book” or “source”.</p>'
}
function screens(){
 return title('Seven groups','192 <em>scenes</em>','Each entry opens a fresh example. Follow the controls in the preview to continue the flow.')+
 '<div class="find"><input id="query" type="search" aria-label="Find a scene" placeholder="Find a screen or state"><select id="group" aria-label="Group"><option value="">All groups</option>'+titles.map(t=>'<option>'+t+'</option>').join('')+'</select></div><div id="matches"></div>'
}
function roadmap(){
 return title('9 phases　 /　 33 steps','Build <em>order</em>','Start with shared roles, then ship one complete book flow on both platforms. Each step has its own acceptance check.')+
 '<div class="links"><a class="cta" href="implementation/ROADMAP.md">Full roadmap ↗</a><a href="implementation/coverage.csv">Scene ledger ↗</a></div>'+
 phases.map((name,i)=>'<h2>'+pad(i)+'　'+name+'</h2>'+work.filter(w=>w.phase===i).map(w=>'<details '+(w.id==='1.1'?'open':'')+'><summary><span class="index">'+w.id+'</span><b>'+w.name+'</b><small>'+(w.scenes.length||'')+'</small></summary><p>'+w.check+'</p><small>Android · '+w.android+'<br>iOS · '+w.ios+'<br>Depends on '+w.depends+'</small>'+(w.scenes.length?chips(w.scenes.join(' ')):'')+'</details>').join('')).join('')
}
const renderers={overview,themes,foundations,components:()=>catalog(false),patterns:()=>catalog(true),screens,roadmap}
function paint(){
 $('#content').innerHTML=renderers[section]()+'<button class="jump" data-jump>Preview ↓</button>'
 if(section==='screens'){
  $('#group').value=area;$('#group').onchange=e=>{area=e.target.value;results()}
  $('#query').value=filter;$('#query').oninput=e=>{filter=e.target.value;results()};results()
 }
}
function resize(){
 const box=$('.stage'),[w,h]=LOOP.frames[size],s=Math.min(box.clientWidth/w,box.clientHeight/h,1.12)
 const frame=$('.frame')
 frame.style.cssText='width:'+w*s+'px;height:'+h*s+'px;border-radius:'+(size?26:46)*s+'px'
}
function preview(reload=true){
 document.body.classList.toggle('wide',size===2)
 $('#theme').value=mode;$('#size').selectedIndex=size
 $('#active').textContent=names[scene];$('#dims').textContent=LOOP.frames[size].join(' × ')
 $('#open').href=path()
 $('#still').disabled=motion.matches
 $('#still').textContent=still?'▶':'Ⅱ'
 $('#still').title=motion.matches?'Reduced motion':still?'Play motion':'Pause motion'
 $('#still').setAttribute('aria-label',$('#still').title)
 resize()
 if(reload)$('#demo').src=path()+'&embed=1'
 else $('#demo').contentWindow.postMessage({type:'loop-preview',mode,still,paper},'*')
 all('[data-scene]').forEach(x=>x.setAttribute('aria-pressed',x.dataset.scene===scene))
}
function jump(){if(matchMedia('(max-width:920px)').matches)$('aside').scrollIntoView({block:'start'})}
window.addEventListener('message',e=>{
 if(e.source!==$('#demo').contentWindow||e.data?.type!=='loop-mode')return
 const next=e.data.mode
 if((next!=='system'&&!pal.some(t=>t.key===next))||mode===next)return
 mode=next;$('#theme').value=mode;$('#open').href=path()
 if(section==='themes')paint()
})
function route(){
 const [slug,k]=location.hash.slice(1).split('/')
 section=keys.includes(slug)?slug:'overview'
 scene=Object.hasOwn(names,k)?k:({patterns:patterns[pattern][1],components:components[part][1],screens:'book',foundations:'book',roadmap:'book',overview:'book'})[section]||scene
 all('nav a').forEach(x=>x.hash==='#'+section?x.setAttribute('aria-current','page'):x.removeAttribute('aria-current'))
 paint();preview();window.scrollTo(0,0)
}
$('nav').innerHTML=pages.map((t,i)=>'<a href="#'+keys[i]+'">'+t+'</a>').join('')
$('#theme').innerHTML=pal.map(x=>'<option value="'+x.key+'">'+x.name+'</option>').join('')+'<option value="system">System</option>'
function setTheme(next){mode=next;if(section==='themes')paint();preview(false)}
$('#theme').onchange=e=>setTheme(e.target.value)
$('#size').onchange=e=>{size=e.target.selectedIndex;if(section==='foundations')paint();preview()}
$('#still').onclick=()=>{still=!still;preview(false)}
$('#reset').onclick=()=>preview()
$('#content').onclick=e=>{
 const b=e.target.closest('button');if(!b)return
 const d=b.dataset
 if('jump' in d){if($('aside').getBoundingClientRect().top<innerHeight*.45)window.scrollTo(0,0);else jump();return}
 if(d.mode){setTheme(d.mode);jump();return}
 if(d.paper){paper=d.paper;const reload=scene!=='text';scene='text';paint();preview(reload);jump();return}
 if(d.entry!==undefined){
  if(section==='patterns'){pattern=+d.entry;scene=patterns[pattern][1]}
  else{part=+d.entry;scene=components[part][1]}
  paint()
 }else if(d.scene)scene=d.scene
 else return
 preview();jump()
}
motion.onchange=()=>{still=motion.matches;preview(false)}
device.onchange=()=>{if(section==='themes')paint()}
window.addEventListener('scroll',()=>{const el=$('.jump');if(el)el.textContent=$('aside').getBoundingClientRect().top<innerHeight*.45?'Back to top ↑':'Preview ↓'},{passive:true})
new ResizeObserver(resize).observe($('.stage'))
window.addEventListener('hashchange',route)
route()
