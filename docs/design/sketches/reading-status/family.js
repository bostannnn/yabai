'use strict'

// Round two shares the local fixtures, frame and Loop primitives with the accepted studies.
function createFamilyStudy(){
  Object.assign(paths,{
    Redo:'M3 9a9 9 0 1 1 1 9M3 3v6h6',
    PageY:'M6 3h8l5 5v13H5V3Zm8 0v6h5M9 13h6m-6 4h4',
    ImportY:'M5 10v10h14V10M12 2v13M8 11l4 4 4-4',
    EmptyRing:'M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0'
  })
  const kit = scene==='family', series = scene==='series'
  const sources = {full:'BookOrbit',kavita:'Kavita',...(!series && {local:'Local'})}
  const steps = kit ? ['Closed','Open'] : series ? ['Issues','More','Mixed'] : ['Grid','Book actions','Multi-select','Rows','Book','Lists']
  const all = ['fresh','active','hold','drop','done']
  const glyphs = {fresh:'EmptyRing',active:'Book',hold:'Pause',drop:'StopY',done:'Finish'}
  const ids = series ? [25,6,26] : [1,3,2,9,8,7,11,14,18,19,21,24]
  const initial = {25:'done',6:'active',26:'active',1:'done',3:'hold',2:'drop',9:'active',8:'fresh',
    7:'hold',11:'drop',14:'fresh',18:'fresh',19:'done',21:'active',24:'done'}
  const full = ()=>source==='full'
  const options = ()=>full()?all:['fresh','done']
  const name = s=>labels[s]
  const glyph = (s,size=20)=>icon(glyphs[s],size)
  const partial = s=>['active','hold','drop'].includes(s)
  const noun = n=>series?(n===1?'issue':'issues'):(n===1?'book':'books')
  const pct = id=>records[id]==='done'?100:records[id]==='fresh'?0:percent[id]||0
  const summary = id=>[name(records[id]),partial(records[id])&&pct(id)?pct(id)+'%':''].filter(Boolean).join(' · ')
  const setAside = s=>s==='hold'||s==='drop'
  let small=true, source='full', percent, records, selected, target, panel, picker, notice, example, saved
  if(kit) view='both'
  function reset(){
    records = {...initial}
    percent = {...progress,6:40,26:12}
    if(!full()) for(const id of ids) if(setAside(records[id])) records[id]='active'
    if(kit) records[3]='active'
    selected = new Set(series?[6,26]:[3,2,9])
    target = series?6:3
    saved = new Set()
    notice = ''
    show(kit||series?1:0)
  }
  function show(n){
    example=n
    panel=kit?'book':series?(n?'series':''):['','item','bulk','rows','book','list'][n]
    if(series && n===2){
      percent[6]=40
      percent[26]=12
      records[6]='active'
      records[26]=full()?'hold':'active'
    }
    if(!series&&!kit && (n===1||n===4)) target=n===1?9:3
    if(panel==='bulk'&&!selected.size) selected.add(target)
    picker=kit&&n?'b':''
  }
  reset()

  function scope(){
    if(panel==='bulk'||panel==='select') return [...selected]
    if(panel==='series') return ids.filter(id=>partial(records[id]))
    return [target]
  }
  function common(){
    const values = new Set(scope().map(id=>records[id]))
    return values.size===1?[...values][0]:'mixed'
  }
  function changes(s,v){
    return scope().filter(id=>{
      const was=records[id]
      if(s==='active') return setAside(was)
      if(v==='a' && setAside(s) && !partial(was)) return false
      return was!==s
    })
  }
  function scopeText(){
    if(panel==='series') return scope().length+' started, unfinished '+noun(scope().length)
    return scope().length+' selected'
  }
  function direct(kind){
    const multi=kind==='bulk', single=kind==='item'||kind==='book'
    const items=[
      ['done',multi?'Check':'Finish','Mark finished'],
      ['fresh',multi?'History':'Redo','Mark unread'],
      ...Object.entries(moves).map(([s,[g,t]])=>[s,g,t])
    ]
    return items.map(([s,g,t])=>{
      const n=changes(s,'a').length
      if(!n || !options().includes(s) || (kind==='book'&&s==='fresh'&&partial(records[target]))) return ''
      const count = !single && n!==scope().length ? '<small>'+n+' '+noun(n)+'</small>' : ''
      if(kind==='book') return keyFace(g,t,'apply:'+s)
      return actionRow(g,t+count,'apply:'+s)
    }).join('')
  }
  function control(v,compact=false){
    const s=common(), mixed=s==='mixed', open=picker===v
    const text=mixed?'Mixed':name(s)
    const face=(mixed||!compact?'':glyph(s))+'<span>'+text+'</span>'+icon('Down',16)
    const trigger=button('pick:'+v,face,'status-trigger','Reading status, '+text,
      'aria-haspopup="menu" aria-expanded="'+open+'"')
    const rows = options().map(k=>{
      const n=changes(k,'b').length
      const amount=scope().length>1 && n ? '<small>'+n+'</small>':''
      const label=name(k)+(amount?', '+n+' '+noun(n):'')
      return button('choose:'+k,glyph(k,19)+name(k)+amount+(s===k?icon('Check',16):''),
        'menu-row',label,(n?'':'aria-disabled="true" ')+'role="menuitemradio" aria-checked="'+(s===k)+'"')
    }).join('')
    const scopeLabel=panel==='series'?'<div class="scope-label">'+scopeText()+'</div>':''
    const popup=open?'<div class="popup status-options" role="menu" aria-label="Reading status">'+scopeLabel+rows+'</div>':''
    return '<div class="status-control '+(compact?'compact':'')+'">'+
      (compact?'':icon(mixed?'Book':glyphs[s],panel==='item'?24:20)+'<span class="grow">Reading status</span>')+trigger+popup+'</div>'
  }
  function mark(v,s,mini=false){
    if(v==='a' && !setAside(s) && s!=='done') return ''
    const art=v==='a'&&s==='done'?icon('Check',16):glyph(s,mini?13:16)
    return '<span class="foot-mark" aria-hidden="true">'+art+'</span>'
  }
  function markedCover(v,id,s,selecting=false,mini=false){
    const check=selecting?'<span class="pick-ring">'+(selected.has(id)?icon('Check',20):'')+'</span>':''
    const cls=selecting&&selected.has(id)?'picked':''
    return jacket(id,cls).replace('</span>',mark(v,s,mini)+check+'</span>')
  }
  function nextIssue(){
    return ids.find(id=>records[id]==='active') || ids.find(id=>records[id]==='fresh')
      || ids.find(id=>setAside(records[id])) || ids[0]
  }
  function issueName(id){return 'Issue '+(ids.indexOf(id)+1)}
  function tileFace(v,id,selecting){
    const s=records[id], title=series?issueName(id):books[id][0]
    const next=series && id===nextIssue() && ['active','fresh'].includes(s)
    const description=title+', '+summary(id)
    const action=selecting?'toggle':series?'read':'item'
    const cover=button(action+':'+id,markedCover(v,id,s,selecting),'jacket-button',
      (selecting?'Select ':series?'Read ':'Book actions for ')+description,selecting?'aria-pressed="'+selected.has(id)+'"':'')
    const more=selecting?'':button('item:'+id,icon('More',17),'dots','Book actions for '+title)
    const narrow=small&&!wide
    const caption=s==='fresh'?(next?'Up next':''):s==='active'?
      (next?'Reading · ':'')+(pct(id)?pct(id)+'%':'In progress'):summary(id)
    const line=narrow?(s==='active'?(next?'Reading':pct(id)?'':'In progress'):s==='fresh'?caption:name(s)):caption
    const byline=series||narrow?'':books[id][1]
    return `<div class="tile">${cover}<div class="strip">${partial(s)&&pct(id)?bar(pct(id)):''}</div>
      <div class="tile-name"><span>${title}</span>${narrow?'':more}</div>
      <div class="tile-line ${line.length>4?'stacked':''}">
        ${byline?'<span class="byline">'+byline+'</span>':''}
        <span class="meta ${next?'key':''}">${line}</span>${narrow?more:''}
      </div></div>`
  }
  function selectionTop(){
    return '<div class="selection-top">'+round('Close','exit','Cancel selection')+
      '<b class="grow">'+selected.size+' selected</b>'+button('all','Select all','link')+'</div>'
  }
  function selectionBottom(v){
    const more = v==='a'?round('More','bulk','More for the selected books'):control(v,true)
    return '<div class="selection-bottom">'+(selected.size?
      '<span class="action">Add to list '+icon('Next',18)+'</span>'+(source==='local'?'':round('Download'))+more:
      '<span class="support">Select books to change</span>')+'</div>'
  }
  function gridPage(v){
    const selecting=panel==='select'||panel==='bulk'
    const current=nextIssue(), s=records[current], number=ids.indexOf(current)+1
    const count=ids.filter(id=>records[id]!=='done').length
    const lead=!count?'All 3 read':s==='fresh'?'Issue '+number+' is next':
      s==='active'?'Issue '+number+' is '+pct(current)+'% read':issueName(current)+' · '+name(s)
    const readLabel=!count?'Read issue 1 again':(s==='fresh'?'Read':'Continue')+' issue '+number
    const line=lead+(count>1?' · '+(count-1)+(current===6?' more after it':' more unread'):'')
    const more=round('More',series?'more':'','Library options')
    const download='<span class="download">'+icon('Download',18)+' '+(count||3)+'</span>'
    const title='<div class="series-title">'+round('Left')+'Star Courier '+(wide?'':'<small>3</small>')+'</div>'
    const head=series?`<div class="command-line">${title}${wide?commands(0,true):download}${more}</div>
      ${wide?'':'<div class="issue-line">'+line+commands(0,true)+'</div>'}`:
      `<div class="command-line"><span class="heading">All books ${icon('Down',15)} <small>120</small></span>
      <span class="grow"></span>${wide?round('HidePane'):''}${commands()}${wide?round('Download')+more:''}</div>`
    const n=31+ids.reduce((sum,id)=>sum+Number(records[id]==='active')-
      Number(initial[id]==='active'||(!full()&&setAside(initial[id]))),0)
    return `${series?'':'<div class="pile-zone" '+(selecting?'inert':'')+'>'+pile(n,!wide,sources[source])+'</div>'}
      <div class="sheet catalog ${series?'alone series':'up'} ${wide?'side':''} ${selecting?'selecting':''}">
        ${!series&&!wide?'<div class="grab"></div>':''}${selecting?selectionTop():head}
        <div class="book-scroll"><div class="grid ${small&&!wide?'small-grid':''}">${ids.map(id=>tileFace(v,id,selecting)).join('')}</div></div>
        ${selecting?selectionBottom(v):''}
      </div>${selecting&&!wide?'':navigation(sources[source])}
      ${series&&!wide&&!selecting?button('read:'+current,jacket(current)+readLabel+icon('Next'),'read-pill'):''}`
  }
  function actionRow(g,text,cmd='',support=''){
    return button(cmd,icon(g,panel==='item'?24:20)+'<span>'+text+(support?'<span class="support">'+support+'</span>':'')+'</span>'+
      (!cmd&&panel!=='bulk'&&g!=='Download'&&g!=='Addlist'?icon('Right',17):''),'action-row')
  }
  function actionsSheet(v){
    const multi=panel==='bulk', single=panel==='item'
    const title=single?'Book actions':multi?'Selected titles':'Library options'
    const context=single?row(v,target,records[target],'actions'):multi?
      '<div class="chosen">'+scope().slice(0,4).map(id=>jacket(id)).join('')+'</div>':
      !scope().length?'':'<div class="scope-label">Star Courier · '+scopeText()+'</div>'
    const group=scope().length?(v==='a'?direct(panel):control(v)):''
    const before=single?actionRow('PageY','Book details','details')+actionRow('Book','Read','read:'+target):''
    const files=source==='local'?'':actionRow('Download','Download')
    const after=single?files+actionRow('Addlist','Add to list')+actionRow('Finish','Select','select:'+target):
      multi?'':(wide?actionRow('Download','Download '+(ids.filter(id=>records[id]!=='done').length||3)):'')+
      actionRow('SequenceY','Sort and display','','Issue order · '+(small&&!wide?'Small':'Large'))+actionRow('Finish','Select books','select')+
      actionRow('ImportY','Import a file')+actionRow('SyncY','Refresh library')
    return sheet(title,multi?scopeText():'',context+'<div class="row-stack">'+before+group+after+'</div>','',
      'options '+panel+'-actions','close')
  }
  function row(v,id,s,kind){
    const specimen=kind==='specimen', headline=kind==='actions'
    const art=specimen?markedCover(v,id,s,false,true):jacket(id)
    const text=specimen?name(s):s==='fresh'?(headline?'Unread':v==='b'?name(s):''):s==='active'&&pct(id)?pct(id)+'%'+(headline?'':' read'):summary(id)
    const value=(v==='b'&&text?glyph(s,16):'')+text
    const line=books[id][1]+(text?' · ':'')
    const content=art+`<span class="grow"><span class="row-title">${books[id][0]}</span>
      <span class="read-line">${line}${value}</span>${kind==='search'?'<span class="support">Genre · <u>Fiction</u></span>':''}</span>`
    return button(kind==='search'?'details:'+id:'',content+(kind==='search'?icon('Right',17):''),'book-row')
  }
  function listPage(v){
    const cards=ids.map(id=>{
      const s=records[id]
      const text=s==='fresh'?books[id][1]:s==='active'?pct(id)+'%':summary(id)
      const content=markedCover(v,id,s)+'<span class="row-title">'+books[id][0]+'</span><span class="support">'+text+'</span>'
      return button('details:'+id,content,'list-tile '+s,books[id][0]+', '+summary(id))
    }).join('')
    const tools='<span class="joined">'+button('',icon('RefineY',18)+(wide?'Filter':''))+button('',icon('SequenceY',18)+(wide?'Title':''))+'</span>'
    const info='Your list · '+sources[source]+' · '+ids.filter(id=>records[id]==='done').length+' read'
    return `<div class="sheet catalog alone list-page ${wide?'side':''}">
      <div class="command-line"><div class="series-title">${round('Left','exit','Back')}Night reads</div>${wide?tools:''}${round('More')}</div>
      ${wide?'<div class="issue-line">'+info+'<span class="grow"></span><span class="link">Add books</span><span class="link">Edit</span></div>':
        '<div class="issue-line"><span class="t-section">Books · '+ids.length+'</span>'+tools+'</div>'}
      <div class="book-scroll"><div class="grid ${small&&!wide?'small-grid':''}">${cards}</div></div>
      </div>${navigation(sources[source],wide?2:1)}`
  }
  function results(v){
    return `<div class="sheet catalog alone search ${wide?'side':''}">
      <div class="search-line"><div class="find grow">${icon('Search')} Fiction <span class="grow"></span>${icon('Close',16)}</div>
      ${button('exit','Cancel','link')}</div><div class="book-scroll"><div class="t-section">Books · ${ids.length}</div>
      <div class="result-grid">${ids.map(id=>row(v,id,records[id],'search')).join('')}</div></div>
      </div>${navigation(sources[source])}`
  }
  function keyFace(g,title,cmd=''){
    return button(cmd,'<span>'+icon(g,23)+'</span>'+title,'action-key')
  }
  function bookSheet(v){
    const s=records[target], p=pct(target), [title,author]=books[target]
    const b=v==='b'
    const resetLink=!b&&partial(s)?button('apply:fresh','Mark unread','reset-link'):''
    const status=b?control(v,true):'<span>'+name(s)+'</span>'
    const keys=(b?'':direct('book'))+(source==='local'?'':keyFace('Download','Download'))+keyFace('Addlist','Add to list')
    const line=s==='done'?'Read again':!p?'Start reading':target===3?'Continue · page 116':'Continue'
    const content=`<div class="details"><div class="jacket-head">${jacket(target)}<div>
      <div class="format">${series?'CBZ · Star Courier':target===3?'EPUB · 276 pages':'EPUB'}</div>
      <div class="t-book">${title}</div>${author}</div></div>
      <div class="progress-row"><strong>${p}%</strong>${status}<span class="grow"></span>${resetLink}</div>${bar(p)}
      <div class="keys">${keys}</div>
      <div class="about"><div class="t-section">About</div>
      ${target===3?'<p>Every winter the tide comes through the orchard. This year it brings a letter from the house that used to stand across the bay.</p>':''}
      <div class="fact">Genre <span>${series?'Comics':'Fiction'}</span></div>
      <div class="fact">Language <span>English</span></div></div></div>`
    return sheet(sources[source],'',content,button('read:'+target,icon('Book',21)+line,'action primary'),'detail',kit?'reset':'close')
  }
  function specimen(){
    const examples={fresh:8,active:9,done:1,hold:3,drop:2}
    const shown=full()?statuses:['fresh','active','done']
    const bars=shown.map(s=>{
      const n=counts[s]+(!full()&&s==='active'?6:0)
      return button('band:'+s,bar(100*n/120)+'<span><b>'+n+'</b>'+(saved.has(s)?icon('Check',16):'')+
        '</span><span class="band-name">'+glyph(s,16)+labels[s]+'</span>','band '+s,labels[s]+', '+n+' books','aria-pressed="'+saved.has(s)+'"')
    }).join('')
    const rows=shown.map(s=>row('b',examples[s],s,'specimen')).join('')
    return `<div class="sheet catalog alone specimen ${wide?'side':''}"><div class="book-scroll">
      <div class="t-section">Status picker</div>${control('a')}
      <div class="label">Covers and rows</div><div class="specimen-rows">${rows}</div>
      <div class="label">Filters · 120 books</div><div class="bands ${full()?'':'binary'}">${bars}</div>
      </div></div>${wide?navigation(sources[source]):''}`
  }
  function frame(v){
    const sample=kit&&v==='a'
    const rows=panel==='rows'
    const base=sample?specimen():rows?results(v):panel==='list'?listPage(v):gridPage(v)
    const overlay=sample||(panel==='bulk'&&v==='b')?'':panel==='book'?bookSheet(v):['series','item','bulk'].includes(panel)?actionsSheet(v):''
    return `<div class="screen loop back-layer ${wide?'tablet':'phone'} scene-${scene} variant-${v}" data-mode="${mode}">
      ${clock()}<div class="canvas ${overlay?'behind':''}" ${overlay?'inert':''}>${base}</div>
      ${overlay?'<div class="dim" data-cmd="close"></div>'+overlay:''}</div>`
  }

  function draw(){
    const positions=[...document.querySelectorAll('.grid')].map(grid=>grid.parentElement.scrollTop)
    const titles=kit?['Kit · Reading status','Book · The Salt Orchard']:['Keep the actions','One status control']
    const captions=!full()&&!kit?['Keep Mark finished and Mark unread. A saved place still shows how far you read.',
      'The picker offers only Not started and Finished. Progress comes from the reader.']:kit?['The same mark on the jacket, in the byline and in the count bars. Try the bars here.',
      'Tap the status beside the percentage. Download and Add to list keep their keys.']:
      panel==='select'||panel==='bulk'?['More opens the same Selected titles sheet. Each action names its scope.',
        'The picker takes the place of More. Mixed means the books have different states.']:
      panel==='book'?['The first keys change reading status. Mark unread stays beside progress.',
        'The status beside progress replaces both mark actions.']:
      panel==='item'?['Keep the reading actions together under Read.',
        'One line shows the current state. Tap its name to change it.']:
      panel==='list'?['Keep the list’s corner check. Pause and stop take that same spot.',
        'Use the Library marks at the foot of the cover. Only Finished fades.']:
      panel==='rows'?['The words go where Finished goes, after the author.',
        'Use the same glyph as on the cover. Keep the arrow for details.']:
      series?['Group the actions in More. The heading counts only started, unfinished issues.',
        'Show the current state in More. A single menu covers all eligible issues.']:
      ['Use the jacket’s lower corner for finished and set-aside books. Keep the progress strip.',
        'Give every state a mark. The title, byline and progress stay in place.']
    $('#view').innerHTML=choices('size',{phone:'Phone',tablet:'Tablet'},wide?'tablet':'phone','Frame')+
      choices('mode',{graphite:'Graphite',paper:'Paper'},mode,'Palette')+
      choices('view',kit?{both:'Both',a:'Kit',b:'Book'}:{both:'Compare',a:'A',b:'B'},view,'Drawings')
    $('#prompt').textContent=kit?'Choose a state to update the book. The reference rows stay fixed.':
      panel==='list'?'An open list in Lists. Tap a cover for the book.':series?'Try More, then check the covers. Issue 1 starts finished.':'Tap ⋯ for Book actions. In the app, hold ⋯ for this sheet.'
    $('#steps').innerHTML=choices('step',series&&!full()?steps.slice(0,2):steps,String(example),'Example')
    $('#source').innerHTML=choices('source',sources,source,'Source')+
      (!wide&&!kit?choices('density',{small:'Small',large:'Large'},small?'small':'large','Cover size'):'')
    for(const a of document.querySelectorAll('nav a, footer a')) a.search=new URLSearchParams({size:wide?'tablet':'phone',mode,view:kit?'both':view})
    const boards=$('#boards')
    boards.className=(wide?'landscape':'portrait')+(view==='both'?' pair':' single')
    boards.innerHTML=(view==='both'?['a','b']:[view]).map(v=>{
      const i=v==='a'?0:1
      return `<article data-board="${v}"><div class="legend"><span>${kit?'B':v.toUpperCase()}</span>
        <div><h2>${titles[i]}${!kit&&i?'<small>My pick</small>':''}</h2><p>${captions[i]}</p></div></div>
        <div class="slot">${frame(v)}</div></article>`
    }).join('')
    $('#guide').innerHTML=kit?
      '<h2>ReadingStatusGlyph · ReadingStatusPicker</h2><p>Use a ring, book, pause, stop and finish. The check on the right selects an option. On the cover, leave the top corner for selection.</p><p>Finishing takes two taps on the book. The menu opens beside the percentage and applies each choice immediately. Continue still goes straight to the saved page.</p>':
      '<p>'+(full()?'On hold and Dropped keep the saved page. Resume changes the state without opening the reader.':'Only Finished and Not started can be set here. Reading progress still comes from the reader.')+'</p>'
    fit()
    boards.querySelectorAll('.grid').forEach((grid,i)=>{
      if(positions[i]) grid.parentElement.scrollTop=positions[i]
    })
    // A LoopMenu floats over the sheet. A short scroll body must never clip the last choices.
    for(const pop of boards.querySelectorAll('.status-options')){
      const screen=pop.closest('.screen')
      const trigger=pop.previousElementSibling
      const box=screen.getBoundingClientRect()
      const scale=box.width/screen.offsetWidth
      const anchor=trigger.getBoundingClientRect()
      const left=trigger.closest('.progress-row')?(anchor.left-box.left)/scale:
        (anchor.right-box.left)/scale-pop.offsetWidth
      const below=(anchor.bottom-box.top)/scale+4
      const above=(anchor.top-box.top)/scale-4-pop.offsetHeight
      const y=below+pop.offsetHeight<=screen.offsetHeight-12?below:above
      Object.assign(pop.style,{left:Math.max(12,left)+'px',top:Math.max(wide?40:60,y)+'px',right:'auto'})
      screen.append(pop)
    }
    $('#feedback').textContent=notice
  }
  function apply(s,v){
    const changed=changes(s,v)
    for(const id of changed){
      records[id]=s
      if(s==='fresh') percent[id]=0
    }
    if(changed.length) notice=changed.length+' '+noun(changed.length)+' · '+name(s)
    if(changed.length&&!kit&&panel!=='book') show(0)
    if(kit) example=0
  }
  function run(cmd,board='b'){
    const [action,value]=cmd.split(':')
    if(action==='choose' && !changes(value,'b').length) return
    const prev=picker
    if(!['size','mode','view','density'].includes(action)) picker=''
    notice=''
    switch(action){
      case 'density': small=value==='small'; break
      case 'size': wide=value==='tablet'; break
      case 'mode': mode=value; break
      case 'view':
        view=value
        if(view!=='both'&&picker&&picker!==view) picker=kit?view:''
        break
      case 'reset': reset(); if(kit&&view==='a') picker='a'; break
      case 'source': {
        const keep=example
        source=value
        reset()
        if(keep>=0&&!(series&&keep===2&&!full())) show(keep)
        if(kit&&view==='a'&&example) picker='a'
        break
      }
      case 'step': show(Number(value)); if(kit&&view==='a'&&example) picker='a'; break
      case 'more': show(1); break
      case 'item': target=Number(value); panel='item'; example=series?-1:1; break
      case 'details': if(value) target=Number(value); panel='book'; example=series?-1:4; break
      case 'select': selected=new Set(value?[Number(value)]:[]); panel='select'; example=series?-1:2; break
      case 'toggle': {
        const id=Number(value)
        if(selected.has(id)) selected.delete(id)
        else selected.add(id)
        break
      }
      case 'all': selected=new Set(ids); break
      case 'bulk': panel='bulk'; break
      case 'pick':
        if(panel==='bulk') panel='select'
        picker=prev===value?'':value
        if(kit) example=picker?1:0
        break
      case 'choose': apply(value,'b'); break
      case 'apply': apply(value,'a'); break
      case 'read': {
        const id=Number(value)
        if(partial(records[id])) records[id]='active'
        if(!kit) show(0)
        else example=0
        notice=books[id][0]+' · '+(pct(id)&&pct(id)<100?'Continue at '+pct(id)+'%':'Open reader')
        break
      }
      case 'band':
        if(saved.has(value)) saved.delete(value)
        else saved.add(value)
        if(kit) example=0
        break
      case 'close':
        if(prev||kit){if(kit) example=0}
        else if(panel==='bulk') panel='select'
        else show(0)
        break
      case 'exit': show(0); break
      case 'filter': return openFilters([])
      case 'reading': return openFilters(['active'],true)
    }
    draw()
    const area=document.querySelector('[data-board="'+(picker||board)+'"]')||$('#boards')
    const find=selector=>area.querySelector(selector)
    const focus=picker?(find('.status-options [aria-checked=true]')||find('.status-options button')):
      prev&&['choose','close','pick'].includes(action)?find('.status-trigger'):null
    if(focus) focus.focus({preventScroll:true})
  }
  function click(event){
    const el=event.target.closest('[data-cmd]')
    const board=event.target.closest('article')?.dataset.board
    if(picker && board===picker && !event.target.closest('.status-options,.status-trigger')) return run('close',board)
    if(el) run(el.dataset.cmd,board)
    else if(picker&&board) run('close',board)
  }
  function key(event){
    if(event.key==='Escape') run('close',picker||'b')
    if(!picker||!['ArrowDown','ArrowUp'].includes(event.key)) return
    const rows=[...document.querySelectorAll('.status-options button')]
    event.preventDefault()
    rows[(rows.indexOf(document.activeElement)+(event.key==='ArrowDown'?1:-1)+rows.length)%rows.length]?.focus()
  }
  $('.examples').insertAdjacentHTML('beforeend','<span id="feedback" role="status"></span>')
  return {draw,click,key,run}
}
