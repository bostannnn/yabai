// The book, its metadata and the actions beside it share one set of marks.
Object.assign(icons,{
 emptyRing:'M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0',
 finish:'M21 12a9 9 0 1 1-9-9q2 0 3.5.7M8 11l4 4 9-10',
 saved:'M5 4v16h14M5 4h14v16M9 10l2 2 4-4M5 16h14',
 addlist:'M4 5h16M4 11h10M4 17h6M18 14v8m-4-4h8',
 diagonal:'M6 18 18 6M7 6h11v11',
 palette:'M12 3a9 9 0 1 0 0 18c4 0-1-6 4-6h2c6 0 4-12-6-12M7 12h.2M10 8h.2M15 8h.2',
 translateY:'M3 6h12M9 3v3m3 0c-1 6-4 9-9 12M6 10l5 5M13 21l4.5-11L22 21m-7-4h5',
 tagY:'M3 4v8l9 9 9-9-9-9H4ZM8 8h.2',
 pencil:'M4 16 17 3l4 4L8 20l-5 1ZM14 6l4 4',
 shelfY:'M4 4v16M8 4v16M13 5l4-1 4 15-4 1Z',
 pageY:'M6 3h8l5 5v13H5V3Zm8 0v6h5M9 13h6m-6 4h4',
 singleY:'M5 3h14v18H5Z', spreadY:'M2 5h20v14H2ZM12 5v14',
 scrollY:'M6 1v6h12V1M6 23v-6h12v6M6 12h12',
 autoY:'M3 9V4h5M16 4h5v5M3 15v5h5m8 0h5v-5M9 15l3-7 3 7m-5-2h4',
 alignY:'M3 5h18M3 10h14M3 15h18M3 20h10',
 justifyY:'M3 5h18M3 10h18M3 15h18M3 20h18',
 slideY:'M2 5h8v14H2M22 5h-8v14h8',curlY:'M4 3h16v11l-7 7H4ZM13 21v-7h7'
})
function pressed(html,on){return html.replace('<button ','<button aria-pressed="'+Boolean(on)+'" ')}
function actionKey(iconName,label,fn){
 return act('<span>'+I(iconName,23)+'</span>'+label,fn,'itemAction')
}
function themeFan(t){
 return '<span class="sampleDot" style="--swatch:'+t.primary+';--stock:'+t.background+'" aria-hidden="true"></span>'
}
function themeOption(t,i){
 const on=theme===i&&!V.system
 const contents='<span class="themeProof" style="--preview:'+t.background+';--edge:'+t.primary+'"><b>Aa</b>'+themeFan(t)+'</span>'
 return pressed(act(contents+'<span class="themeLabel">'+t.name+(on?I('check',15):'')+'</span>',()=>{V.system=false;pickTheme(i)},on?'selected':'',t.name),on)
}
function densityScale(){
 const options=sizes5.map((size,i)=>pressed(act('<span style="--w:'+(14+i*5)+'px">'+art(current)+'</span>'+size,()=>{zoom=i;paint()},'',size),zoom===i)).join('')
 return '<div class="densityScale" role="group" aria-label="Cover size">'+options+'</div>'
}
function settingControl(t,values,val,selectValue){
 const glyphs={'Left to right':'next','Right to left':'prev',Scroll:'scrollY',Paged:'singleY',Page:'singleY',Single:'singleY',Spread:'spreadY',Slide:'slideY',Curl:'curlY',Auto:'autoY',Left:'alignY',Justify:'justifyY'}
 const graphic=values.every(x=>glyphs[x])
 const contents=values.map(x=>pressed(act((graphic?I(glyphs[x],19):'')+esc(x),()=>selectValue(x)),x===val)).join('')
 return '<div class="settingChoice '+(graphic?'graphic':'')+'">'+band(t)+'<div class="optionLine" role="group" aria-label="'+esc(t)+'">'+contents+'</div></div>'
}
function rangePaint(input){
 const fill=100*(+input.value-Number(input.min))/(Number(input.max)-Number(input.min))
 input.style.setProperty('--extent',fill+'%')
}
// Preserve native range dragging until release. Redrawing the sheet on each pointer
// movement would detach the control halfway through a drag.
document.addEventListener('input',e=>{
 const el=e.target
 if(!el.matches('.flow input[type=range]'))return
 rangePaint(el)
 const title=el.previousElementSibling
 if(title?.matches('.band')&&title.lastChild.nodeType===3)title.lastChild.data=el.value
 if(el.matches('.dockY input')){
   el.previousElementSibling.textContent=el.value*10+'%'
   el.nextElementSibling.textContent=el.value+' / 10'
 }
},true)
function measureControls(d){
 const controls=$$('.flow .segments,.flow .optionLine,.flow .switchY,.flow .densityScale',d)
 const values=controls.map(group=>{
   const focus=$('[aria-pressed=true]',group)||$('.sw',group)
   return {id:group.textContent,offset:focus?.offsetLeft,width:focus?.offsetWidth,chosen:group.getAttribute('aria-pressed')}
 })
 const target=document.activeElement
 if(target.matches('.flow button,.flow input[type=range]')){
   const root=target.closest('.flow'),kind=target.tagName.toLowerCase()
   values.focus={root:$$('.flow',d).indexOf(root),kind,index:$$(kind,root).indexOf(target),name:target.getAttribute('aria-label')||target.textContent}
 }
 values.marks=$$('.flow .choiceY,.flow .coverBtn[aria-pressed],.flow :is(.genreChoices,.facetChoices,.statusChart,.sortChoices) button',d).map(el=>el.getAttribute('aria-pressed'))
 return values
}
function styleControls(d,prev){
 $$('input[type=range]',d).forEach(rangePaint)
 if(prev?.focus){
   const {root,kind,index,name}=prev.focus,container=$$('.flow',d)[root]
   if(container){
     const nodes=$$(kind,container)
     const sameName=el=>el&&(el.getAttribute('aria-label')||el.textContent)===name
     const target=sameName(nodes[index])?nodes[index]:nodes.find(sameName)
     target?.focus({preventScroll:true})
   }
 }
 if(prev&&!paused){
   $$('.flow .choiceY,.flow .coverBtn[aria-pressed],.flow :is(.genreChoices,.facetChoices,.statusChart,.sortChoices) button',d).forEach((el,k)=>{
     if(prev.marks[k]==='false'&&el.getAttribute('aria-pressed')==='true'){
       const mark=$('.tick,.picked',el)||$('svg:last-child',el)
       if(mark)anim(mark,[{scale:'.45',opacity:.2},{scale:'1.16',offset:.65},{scale:'1',opacity:1}],220)
     }
   })
 }
 const groups=$$('.flow .segments,.flow .optionLine,.flow .switchY,.flow .densityScale',d)
 groups.forEach((g,k)=>{
   const on=$('[aria-pressed=true]',g),past=prev?.[k]
   if(on&&g.scrollWidth>g.clientWidth)g.scrollLeft=on.offsetLeft-(g.clientWidth-on.offsetWidth)/2
   if(!past||past.id!==g.textContent||paused)return
   if(on&&past.offset!==undefined&&on.offsetLeft!==past.offset){
     const marker=g.matches('.segments')?'::after':'::before'
     on.animate([{transform:'translateX('+(past.offset-on.offsetLeft)+'px) scaleX('+past.width/on.offsetWidth+')'},{transform:'none'}],{duration:LOOP.motion.choice,easing:'cubic-bezier(.19,.85,.3,1)',pseudoElement:marker})
   }
   if(g.matches('.switchY')&&past.chosen!==g.getAttribute('aria-pressed')){
     const thumb=$('.sw',g)
     thumb.animate([{transform:'translateX('+(past.chosen==='true'?19:-19)+'px)'},{transform:'none'}],{duration:LOOP.motion.toggle,easing:'cubic-bezier(.2,.8,.25,1)',pseudoElement:'::after'})
   }
 })
}

// Pull from the phone sheet header, leaving vertical reading and form scrolling alone.
document.addEventListener('pointerdown',e=>{
 if(!e.isPrimary||e.button!==0||e.target.closest('button,input,textarea,select,a'))return
 const sheet=e.target.closest('.phone .scrimY:not(.dialog)>.paperFlow')
 if(!sheet||sheet.inert||sheet.closest('[inert]'))return
 const box=sheet.getBoundingClientRect(),scale=box.width/sheet.offsetWidth
 if(!scale||e.clientY>sheet.firstElementChild.getBoundingClientRect().bottom)return
 const origin=e.clientY
 let offset=0
 sheet.setPointerCapture(e.pointerId)
 const move=ev=>{
   if(ev.pointerId!==e.pointerId)return
   const dy=Math.max(0,(ev.clientY-origin)/scale)
   offset=Math.min(dy,90)+Math.max(dy-90,0)*.32
   sheet.style.translate='0 '+offset+'px'
 }
 const end=ev=>{
   if(ev.pointerId!==e.pointerId)return
   sheet.removeEventListener('pointermove',move)
   for(const name of ['pointerup','pointercancel','lostpointercapture'])sheet.removeEventListener(name,end)
   if(ev.type==='pointerup'&&offset>=72){
     sheet.firstElementChild.querySelector('button[aria-label="Close"],button[aria-label="Done"]').click()
   }else{
     sheet.style.translate=''
     if(offset)anim(sheet,[{translate:'0 '+offset+'px'},{translate:'0 0'}],175)
   }
 }
 sheet.addEventListener('pointermove',move)
 for(const name of ['pointerup','pointercancel','lostpointercapture'])sheet.addEventListener(name,end)
})

Object.assign(icons,{
 layerY:'M2 8l10-5 10 5-10 5ZM2 12l10 5 10-5M2 16l10 5 10-5',
 refineY:'M3 7h3m6 0h9M3 17h9m6 0h3M12 7a3 3 0 1 1-6 0 3 3 0 0 1 6 0M18 17a3 3 0 1 1-6 0 3 3 0 0 1 6 0',
 sequenceY:'M3 5h11M3 11h8M3 17h5M18 5v15l-4-4m4 4 4-4',
 stacksY:'M3.5 4h3.8v16H3.5zM10.5 4v16M13 5l4-1 4 15-4 1zM4 15h3m9-1 3-.8',
 localY:'M3 6q0-2 2-2h4l3 3h7q2 0 2 2v9q0 2-2 2H5q-2 0-2-2zM3 10h18',
 listsY:'M5 6h12v15H5zM8 3h12v15M9 10h4M9 14h2',
 logY:'M3 5q5-2 9 1 4-3 9-1v14q-5-2-9 1-4-3-9-1zM12 6v14M6 14v1m3-6v6m6-4v4m3-7v7',
 clockY:'M21 12a9 9 0 1 1-18 0 9 9 0 0 1 18 0M12 7v5l3 2',
 authorY:'M16 8a4 4 0 1 1-8 0 4 4 0 0 1 8 0M4 20a8 6 0 0 1 16 0',
 titleY:'M4 8V5h16v3M12 5v14m-4 0h8',
 dateY:'M4 6h16v14H4zM8 3v5m8-5v5M4 11h16m-12 4h1'
})
function catalogTools(n,order,filter,sort,list=false){
 const f=I('refineY',18)+'<span>Filter'+(n?' '+n:'')+'</span>'
 const s=I('sequenceY',18)+'<span>'+(list||!form?'Sort':esc(order))+'</span>'
 return '<div class="catalogTools">'+act(f,filter,n||(!list&&dock)?'chosen':'',list?'Filter list':'Filters')+act(s,sort,(!list&&states[1].sort)?'chosen':'',list?'List order':'Sort by '+order)+'</div>'
}
function drawTools(){
 const holder=select('.titlebar .row'), currentOrder=S[states[1].sort]
 holder.innerHTML=catalogTools(countPicks(picks),currentOrder,()=>dock?closeTo():filterOpen(),sorting)
 holder.querySelector('button').setAttribute('aria-expanded',has('filters'))
}

