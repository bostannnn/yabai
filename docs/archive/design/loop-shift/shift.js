// This is installed inside Loop's flow closure. All actions route to existing screens.
function installShift(){
 const d=D2(),hero=select('.hero'),sc=select('.scroller')
 const controls=$('#review')
 const glyph=`<svg class="shiftGlyph" aria-hidden="true" viewBox="0 0 34 29" width="31" height="27" fill="currentColor"><path d="M0 1h7l7 12-3.5 6zM10 1h7l2 3.5-3.5 6zM25 1h8L17 28H9z"/></svg>`
 const originalHome=$('nav button svg',d).outerHTML
 const newHome=`<svg width="24" height="24" aria-hidden="true" viewBox="0 0 24 24" fill="currentColor"><path d="M2 3h4v18H2zM9 3h3v18H9zM14 4l4-1 5 17-4 1z"/></svg>`
 const panel=document.createElement('section')
 panel.className='newRead'
 panel.setAttribute('aria-label','Continue reading')
 hero.append(panel)
 const huePalette={20:'#ff592d',5:'#965cff',3:'#00aa77',4:'#e04334',9:'#4899ea',17:'#f58118',23:'#6e73ed',30:'#f35242'}
 const swatch=i=>huePalette[i]||B(i).colours.accent
 const enabled=()=>d.classList.contains('shift')
 const valid=()=>!trail.length&&screenId===0&&!focused&&!d.classList.contains('shelvesOff')
 const queue=()=>[...new Set([...samples,...reading])].filter(i=>reading.includes(i)&&pool().includes(i))
 function setLook(name){
  const on=name==='shift'
  d.classList.toggle('shift',on)
  $$('[data-look]',controls).forEach(e=>e.setAttribute('aria-pressed',e.dataset.look===name))
  $('nav button svg',d).outerHTML=on?newHome:originalHome
  if(on)refreshHero()
  fit(2)
 }
 function fitTitle(){
  const title=$('.newTitle',panel)
  if(!title||!title.clientWidth)return
  title.style.removeProperty('font-size')
  let size=parseFloat(getComputedStyle(title).fontSize)
  // Measure line boxes. Glyphs can paint below the last baseline at tight leading.
  title.style.maxHeight='none'
  const limit=form?113:111
  while(size>20&&(title.scrollWidth>title.clientWidth+2||title.offsetHeight>limit))title.style.fontSize=--size+'px'
 }
 function refreshHero(){
  const id=current,b=B(id),q=queue(),n=q.indexOf(id)
  const rest=minutes[id]&&minutes[id]!=='Time estimate unavailable'?minutes[id]+' left':(b.pages-page(id))+' pages left'
  const accent=swatch(id)
  d.style.setProperty('--shift-hue',accent)
  d.style.setProperty('--shift-cloth',b.colours.cloth)
  const pctLabel=String(pct(id))
  const counter=q.length>1?`<div class="newIndex">
   <button aria-label="Previous book" data-step="-1">${I('left',16)}</button>
   <span>${num(n+1)}<i>/</i>${num(q.length)}</span>
   <button aria-label="Next book" data-step="1">${I('right',16)}</button>
   </div>`:''
  panel.innerHTML=`<div class="newPair">
   <button class="newBook" aria-label="${esc(b.title)} details">${art(id)}</button>
   <div class="newType">
    ${counter}
    <button class="newInfo" aria-label="About ${esc(b.title)}"><span class="newTitle">${esc(b.title)}</span><span class="newAuthor">${esc(b.author)}</span></button>
    <button class="newResume" aria-label="Continue reading ${esc(b.title)}">Continue ${I('next',20)}</button>
   </div>
  </div>
  <div class="newMeasure">
   <span class="newCount">${pctLabel}<small>%</small></span>
   <div class="newScale">
    <div class="ruler" role="progressbar" aria-label="Reading progress" aria-valuenow="${pct(id)}" aria-valuemin="0" aria-valuemax="100" style="--pct:${pct(id)}%"><i></i></div>
    <div class="newNumbers"><span>Page ${page(id)} of ${b.pages}</span><span>${rest}</span></div>
   </div>
  </div>`
  $('.newBook',panel).onclick=$('.newInfo',panel).onclick=()=>detail(id)
  $('.newResume',panel).onclick=()=>openReader(id)
  $$('[data-step]',panel).forEach(e=>e.onclick=()=>cycle(+e.dataset.step))
  fitTitle()
 }
 let sequencing=0
 async function cycle(delta){
  if(!valid())return
  const q=queue()
  if(q.length<2)return
  const seq=++sequencing
  const next=q[(q.indexOf(current)+delta+q.length)%q.length]
  await selectBook(next,false,true)
  if(seq!==sequencing)return
  refreshHero()
  if(!enabled())return
  if(!paused){
   const options={duration:390,easing:'cubic-bezier(.15,.83,.3,1)'}
   $('.newBook',panel).animate([{opacity:.16,translate:delta*28+'px 0',scale:.94},{opacity:1,translate:'0px 0',scale:1}],options)
   $('.newInfo',panel).animate([{opacity:.05,translate:delta*13+'px 0'},{opacity:1,translate:'0px 0'}],options)
   $('.ruler i',panel).animate([{scale:'0 1'},{scale:'1 1'}],options)
  }
  $('button[data-step="'+delta+'"]',panel)?.focus({preventScroll:true})
 }
 // Loop rebuilds its card when reading position, status or book changes.
 const observer=new MutationObserver(refreshHero)
 observer.observe(select('.feature'),{childList:true})
 select('.mast .pill').insertAdjacentHTML('afterbegin',glyph)
 const mark=()=>{
  const pill=select('.mast .pill')
  if(!$('.shiftGlyph',pill))pill.insertAdjacentHTML('afterbegin',glyph)
 }
 new MutationObserver(mark).observe(select('.mast .pill'),{childList:true})
 select('.sideTitle').insertAdjacentHTML('afterbegin',glyph)
 const densityBySize={0:1,2:3}
 function refreshControls(){
  $$('[data-size]',controls).forEach(el=>el.setAttribute('aria-pressed',+el.dataset.size===form))
 }
 function deviceTo(v){
  if(v===form)return
  densityBySize[form]=zoom
  platform=v===2?'Android':'iOS'
  $('#os').value=platform
  zoom=densityBySize[v]
  size(v)
  updatePane6()
  refreshHero()
  refreshControls()
 }
 controls.onclick=e=>{
  const el=e.target.closest('button')
  if(!el)return
  if(el.dataset.look)setLook(el.dataset.look)
  if(el.dataset.size)deviceTo(+el.dataset.size)
  if(el.id==='restart'){
   const url=new URL(location.href)
   url.search=new URLSearchParams({size:form,look:enabled()?'shift':'original'})
   location.href=url.href
  }
 }
 window.addEventListener('keydown',e=>{
  if(e.target.matches('input,textarea,select')||e.metaKey||e.altKey||e.ctrlKey||!valid())return
  if(e.key==='ArrowRight'||e.key==='ArrowLeft'){e.preventDefault();cycle(e.key==='ArrowRight'?1:-1)}
  if(e.key.toLowerCase()==='v'&&!e.repeat)setLook(enabled()?'original':'shift')
 })
 let dragStart,swiped=false
 hero.addEventListener('pointerdown',e=>{
  if(!enabled()||e.button!==0||!valid())return
  swiped=false
  dragStart={x:e.clientX,y:e.clientY,id:e.pointerId}
 })
 window.addEventListener('pointermove',e=>{
  if(!dragStart||dragStart.id!==e.pointerId)return
  const dx=e.clientX-dragStart.x,dy=e.clientY-dragStart.y
  if(Math.abs(dx)>9&&Math.abs(dx)>Math.abs(dy)*1.3){
   swiped=true
   if(!paused)$('.newPair',panel).style.translate= Math.max(-35,Math.min(35,dx*.32))+'px 0'
  }
 })
 function end(e){
  if(!dragStart||dragStart.id!==e.pointerId)return
  const dx=e.clientX-dragStart.x,dy=e.clientY-dragStart.y
  dragStart=null
  $('.newPair',panel).style.translate=''
  if(e.type==='pointerup'&&Math.abs(dx)>26&&Math.abs(dx)>Math.abs(dy)*1.3){swiped=true;cycle(dx<0?1:-1)}
  setTimeout(()=>{swiped=false},100)
 }
 window.addEventListener('pointerup',end)
 window.addEventListener('pointercancel',end)
 hero.addEventListener('click',e=>{if(swiped){e.stopImmediatePropagation();e.preventDefault()}},true)
 hero.addEventListener('dragstart',e=>{if(enabled())e.preventDefault()})
 sc.addEventListener('scroll',()=>d.classList.toggle('pastTop',sc.scrollTop>6),{passive:true})
 setLook(params.get('look')==='original'?'original':'shift')
 refreshControls()
 document.fonts.ready.then(fitTitle)
}
