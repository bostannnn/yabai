const busy=i=>['Downloading','Queued','Waiting','Stopping'].includes(job[i])
const transfers={},queue=[]
let running=null
function enqueue(ids,silent=false){
 const newIds=[...new Set(ids.flatMap(i=>source==='Kavita'&&i===25?issues:[i]))].filter(i=>!readyBooks.has(i)&&!busy(i))
 newIds.forEach(i=>{job[i]=offline?'Waiting':'Queued';transfers[i]=0;queue.push(i)})
 pump()
 if(!silent){
  paint()
  const msg=newIds.length?(offline?'Waiting for connection':newIds.length===1?'Downloading one file':'Downloading '+newIds.length+' files'):'Already on device or queued'
  toast(msg,'View',()=>{if(!has('downloads'))push('downloads')})
 }
}
function pump(){
 if(running||offline)return
 const i=Object.keys(job).map(Number).find(k=>job[k]==='Downloading')||[...queue,...Object.keys(job).map(Number)].find(k=>job[k]==='Queued'||job[k]==='Waiting')
 if(!i)return
 running=i;job[i]='Downloading'
 const start=performance.now(),initial=transfers[i]??46
 function tick(){
  if(job[i]!=='Downloading'){running=null;pump();return}
  const pct=Math.min(100,Math.floor(initial+(performance.now()-start)/60))
  transfers[i]=pct
  if(pct===100){
   readyBooks.add(i);job[i]='Finished';running=null
   const index=queue.indexOf(i);if(index>=0)queue.splice(index,1)
   pump();paint();return
  }
  const node=select('[data-transfer="'+i+'"]')
  if(node){
   node.style.setProperty('--done',pct+'%')
   $('.transferInfo',node).textContent=transferText(i,pct)
   $('.transferPercent',node).textContent=pct+'%'
  }
  setTimeout(tick,120)
 }
 tick()
}
function stopJob(i){
 const pending=job[i]==='Downloading'
 job[i]=pending?'Stopping':'Cancelled'
 const index=queue.indexOf(i);if(index>=0)queue.splice(index,1)
 pump();paint()
 if(pending)setTimeout(()=>{if(job[i]==='Stopping')job[i]='Cancelled';pump();paint()},1200)
}
const transferText=(i,p)=>{const total=comic(i)?42:i===5?14:8;return (total*p/100).toFixed(1)+' of '+total+' MB'}
function queueRow(i){
 const state=job[i],p=transfers[i]??46
 if(state==='Downloading'){
   const data='<span class="transferInfo">'+transferText(i,p)+'</span>'
   return '<div class="liveJob" data-transfer="'+i+'" style="--done:'+p+'%">'+act(cover(i)+'<span class="grow">'+over('Downloading')+'<b>'+B(i).title+'</b>'+data+'</span>',()=>detail(i),'transferBook')+act('<span class="ringStop">'+I('stopY',22)+'</span><span class="transferPercent">'+p+'%</span>',()=>stopJob(i),'stopY','Stop '+B(i).title)+'</div>'
 }
 const stopped=state==='Cancelled',error=state==='Failed'||stopped,finished=state==='Finished',waiting=state==='Waiting'
 const label={Queued:B(i).format+' · Queued',Stopping:'Stopping after this file',Failed:'Connection interrupted',Cancelled:'Cancelled',Finished:'Available offline',Waiting:'Waiting for '+source}[state]
 const action=finished?act(I('book',19)+'Read',()=>openReader(i),'linkY'):
  error?tools(act('Retry',()=>enqueue([i]),'linkY','Try again · '+B(i).title),icon('close',()=>{delete job[i];paint()},'Remove '+B(i).title+' from history')):
  waiting?act('Retry',()=>{offline=false;pump();paint()},'linkY','Retry connection'):
  state==='Stopping'?'':icon('close',()=>stopJob(i),'Stop '+B(i).title)
 return '<div class="queueRow '+(error?'issueJob':finished?'offlineJob':'')+'">'+item(i,()=>detail(i),label,'')+action+'</div>'
}
views.downloads=()=>{
 const ids=Object.keys(job).map(Number),live=ids.filter(i=>job[i]==='Downloading')
 const done=ids.filter(i=>job[i]==='Finished'),issues=ids.filter(i=>['Failed','Cancelled'].includes(job[i]))
 const next=ids.filter(i=>busy(i)&&job[i]!=='Downloading').sort((a,b)=>queue.indexOf(a)-queue.indexOf(b))
 const group=(t,a)=>a.length?band(t,'<small>'+a.length+'</small>')+a.map(queueRow).join(''):''
 const list=live.map(queueRow).join('')+group('In queue',next)+group('Needs attention',issues)+group('On device',done)
 const clear=done.length||issues.length?act('Clear history',()=>{
   const saved=[...done,...issues].map(i=>[i,job[i]])
   saved.forEach(([i])=>delete job[i]);paint()
   toast('Downloaded books kept','Undo',()=>{saved.forEach(([i,state])=>job[i]??=state);paint()})
 },'linkY'):''
 const recent=[...readyBooks].slice(0,3)
 const blank='<div class="emptyQueue">'+(recent.length?jacketGroup(recent):'')+heading('Nothing in the queue')+hint('Download a book from its details to read it offline.')+primary('Browse library',()=>home())+(recent.length?act('Show downloaded books',()=>{changeSource('Grimmory');applyValue('Location','On device')},'linkY'):'')+'</div>'
 return sheet('Downloads',ids.length?list:blank,clear?tools(hint('Files stay on this device.'),clear):'','queueSheet')
}
function connectDemo(){connected=['Grimmory','Kavita','Local'];rebuildRail();changeSource('Kavita')}
const sampleBooks=s=>s==='Local'?localIds:s==='Kavita'?[25,12,7,9,24,36]:order
function connectForm(o,edit=false){
 const server=o.server||'Kavita'
 const sample=()=>{Object.assign(o,{url:'https://books.example',user:'reader',password:'demo',error:'',show:false});paint()}
 const submit=()=>{
  const invalid=!o.url?.trim()?'Server URL':!o.user?.trim()?'Username':!edit&&!o.password?'Password':''
  const validate=v=>{try{return ['https:','http:'].includes(new URL(v).protocol)}catch{return false}}
  const error=invalid||(!validate(o.url)?'Server URL':o.backup&&!validate(o.backup)?'Backup URL':'')
  if(error){
    o.error=error;o.message=invalid?'Enter '+(invalid==='Server URL'?'your server address.':'your '+invalid.toLowerCase()+'.'):'Include http or https and a server name.'
    paint();select('.flow:last-child .connectFields input[aria-label="'+error+'"]')?.focus();return
  }
  o.error='';o.password='';o.show=false
  push('connecting',{server,user:o.user});later(1400,()=>{if(!connected.includes(server))connected.push(server);rebuildRail();replace('connected',{server,user:o.user})})
 }
 const entry=(t,k,ph='',type='text')=>'<div class="serverField'+(o.error===t?' error':'')+'">'+field(t,o,k,ph,type)+(k==='password'?icon(o.show?'hiddenY':'eyeY',()=>{o.show=!o.show;paint()},o.show?'Hide password':'Show password'):'')+(o.error===t?'<small role="alert">'+o.message+'</small>':'')+'</div>'
 const backup=o.showBackup?entry('Backup URL','backup','https://home.example')+hint('Used only when the main address is unavailable.'):act(I('plus',17)+'Add backup URL',()=>{o.showBackup=true;paint()},'linkY')
 return '<div class="connectFields">'+(edit?entry('Name','display',server):'')+entry('Server URL','url','https://books.example')+backup+entry('Username','user','reader')+entry('Password','password',edit?'Saved':'Sample password',o.show?'text':'password')+
 '<div class="sampleFill">'+hint('Offline preview. Use sample details only.')+act('Fill example',sample,'linkY')+'</div>'+primary(edit?'Reconnect':'Connect',submit)+'</div>'
}
const describeSource=s=>s==='Local'?'EPUB, PDF, CBZ and CBR files':s==='Kavita'?'Manga, comics and books':'Books on your server'
const sourceName=s=>s==='Local'?'Files on this device':s
const sourceIntro=(s,title,sub)=>'<div class="sourceIntro">'+tools(sourceMark(s),over(s))+heading(title)+hint(sub)+'</div>'
views.start=o=>{
 const links=sources.filter(s=>s==='Local'||!connected.includes(s)).map(s=>act(sourceMark(s)+'<span class="grow">'+sourceName(s)+'<small>'+describeSource(s)+'</small></span>'+I('next',20),()=>s==='Local'?push('files'):push('connect',{server:s}),'sourceLink')).join('')
 const lead='<div class="sourceIntro">'+tools(I('stacksY',24),over('Yabai'))+heading('Where are<br>your <em>books?</em>')+hint('Connect a library or open a file. You can add more sources later.')+'</div>'
 return pageView(o.add?'Add a source':'','<div class="setupGrid">'+lead+'<div class="sourceChoices">'+links+act('Not now',()=>{if(o.add)return pop();changeSource('Local');libState='empty';paint()},'linkY')+'</div></div>','','','fullscreen setupY')
}
views.switcher=()=>sheet('Library',sources.filter(s=>connected.includes(s)).map(s=>check(s,s===source,()=>changeSource(s),bookCount(sampleBooks(s).length),jacketGroup(sampleBooks(s)))).join('')+menuLink('plus','Add source',()=>push('start',{add:true}))+menuLink('sequenceY','Source order',()=>openSetting('order')))
views.connect=o=>{
 const s=o.server||'Kavita'
 return pageView('Add a source','<div class="setupGrid">'+sourceIntro(s,'Connect to<br><em>'+s+'</em>','Sign in with the account you use on your server.')+connectForm(o)+'</div>','','','fullscreen setupY')
}
const statusText={connecting:['Getting your library','Syncing titles'],failed:['Can’t connect','Check your server address and credentials.'],syncfailed:['Library didn’t sync','You’re signed in. Your server stopped responding.'],pending:['Your first sync','Sync to bring in your titles.'],connected:['Your library is here','Synced just now']}
for(const k in statusText)views[k]=o=>{
 const server=o.server||'Kavita',[title,sub]=statusText[k],ids=sampleBooks(server),done=k==='connected',running=k==='connecting'
 const enter=()=>{if(!connected.includes(server))connected.push(server);rebuildRail();changeSource(server)}
 const retry=()=>{replace('connecting',{server});later(1400,()=>replace('connected',{server}))}
 const art=done||running?'<div class="arrival">'+jacketGroup(ids)+(done?band(bookCount(ids.length),'') :bar(50))+'</div>':''
 const actions=done?primary('Open library',enter)+act('Connect another',()=>replace('start',{add:true}),'linkY'):running?act('Cancel',pop,'minor'):primary(k==='pending'?'Sync now':'Try again',retry)+act('Edit details',()=>{if(trail.at(-2)?.key==='connect')pop();else replace('connect',{server})},'linkY')
 const caption=done?'Signed in as '+esc(o.user||'reader')+' · '+sub:running?sub+' · '+Math.floor(ids.length/2)+' of '+ids.length:sub
 return pageView('Add a source','<div class="setupGrid progressSetup">'+sourceIntro(server,title,caption)+'<div>'+art+actions+'</div></div>','','','fullscreen setupY')
}
views.files=()=>sheet('Files on this device',hint('Choose a sample document to import.')+[5,7,6,12].map(i=>item(i,()=>{replace('importing',{i});later(1200,()=>{localIds=[...new Set([i,...localIds])];changeSource('Local');detail(i);toast('Imported to Local')})},B(i).author,'<span class="fileType">'+B(i).format+'</span>'+I('importY',18))).join('')+menuLink('pageY','Notes.txt',()=>replace('invalid'),'Unsupported type'))
views.importing=({i=7})=>sheet('Importing',bookLabel(i,'Reading metadata')+bar(63))
views.invalid=()=>sheet('Can’t read this file',menuLink('pageY','Notes.txt',null,'Unsupported type','')+hint('Choose an EPUB, PDF, CBZ or CBR file you can open on this device.'),primary('Choose another',()=>replace('files')))
const settingNames={themes:'Theme',account:'Grimmory',kavita:'Kavita',sync:'Reading progress sync',chips:'Filter chips',tags:'Tags',order:'Source order',translation:'Translation',licenses:'Open-source licenses',notice:'Notice',version:'Version',defaults:'Reading defaults',cache:'Cached covers',credentials:'Edit account',languages:'Device languages'}
function openSetting(tab,o={}){home(3);Object.assign(top(),{tab,...o});paint()}
function setTab(tab){let o=find('settings');o.tab=tab;o.y=0;o.sy=0;paint()}
function settingsHub(s){
 const line=(k,sub,i)=>row(settingNames[k],()=>setTab(k),sub,(k==='themes'?themeFan(themes[theme]):'')+I('right',16),'<span class="prefIcon">'+I(({themes:'palette',tags:'tagY',translation:'translateY',kavita:'shelfY',licenses:'pageY'})[k]||i,22)+'</span>','prefRow '+((s.tab||(form?'themes':''))===k?'accentRow':''))
 return heading('Settings')+band('Appearance')+line('themes',V.system?'System':themes[theme].name,'gear')+band('Sources')+sources.filter(x=>x!=='Local').map(x=>line(x==='Grimmory'?'account':'kavita',connected.includes(x)?offline?'Offline':'Synced at 09:12':'Not connected','cloud')).join('')+line('sync',V.synced?'Up to date':'3 pending','redo')+band('Library')+line('chips','Order and visibility','filter')+line('tags','Review suggestions','save')+line('order',sources.join(', '),'sort')+band('Reading')+line('translation','Into '+V.target,'book')+band('About')+(platform==='Android'?line('version','0.1.0 · Check for updates','download'):info('Version','0.1.0'))+line('licenses','','list')
}
const sections={}
views.settings=o=>{
 const key=o.tab||(form?'themes':null),back=()=>{o.tab=({notice:'licenses',defaults:o.last,cache:o.last,credentials:o.last,languages:'translation'})[key];o.y=o.sy=0;paint()}
 let detail=key?'<div class="settingLeaf" data-section="'+key+'">'+tools(form&&!['credentials','defaults','cache','languages','notice'].includes(key)?'':icon('left',back,'Back'),'<h3>'+settingNames[key]+'</h3>')+sections[key](o)+'</div>':''
 return pageView('',form?'<div class="settingsY"><div>'+settingsHub(o)+'</div>'+detail+'</div>':detail||settingsHub(o),'','','prefsY')
}
sections.themes=()=>toggle('Follow device appearance',V,'system','',()=>{V.resolveMode(V.system?'system':themes[theme].key)})+[true,false].map(d=>band(d?'Dark':'Light')+'<div class="paletteY">'+themes.map((t,i)=>t.dark===d?themeOption(t,i):'').join('')+'</div>').join('')
sections.account=sections.kavita=o=>{
 const s=o.tab==='kavita'?'Kavita':'Grimmory';o.server=s;o.last=o.tab
 if(!connected.includes(s))return connectForm(o)
 const edit=()=>{o.display=s;o.url='https://books.example';o.user='reader';setTab('credentials')}
 const account=act(sourceMark(s)+'<span class="grow">books.example<small>reader · '+(offline?'Offline':'Connected')+'</small></span>'+I('pencil',18),edit,'serverCard','Edit '+s+' account')
 const ids=sampleBooks(s)
 return account+band('Library',bookCount(ids.length))+'<div class="accountBooks">'+ids.slice(0,5).map(i=>act(cover(i),()=>detail(i),'',B(i).title)).join('')+'</div>'+
 menuLink('syncY','Sync now',()=>startSync(o),o.syncing?'Syncing titles…':o.fresh?'Just now':'Today at 09:12','')+(o.syncing?bar(54):'')+
 (s==='Kavita'?menuLink('clockY','Fast sync',()=>startSync(o),'Recent changes only'):'')+
 menuLink('layerY','Cached covers',()=>setTab('cache'),o.cacheError?'2 failed':o.cleared?'None saved':Math.min(ids.length,o.cached??34)+' on this device')+
 menuLink('book','Reading defaults',()=>setTab('defaults'),'Layout and direction by library')
}
function startSync(o){o.syncing=true;paint();later(1500,()=>{o.syncing=false;o.fresh=true;offline=false;paint();toast('Library up to date')})}
sections.credentials=o=>connectForm(o,true)
sections.cache=o=>{
 const ids=sampleBooks(o.server),n=ids.length,stored=o.cleared?0:Math.min(n,o.cached??34)
 const load=()=>{o.preload=!o.preload;paint();if(o.preload)later(1800,()=>{if(!o.preload)return;o.preload=o.cleared=o.cacheError=false;o.cached=n;paint();toast('Covers ready')})}
 const retry=()=>{o.cacheError=false;o.cached=n;o.cleared=false;paint();toast('2 covers saved')}
 const remove=()=>ask('Clear cover cache?','Downloaded books won’t change.','Clear',()=>{o.cleared=true;o.cached=0;o.preload=o.cacheError=false;paint()})
 const show=o.preload?Math.floor(n/2):stored
 const tiles=ids.map((i,k)=>'<i class="'+(k<show?'stored':'')+'"></i>').join('')
 return '<div class="coverStats">'+jacketGroup(ids)+heading(show+' <small>of '+n+'</small>')+hint(o.preload?'Saving covers…':stored?'Cover images loaded in the last run':'No covers saved')+'</div><div class="cacheTrack">'+tiles+'</div>'+
 (o.cacheError?band('2 failed',act('Retry failed',retry,'linkY'))+item(3,()=>detail(3),'Server timeout')+item(9,()=>detail(9),'Image unavailable'):'')+
 '<div class="cacheActions">'+primary(o.preload?'Cancel preload':'Preload covers',load)+(stored?act('Remove cached covers',remove,'linkY danger'):'')+'</div>'+
 hint((stored*2)+' files on device, including originals and thumbnails.')
}
sections.defaults=o=>band(o.server+' · Comics')+hint('A choice for a series or a book takes priority.')+chooseSetting(defaults,'direction','Direction',directions)+chooseSetting(defaults,'mode','Open as',modes)+chooseSetting(V,'otherDirection','Collected works · Direction',directions)+chooseSetting(V,'otherMode','Open as',modes)
sections.sync=o=>{
 const label=o.syncOrigin?'Keep on this device':'Keep on this device · 1 book from Grimmory'
 const discard=()=>ask('Discard unsent reading?','River crossing · Grimmory. This cancels the unsent rating or review upload. A later sync may replace or remove it on this device.','Discard',()=>{V.kept=true;paint();toast('Upload discarded')})
 const keep=V.kept?'':band('No longer in your library')+info('River crossing','Grimmory · Rating or review')+act(label,()=>{V.kept=true;paint();toast('Reading kept on this device')},'minor')+row('Discard',discard,'','')
 const retry=()=>{V.synced=true;paint();toast('Reading progress uploaded')}
 const status='<div class="syncStatus">'+over('Grimmory')+heading(V.synced?(V.kept?'Up to date':'1 book needs your choice'):(V.kept?'3 pending':'4 waiting'))+hint(V.synced?(V.kept?'Uploaded just now':'Some uploads are unavailable'):(V.kept?'Since 8 December · Tried at 09:12':'3 to upload · 1 book needs your choice'))+(V.synced?(V.kept?I('check',24):''):act(I('syncY',18)+'Retry now',retry,'linkY'))+'</div>'
 return status+(V.synced?'':item(5,()=>detail(5),'Progress · Server timeout','<span class="alertText">Failed</span>')+item(20,()=>detail(20),'2 reading sessions','Waiting'))+keep
}
function sourceSeg(o){return seg(sources,o.scope||'Grimmory',s=>{o.scope=s;paint()})}
sections.chips=o=>{
 const s=o.scope||'Grimmory',h=hiddenFacets[s]??=[]
 return sourceSeg(o)+hint('Drag to reorder. Hiding a filter clears its selections.')+reorder(facets(s),k=>check(k,!h.includes(k),()=>{if(source===s)delete picks[k];flip(h,k)}))+act('Reset',()=>{delete facetOrder[s];delete hiddenFacets[s];paint()},'linkY')
}
sections.order=()=>hint('The first connected library opens at launch.')+reorder(sources,(x,k)=>'<div class="sourcePosition"><small>'+pad2(k+1)+'</small>'+sourceMark(x)+'<span>'+x+'<small>'+(connected.includes(x)?bookCount(sampleBooks(x).length):'Not connected')+'</small></span></div>')
const tagGuesses={'Lisbon':'Set in','Japan':'Set in','1920s':'When','Award winner':'About','Signed copy':'About'}
sections.tags=o=>sourceSeg(o)+band('Suggestions',act('Accept all',()=>{Object.assign(mapped,tagGuesses);paint()},'linkY'))+Object.keys(tagGuesses).map(v=>row(v,()=>push('tag',{v,kind:mapped[v]||tagGuesses[v]}),mapped[v]?'Filed under '+mapped[v]:'Suggested · '+tagGuesses[v])).join('')+band('About')+tagsFor(pool(),'About').map(v=>row(v,()=>push('tag',{v,kind:'About'}))).join('')
views.tag=o=>sheet(o.v,chooseSetting(o,'kind','Show in',['About','Set in','When'])+(o.kind==='Set in'?chooseSetting(o,'region','Region',['Europe','Asia','Americas','Africa','Elsewhere']):'')+band('Tagged books')+all.filter(i=>[...B(i).tags,...values(i,'Set in'),...values(i,'When')].includes(o.v)).slice(0,4).map(i=>item(i)).join(''),primary('Done',()=>{mapped[o.v]=o.kind;pop()}))
sections.translation=()=>menuLink('translateY','Translate into',()=>push('language',{keyName:'target'}),V.target)+toggle('Open when I select text',V,'auto')+chooseSetting(V,'provider','Translation service',['On device','DeepL'],v=>{if(v==='DeepL'&&!V.hasKey)push('key')})+menuLink('tagY','DeepL key',()=>push('key'),V.hasKey?'••••demo · Free · 12% of monthly quota':'No key saved')+(V.hasKey?act('Remove key',()=>{V.hasKey=false;V.provider='On device';paint()},'danger linkY'):'')+menuLink('download','Device languages',()=>has('settings')?setTab('languages'):push('languages'),V.languages.join(', '))
sections.languages=()=>{
 const android=platform==='Android'
 const rowFor=t=>{
  const installed=V.languages.includes(t),locked=installed&&(!android||t==='English')
  const action=locked?'<span class="installedY">'+I('check',16)+'Installed</span>':installed?'Remove':I('download',16)+'Download'
  return row(t,locked?null:()=>flip(V.languages,t),nativeNames[t]===t?'':nativeNames[t],'<span class="modelAction">'+action+'</span>','','languageRow')
 }
 const available=Object.keys(translations).filter(t=>!V.languages.includes(t))
 return band('On this device',V.languages.length)+V.languages.map(rowFor).join('')+hint(android?'English is included on this device.':'Remove installed languages in system Settings.')+(available.length?band('Available to download',available.length)+available.map(rowFor).join(''):'')
}
views.translation=()=>sheet('Translation',sections.translation())
views.languages=()=>sheet('Device languages',sections.languages())
views.key=o=>sheet('DeepL key',hint('Use “demo” to preview a valid key. Do not enter a real key.')+field('Sample key',o,'value','demo','password')+(o.error?'<p class="danger">Key rejected. Check the value and try again.</p>':''),primary('Check and save',()=>{if(o.value!=='demo'){o.error=true;paint();return}V.hasKey=true;V.provider='DeepL';pop()}))
const noticesY=()=>notices[+(platform==='iOS')].split('\n---\n')
sections.licenses=o=>noticesY()[0].split('\n## ').slice(1).map(text=>row(esc(text.split('\n')[0]),()=>{o.notice=text;setTab('notice')})).join('')
sections.notice=o=>'<div class="noticesY">'+esc(o.notice+'\n\n'+noticesY()[1])+'</div>'
sections.version=()=>'<div class="versionTitle">'+tools(I('stacksY',32),heading('Yabai'),over('0.1.0'))+'</div>'+toggle('Check for updates daily',V,'daily')+row('Check now',()=>push('update'),'Last checked yesterday')+row('What’s new',()=>push('updated'))
const updates={update:['Update available','Yabai 0.1.1 · 42 MB','Download','install'],install:['Downloading','18 of 42 MB','Cancel','update'],permission:['Installer permission','Android asks for permission before installing an update. This preview simulates the system dialog.','Preview permission','ready'],ready:['Ready to install','The download has been verified.','Install','installing'],installing:['Installing','Waiting for Android…','Close','updated'],updated:['What’s new','Yabai 0.1.1 · Sample release notes','Done'],checksum:['Download damaged','The downloaded file failed verification.','Download again','install'],space:['Not enough space','84 MB required · 51 MB available','Try again','update'],interrupted:['Installation cancelled','The verified download is still available.','Resume','ready'],wrongkey:['Different signing key','This update cannot replace the installed app.','Close'],notapp:['Package mismatch','This file belongs to a different app.','Close'],older:['Version mismatch','A newer build is already installed.','Close'],checkfailed:['Couldn’t check for updates','The release service is unavailable.','Try again','update'],downloadfailed:['Download stopped','18 MB of 42 MB received.','Retry','install'],installfailed:['Installation failed','The system installer could not finish.','Try again','ready'],latest:['Up to date','No newer release found.','Done']}
function updateStep(k){replace(k);if(k==='install'||k==='installing')later(1700,()=>replace(k==='install'?'permission':'updated'))}
for(const [k,[t,sub,cta,next]] of Object.entries(updates)){
 views[k]=()=>{
  const failed=['checksum','space','interrupted','wrongkey','notapp','older','checkfailed','downloadfailed','installfailed'].includes(k)
  const release=['update','updated'].includes(k)
  const iconName=failed?'restartY':['ready','updated','latest'].includes(k)?'check':'download'
  const stamp='<div class="buildStamp">'+I(iconName,19)+'Yabai '+(k==='latest'?'0.1.0':'0.1.1')+'</div>'
  const description=k==='update'?'42 MB · Android':k==='updated'?'Release notes':sub
  const notes=release?band('Reading')+hint('Turn pages more smoothly and see covers sooner when reopening a book.'):''
  const body=stamp+heading(t)+hint(description)+(k==='install'||k==='downloadfailed'?bar(43):'')+notes
  return sheet('App update',body,primary(cta,next?()=>updateStep(next):pop)+(k==='update'?act('Later',pop,'minor'):''),'releaseY'+(failed?' failedY':''))
 }
 scenes[k]=()=>{platform='Android';$('#os').value=platform;openSetting('version');push(k)}
}
for(const key of Object.keys(sections))scenes[key]=()=>openSetting(key,{last:'account',server:'Grimmory',display:'Grimmory',user:'reader',url:'https://books.example',notice:noticesY()[0].split('\n## ')[1]})
Object.assign(scenes,{settings:()=>home(3),start:()=>{connected=['Local'];rebuildRail();push('start')},addsource:()=>push('start',{add:true}),refresh:()=>openSetting('account',{syncing:true}),coverfail:()=>openSetting('cache',{cacheError:true,last:'account'}),tag:()=>{openSetting('tags');push('tag',{v:'Lisbon',kind:'Set in'})},synced:()=>{V.synced=true;openSetting('sync')},key:()=>{openSetting('translation');push('key')},badkey:()=>{openSetting('translation');push('key',{error:true})},offline:()=>{offline=true;paint()},checking:()=>{V.checking=true;paint()}})
for(const [k,status] of Object.entries({downloads:'Downloading',waiting:'Waiting',stopping:'Stopping',canceled:'Cancelled',downloaded:'Finished',clear:''}))scenes[k]=()=>{
 if(k==='downloads')job={5:'Downloading',9:'Queued',17:'Failed',3:'Finished'}
 else if(status)job[status==='Finished'?3:5]=status
 if(status==='Waiting')offline=true
 push('downloads')
}
