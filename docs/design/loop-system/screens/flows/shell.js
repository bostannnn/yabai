const views={}, scenes={}, trail=[], V={}, nativeSize=size, nativeTheme=pickTheme, nativeGo=go, nativeJournal=renderJournal
let platform='iOS',offline=false, selected=[], readyBooks=new Set([3,6,13,20]), job={}, localIds=[7,12,24,36], sources=['Grimmory','Kavita','Local'], connected=['Grimmory','Local']
const esc=x=>String(x??'').replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;')
const top=()=>trail.at(-1), has=k=>trail.some(x=>x.key===k), find=k=>trail.findLast(x=>x.key===k)
let handlers=[], delayID, toastAction
function hook(fn,e='click'){return 'on'+e+'="Y.run('+(handlers.push(fn)-1)+',event,this)"'}
window.Y={run:(n,e,el)=>{if(!el.isConnected)return;e.stopPropagation();handlers[n]?.(el,e)},undo:()=>toastAction?.()}
const act=(t,fn,c='',a='')=>`<button class="${c}" ${fn?hook(fn):'disabled'} ${a?'aria-label="'+esc(a)+'"':''}>${t}</button>`
const icon=(i,fn,label,c='')=>act(I(i,21),fn,'round '+c,label)
const primary=(t,fn)=>act('<span>'+t+'</span>'+I(t==='Done'||t.startsWith('Save')?'check':'next',19),fn,'primary')
const hint=t=>'<p class="hint">'+t+'</p>'
const band=(t,right='')=>'<div class="band"><h3>'+t+'</h3>'+right+'</div>'
const heading=(t,r='')=>'<div class="heading"><h1>'+t+'</h1>'+r+'</div>'
const over=t=>'<div class="eyebrow">'+t+'</div>'
const bar=v=>'<div class="meter"><span style="width:'+v+'%"></span></div>'
const cover=(i,c='')=>'<span class="jacket '+c+'">'+art(i)+'</span>'
const row=(t,fn,sub='',end=I('right',17),lead='',c='')=>act(lead+'<span class="grow">'+t+(sub?'<small>'+sub+'</small>':'')+'</span>'+end,fn,'lineRow '+c)
const check=(t,on,fn,sub='',lead='')=>pressed(row(t,fn,sub,'<span class="tick">'+I('check',16)+'</span>',lead,'choiceY'),!!on)
const toggle=(t,obj,k,sub='',change)=>pressed(row(t,()=>{obj[k]=!obj[k];change?.();paint()},sub,'<span class="sw">'+I('check',13)+'</span>','','switchY'),!!obj[k])
const item=(i,fn=()=>detail(i),sub=B(i).author,end=I('right',17))=>row(B(i).title,fn,sub,end,cover(i))
const seg=(options,val,fn,label='View')=>'<div class="segments" role="group" aria-label="'+esc(label)+'">'+options.map(x=>pressed(act(x,()=>fn(x),x===val?'chosen':''),x===val)).join('')+'</div>'
const chooseSetting=(o,k,t,values,change)=>settingControl(t,values,o[k]??values[0],x=>{o[k]=x;change?.(x);paint()})
const field=(label,o,k,ph='',type='text',live=false)=>'<label class="field '+(type==='search'?'findY':'')+'">'+(type==='search'?I('search',19):'<span>'+label+'</span>')+'<input aria-label="'+esc(label)+'" autocomplete="off"  type="'+type+'" placeholder="'+esc(ph)+'" value="'+esc(o[k])+'" '+hook(el=>{o[k]=el.value;if(live)paint()},'input')+'></label>'
const area=(t,o,k,ph)=>'<label class="field">'+t+'<textarea rows="4" placeholder="'+esc(ph)+'" '+hook(el=>o[k]=el.value,'input')+'>'+esc(o[k])+'</textarea></label>'
const tools=(...s)=>'<div class="inrow">'+s.join('')+'</div>'
const split=(a,b)=>'<div class="splitFlow"><div>'+a+'</div><div>'+b+'</div></div>'
const empty=(title,text,cta='',fn)=>'<div class="void"><h2>'+title+'</h2>'+hint(text)+(cta?primary(cta,fn):'')+'</div>'
function grid(ids,fn=detail,caption=i=>status(i),chosen=null,cols=0){
 return '<div class="covers" style="--num:'+(cols||[2,4,6][form])+'">'+ids.map(i=>{
 const selecting=chosen&&['list','add','select'].includes(top()?.key)&&['selected','ids'].some(key=>chosen===top()[key])
 const mark=selecting?'<span class="picked">'+I('check',19)+'</span>':''
 const card=act(cover(i)+mark+'<b>'+B(i).title+'</b><small>'+caption(i)+'</small>',()=>fn(i),'coverBtn')
 return selecting?pressed(card,chosen.includes(i)):card
 }).join('')+'</div>'
}
function pageView(t,content,actions='',footer='',cls=''){
 return '<div class="flow stage '+cls+'"><div class="paperFlow">'+(t?tools(icon('left',pop,'Back'),'<strong class="grow">'+t+'</strong>',actions):'')+'<div class="roll">'+content+'</div>'+(footer?'<div class="commit">'+footer+'</div>':'')+'</div></div>'
}
function sheet(t,content,footer='',cls='',close=pop,done=false){
 const header=tools((trail.length>1&&!done?icon('left',pop,'Back'):'')+'<strong class="grow">'+t+'</strong>',done?act('Done'+I('check',17),close,'linkY','Done'):icon('close',close,'Close'))
 return '<div class="flow scrimY '+cls+'" '+hook((el,e)=>{if(el===e.target)close()})+'><div role="dialog" aria-modal="true" aria-label="'+esc(t.split('<')[0])+'" class="paperFlow">'+header+'<div class="roll">'+content+'</div>'+(footer?'<div class="commit">'+footer+'</div>':'')+'</div></div>'
}
function ask(t,text,cta,fn){push('confirm',{t,text,cta,fn})}
views.confirm=o=>sheet(o.t,hint(o.text)+act('Cancel',pop,'minor'),primary(o.cta,()=>{trail.pop();o.fn()}),'dialog')
function toast(t,label='',fn){
 select('.toastY')?.remove()
 toastAction=()=>{select('.toastY')?.remove();fn?.()}
 D2().insertAdjacentHTML('beforeend','<div role="status" class="toastY">'+esc(t)+(label?'<button onclick="Y.undo()">'+label+'</button>':'')+'</div>')
 const el=select('.toastY');setTimeout(()=>el.remove(),5500)
}
function push(key,arg={}){trail.push({key,...arg});paint()}
function replace(key,arg={}){trail.pop();push(key,arg)}
function pop(){trail.pop();paint()}
function closeTo(key){while(trail.length&&top().key!==key)trail.pop();paint()}
function home(k=0){
 trail.length=0;dock=false;searchOpen=false;nativeGo(k===2?2:0)
 if(k===1)push('lists')
 else if(k===3)push('settings')
 else paint()
}
function later(ms,fn){const view=top();clearTimeout(delayID);delayID=setTimeout(()=>{if(top()===view)fn()},ms)}
function paint(){
 const d=D2(),el=select('#flows');if(!el)return
 const previous=measureControls(d)
 const active=document.activeElement,inputs=$$('input,textarea,select',el),focus=inputs.indexOf(active),pos=active?.selectionStart
 const dockFocus=active===select('.dock input');const same=el.last===top();el.last=top()
 for(const node of $$('#flows>.flow',d)){if(node.state){node.state.y=$('.roll',node)?.scrollTop;node.state.sy=$('.leaf,.settingLeaf',node)?.scrollTop}}
 handlers=[];rebuildRail()
 const filtering=!!form&&has('filters')&&trail[0].key==='filters'
 dock=filtering
 catalog(2)
 const markup=trail.map((o,i)=>filtering&&i===0?'':views[o.key](o))
 el.innerHTML=markup.join('')
 const panels=[...el.children],sequence=trail.slice(filtering?1:0)
 panels.forEach((p,i)=>{p.state=sequence[i];p.dataset.view=p.state.key;p.inert=i<panels.length-1;p.setAttribute('aria-hidden',p.inert)
 const r=$('.roll',p);if(r)r.scrollTop=p.state.y||0
 const leaf=$('.leaf,.settingLeaf',p);if(leaf)leaf.scrollTop=p.state.sy||0})
 const modal=!!el.querySelector('.scrimY:not(:has(~.stage)),.immersive,.fullscreen:not(:has(~.stage))'),stage=!!el.querySelector('.stage')
 for(const e of $$('.scroller,.mast,.journal,.dock,nav,.railnav',d)){e.inert=modal||stage&&!e.matches('nav,.railnav');e.setAttribute('aria-hidden',e.inert)}
 d.classList.toggle('covered',stage||modal)
 if(form||screenId!==0||stage||modal)revealPhoneDock()
 const tab=has('lists')?1:has('settings')?3:screenId
 $$('nav button',d).forEach((el,k)=>tab===k?el.setAttribute('aria-current','page'):el.removeAttribute('aria-current'))
 $$('.railnav button',d).forEach(b=>b.textContent===([source,'Lists','Journal','Settings'][tab])?b.setAttribute('aria-current','page'):b.removeAttribute('aria-current'))
 if(dockFocus&&filtering){let a=select('.dock input');a.focus({preventScroll:true});a.setSelectionRange(pos,pos)}
 else if(same&&focus>=0){let a=$$('input,textarea,select',el)[focus];a?.focus({preventScroll:true});if(a&&pos!=null&&a.setSelectionRange)try{a.setSelectionRange(pos,pos)}catch{}}
 else if(!same&&panels.length){const p=panels.at(-1);anim($('.paperFlow',p)||p,[{opacity:.55,translate:form?'12px 0':'0 12px'},{opacity:1,translate:'none'}],LOOP.motion.surface)
 p.tabIndex=-1;p.focus({preventScroll:true})}
 if(has('reader')){
  mountReader()
  const tool=select('.readerTool:last-child>.paperFlow')
  if(tool&&!form)select('.leaf')?.style.setProperty('--drawer',tool.offsetHeight+'px')
 }
 styleControls(d,same?previous:null)
 d.classList.toggle('printedY',fade.shape==='As printed')
 const downloads=select('.mast [aria-label="Downloads"]')
 if(downloads)downloads.dataset.queue=Object.keys(job).some(busy)?'busy':Object.values(job).includes('Failed')?'failed':''
 if(form&&has('filters')&&!filtering)select('.dock').classList.remove('flow')
}
function rebuildRail(){
 select('.railnav').innerHTML=sources.filter(x=>connected.includes(x)).map(x=>btn(I(x==='Local'?'localY':'stacksY',25)+'<span>'+x+'</span>',"library('"+x+"')")).join('')+
 [['plus','Add','Y.add()'],['listsY','Lists','aux(2,1)'],['logY','Journal','aux(2,2)'],['gear','Settings','aux(2,3)']].map(([i,t,f])=>btn(I(i)+'<span>'+t+'</span>',f)).join('')
}
const browseMemory={}
function changeSource(s){
 browseMemory[source]={term,picks,focused,sort:states[1].sort,scroll:select('.scroller').scrollTop}
 source=s;term='';picks={};focused=false;libState='';states[1].sort=0
 select('.mast .pill').innerHTML=I(s==='Local'?'folder':'cloud',19)+s+I('down',14);updatePane6()
 const mem=browseMemory[s]
 if(mem){term=mem.term;picks=mem.picks;focused=mem.focused;states[1].sort=mem.sort}
 if(!connected.includes(s))libState='disconnected'
 home();select('.scroller').scrollTop=mem?.scroll||0
}
function move(a,i,n){const [x]=a.splice(i,1);a.splice(n,0,x);paint()}
function reorder(a,content){return a.map((v,i)=>'<div class="sortLine" draggable="true" '+hook((el,e)=>e.dataTransfer.setData('text/plain',i),'dragstart')+' ondragover="event.preventDefault()" '+hook((el,e)=>{e.preventDefault();let k=Number(e.dataTransfer.getData('text/plain'));if(a[k]!=null)move(a,k,i)},'drop')+'>'+content(v,i)+icon('prev',i?()=>move(a,i,i-1):null,'Move up','rotate')+icon('next',i<a.length-1?()=>move(a,i,i+1):null,'Move down','rotate')+'</div>').join('')}
function flip(a,x){a.includes(x)?a.splice(a.indexOf(x),1):a.push(x);paint()}
