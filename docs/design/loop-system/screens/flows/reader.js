const modes=['Paged','Scroll'],directions=['Left to right','Right to left'],seriesPrefs={},defaults={},prefs={},paperPal=LOOP.papers
const chapterNames=['Soundings','The eastern bank','A line of lamps','The road inland','What the Ferryman Said','A map in reverse','Low water','The last house','Before the thaw','Meridian']
// One distinct excerpt per chapter keeps facing pages readable in a spread.
const prose=[
 [
  'At six each morning the harbour master lowered an iron weight into the river. Each morning I stood by the ladder, calling out the number as the knot went past his thumb.',
  'On the first Monday of December the line ran out.',
  'We tried again with a second length tied to the first. He looked over the side of the quay. A long way below us something small and bright was moving.',
  '“Get the ferryman,” he said.',
  'There were three men in the village who owned boats. I knew which one he meant.'
 ],[
  'It took us the better part of the day to get to the eastern bank. A wind from the hills kept setting us back towards the mill.',
  'At last the keel touched gravel. My brother got out first, his good shoes tied together by the laces and slung over his shoulder.',
  'I stayed with the ferryman to help him get the boat above the tide line.',
  '“How far to the station?” I asked. He pointed at the front of the boat. Someone had written a timetable there in chalk.',
  'The next train was due at dusk.'
 ],[
  'We sat quite still while the tide lifted us. On the other side of the glass, a woman in a grey coat was turning the pages of a book.',
  'The name of the town was written above her in the small, exact hand of someone I had known. I took out my pencil and began again.',
  'One by one the lamps came on along the platform. The ferryman nodded each time a fresh circle of light opened on the boards.',
  '“Seven,” he said. “That was the last one.”',
  'There was an eighth lamp. I could see its reflection trembling in the narrow strip of water between the boat and the shore.'
 ],[
  'A cart stood outside the station with a great heap of mail going inland. The driver had come down from the pass in the night.',
  'He made room for us on a sack of seed potatoes. For the first few miles we saw little of the road except the pale stones at its edge.',
  '“Does the ferryman always count the lamps?” I asked.',
  'The driver twisted round to look at me. He had a face like a walnut, with a white scar across the bridge of his nose.',
  '“He used to light them,” he said. “Before the river changed course.”'
 ],[
  'The ferryman held the boat against the wooden steps until the last of the market women had climbed ashore. Only then did he take the folded chart from my hands and open it across his knees.',
  '“There was a town here,” I said. My finger left a pale mark where the blue of the river came up to meet the road.',
  'He looked at the hills for a long time. Somewhere below us a bell rang twice, the second note so faint I might have imagined it.',
  '“There is a town here every winter. The trouble with your map is that you drew it in June.”',
  'I asked him for a clean sheet of paper.'
 ],[
  'To see the old course of the river we had to hold both charts against the window. My brother took the corners and I traced the line where the channels crossed.',
  'An island appeared between them. The ferryman had marked a single building at its southern tip.',
  'It was our station, complete with the iron canopy and the stone stairs leading down from the booking office.',
  'I turned the paper over. Through the thin linen I could read the name of the town the right way round.'
 ],[
  'By noon the sandbanks had joined. A small dog crossed first, picking its way between the puddles.',
  'The ferryman gave me a pair of tall boots. We followed the dog out beyond the last buoy, where a length of iron rail stuck up through the sand.',
  'Then we saw the sleepers, still in place beneath a thin skin of ice.',
  'My brother stood with one foot on either side of the line and looked back at the shore. “A narrow gauge,” he said.'
 ],[
  'At the end of the line we found a house. All its windows faced the water. In the kitchen a woman was putting away the breakfast things.',
  'I recognised the grey coat hanging by the stove.',
  '“You came with the ferryman,” she said. She gave us hot tea in thick white cups and asked if anyone had thought to bring the mail.',
  'On the shelf above the sink lay a row of eight glass chimneys, polished and ready for the evening.'
 ],[
  'That evening we carried the lamps out to the platform. I had counted those stairs in a dream. There were thirty of them, and a shallow place in the stone of the last where the rain collected.',
  'A little water had begun to run across it.',
  'The ferryman was waiting on the far side of the track. He took the eighth lamp and held it up to the dark.',
  'From somewhere beyond the bend in the railway a whistle answered.'
 ],[
  'We crossed the river for the last time on a train with two carriages. From my seat by the window I watched the water rise over the fields.',
  'Beyond the landing the water darkened. A string of yellow windows appeared along the bank, one by one, until I could make out the shape of the little station.',
  'The ferryman was already rowing home.',
  'In the margin of my chart, beside the date, I wrote down the hour and the height of the tide. Then I drew the town.'
 ]
]
const R=()=>find('reader'), RP=()=>prefs[R().i], isText=()=>B(R().i).format==='EPUB'
const continuous=()=>isText()?RP().layout==='Scroll':comic(R().i)&&RP().mode==='Scroll'
const mirror=()=>comic(R().i)&&RP().direction===directions[1]&&!continuous()
const spread=()=>!continuous()&&B(R().i).format!=='PDF'&&(RP().layout==='Spread'||RP().layout==='Auto'&&form===2)
function begin(i,opts={}){
 prefs[i]??={layout:'Auto',mode:(issues.includes(i)&&seriesPrefs.mode)||defaults.mode||modes[0],direction:(issues.includes(i)&&seriesPrefs.direction)||defaults.direction||directions[0],size:100,height:1.45,font:'Serif',paper:V.paper||(themes[theme].dark?'Black':'Paper')}
 const length=10
 push('reader',{i,p:pct(i)===100?1:Math.max(1,Math.round(pct(i)/10)),bars:true,scale:1,length,...opts})
}
function openReader(i,l){
 if(offline&&!local(i)&&!readyBooks.has(i))return push('errorRead',{i,reason:'timeout'})
 push('opening',{i});later(820,()=>{trail.pop();begin(i,{l})})
}
function exitReader(){
 const r=R();if(!r)return
 if(continuous())r.p=Math.min(10,r.p+(r.offset||0))
 if(r.backPage){r.p=r.backPage;r.backPage=0;paint();return}
 if(!r.finished&&r.changed){delete B(r.i).aside;B(r.i).percent=Math.min(99,r.p*10);B(r.i).spot=Math.round(B(r.i).pages*r.p/10);order=[r.i,...order.filter(i=>i!==r.i)];syncShelves();minutes[r.i]??='Time estimate unavailable';selectBook(r.i)}
 while(has('reader'))trail.pop()
 if(has('detail'))detailClose();else paint()
}
function seek(p){
 const r=R();r.p=Math.max(1,Math.min(+p,r.length));r.scale=1;r.changed=true;r.sy=0;r.offset=0;paint()
}
function turn(dx){
 const r=R(),d=dx*(mirror()?-1:1)
 if(d>0&&r.p+(spread()?1:0)>=r.length)return finishRead()
 seek(r.p+d*(spread()?2:1))
 anim(select('.leaf'),[{opacity:.64,translate:d*15+'px 0'},{opacity:1,translate:'none'}],210)
}
function finishRead(){
 const r=R();r.finished=true;delete B(r.i).aside;B(r.i).percent=100;B(r.i).spot=B(r.i).pages;syncShelves()
 push('end',{i:r.i,l:r.l})
 if(r.l&&r.l.ids.every(i=>pct(i)===100))push('listwin',{l:r.l})
}
views.opening=({i})=>'<div class="flow immersive centerY"><div>'+cover(i)+band(B(i).title)+hint(B(i).author)+'<div class="waitY"></div>'+hint('Finding your page…')+act('Back',pop,'linkY')+'</div></div>'
const reasons={broken:'The download is damaged or missing.',lost:'The original file has moved. Import it again from Files.',nopages:'There are no readable pages in this archive.',locked:'This PDF is locked or damaged.',unsupported:'This format isn’t supported. Choose EPUB, PDF, CBZ or CBR.',timeout:'Can’t reach '+source+'. Check your connection or choose a downloaded title.',signedout:'Your session has expired. Reconnect in Settings.'}
views.errorRead=({i,reason})=>{
 const title={broken:'Download damaged',lost:'File moved',locked:'Can’t unlock this PDF',unsupported:'Unsupported format',signedout:'Sign in again',nopages:'No readable pages',timeout:'Server unavailable'}[reason]
 const cta={broken:'Download again',lost:'Import again',timeout:'Try again',signedout:'Reconnect',locked:'Choose another file',unsupported:'Choose another file',nopages:'Choose another file'}[reason]
 const action=()=>{
  if(reason==='signedout')return replace('connect',{server:source})
  if(['lost','locked','unsupported','nopages'].includes(reason))return replace('files')
  offline=false;trail.pop()
  if(reason==='broken'){readyBooks.delete(i);enqueue([i],true);push('downloads')}else openReader(i)
 }
 const card='<div class="lostBook">'+cover(i)+heading(B(i).title)+hint(B(i).author+' · '+B(i).format)+'</div>'
 return pageView('Reader','<div class="setupGrid repair">'+card+'<div>'+heading(title)+hint(reasons[reason])+primary(cta,action)+act('Back to library',()=>home(),'linkY')+'</div></div>','','','fullscreen setupY')
}
function textPage(n,p){
 const text=prose[n-1].map(paragraph=>'<p>'+paragraph.replace('ferryman','<button class="wordY" '+hook(()=>push(V.auto?'translate':'selection'))+'>ferryman</button>').replace('June.”','June.”<button class="footY" '+hook(()=>push('note'))+'>12</button>')+'</p>').join('')
 const custom=p.type==='Custom'
 return '<div class="readingText" style="--measure:'+({Wide:'14%',Narrow:'4%'}[p.margin]||'8%')+';--leading:'+(custom?p.height:1.44)+';--fontY:'+(custom?p.size:100)+'%;--para:'+(['None','Small','Medium','Large'].indexOf(p.gap??'Small')*.5)+'em;--indent:'+(p.indent||0)+'em;text-align:'+(custom&&p.align==='Justify'?'justify':'left')+';font-family:'+(custom?fontCSS(p.font):'Georgia,serif')+'">'+over('Chapter '+n)+'<h2>'+(n===10&&R().backPage?'Notes':chapterNames[n-1])+'</h2>'+(n===10&&R().backPage?'<mark>12. The winter crossing follows the old channel, now dry from April to September.</mark>'+act('Back to page '+R().backPage,exitReader,'minor'):text)+'</div>'
}
function fixedPage(n,i){
 if(!comic(i))return '<div class="printY"><b>FIELD NOTES　 /　 '+pad2(n)+'</b><h2>'+B(i).title+'</h2><hr><h3>'+['The first fold','Against the grain','A long journey'][n%3]+'</h3><p>Paper remembers the direction in which it was folded. Open the sheet again and hold it up to the light.</p><blockquote>“The crease is the beginning of a map.”</blockquote><p>From the workshop above the harbour we watched the letters leave on the afternoon boat. Each carried instructions for making the next bird.</p><hr>'+B(i).author+'　·　'+n+'</div>'
 if(n===1)return '<div class="printY artPage">'+art(i)+'</div>'
 return '<div class="printY comicY"><div><b>PORT MERIDIAN　 /　 '+pad2(n)+'</b><strong>'+['23:59','00:01','00:17'][n%3]+'</strong></div><div><span>Do you hear it?</span><em>…</em></div><div><span>'+['That’s our signal.','We’re still here.','Try the old frequency.'][n%3]+'</span></div></div>'
}
function readerClick(el,e){
 if(e.target.closest('button')||getSelection().toString())return
 const r=R(),rect=el.getBoundingClientRect(),x=(e.clientX-rect.x)/rect.width,w=Math.min(.25,160/dims[form][0])
 if(r.scale===1&&!continuous()&&(x<w||x>1-w))turn(x<w?-1:1)
 else{r.bars=!r.bars;paint()}
}
// Chapters on the seek track: behind the knob in its ink, ahead of it quieter. The first chapter needs no tick.
function chapterTicks(at){
 const last=chapterNames.length-1
 return 'linear-gradient(var(--dir),'+range(last-1).map(k=>{
  const place=(k+1)/last*100+'%',tint=k+1<at?'var(--ink)':'color-mix(in srgb,var(--ink) 40%,transparent)'
  return 'transparent calc('+place+' - .75px),'+tint+' calc('+place+' - .75px) calc('+place+' + .75px),transparent calc('+place+' + .75px)'
 }).join()+')'
}
// The sample has one page per chapter. These counts stand in for its real pages.
const chapterLeft=[6,11,4,9,0,13,7,2,8,0]
views.reader=r=>{
 const b=B(r.i),p=RP(),text=isText(),pdf=b.format==='PDF',many=spread()&&r.p<10,rtl=mirror(),scroll=continuous(),tones=text?paperPal[p.paper]:['#0d0e10','#fff']
 const pages=scroll?range(11-r.p).map(k=>r.p+k):many?[r.p,r.p+1]:[r.p]
 const nums=pages.slice(0,many?2:1).join('–')+' / 10',percent=r.p*10
 const header='<div class="readerBar topY">'+icon('left',exitReader,'Leave reader')+'<div class="grow">'+b.title+'<small>'+(text?'Chapter '+r.p+' · '+chapterNames[r.p-1]:b.author)+'</small></div>'+(pdf?icon('prev',r.p>1?()=>turn(-1):null,'Previous')+icon('next',()=>turn(1),'Next'):act(text?'Aa':I('refineY'),()=>push(text?'text':'comicprefs'),'round','Reading settings'))+'</div>'
 const thumb=text?'':'<div class="thumbY" dir="'+(rtl?'rtl':'ltr')+'">'+range(10).map(k=>previewPage(k+1,r)).join('')+'</div>'
 const bottom='<div class="readerBar dockY">'+thumb+tools(icon(text?'list':'grid',()=>push(text?'chapters':'picker'),text?'Contents':'Pages'),'<b>'+percent+'%</b><input aria-label="Seek" dir="'+(rtl?'rtl':'ltr')+'" type="range" min="1" max="10" value="'+r.p+'" '+(text?'class="chaptersY" style="--ticks:'+chapterTicks(r.p)+'" ':'')+hook(el=>seek(+el.value),'change')+'><span>'+nums+'</span>',icon('check',finishRead,'Finish book'))+'</div>'
 return '<div class="flow immersive" style="--pageY:'+tones[0]+';--inkY:'+tones[1]+'"><div class="leaf '+(scroll?'continuous ':'')+(many?'spreadY ':'')+(text?'epubY ':'fixedY ')+(r.scale>1?'zoomY':'')+'" '+hook(readerClick)+'>'+ (rtl?pages.reverse():pages).map(n=>'<div class="sheetY" style="'+(!text&&r.scale>1?'min-width:'+r.scale*100+'%;height:'+r.scale*100+'%':'')+'">'+(text?textPage(n,p):fixedPage(n,r.i))+'</div>').join('')+'</div>'+(r.bars?header+bottom:!V.hideNumbers?'<div class="folioY">'+nums+(text&&!scroll?'　 ·　 '+(chapterLeft[r.p-1]?chapterLeft[r.p-1]+' left in chapter':'End of chapter'):'')+'</div>':'')+'</div>'
}
function mountReader(){
 const el=select('.leaf'),r=R();if(!el)return
 let start
 el.onpointerdown=e=>start=[e.clientX,e.clientY]
 el.onpointerup=e=>{
 if(isText()&&getSelection().toString().trim()){r.selection=getSelection().toString().trim();getSelection().removeAllRanges();push(V.auto?'translate':'selection');return}
 if(start&&Math.abs(start[0]-e.clientX)>65&&r.scale===1&&!continuous()&&(B(r.i).format!=='PDF'||platform==='iOS'))turn(Math.sign(start[0]-e.clientX))
 }
 if(!isText())el.ondblclick=()=>{r.scale=r.scale>1?1:2;r.bars=false;paint()}
 if(continuous())el.onscroll=()=>{
 const items=[...el.children],step=items.filter(x=>x.offsetTop<=el.scrollTop+el.clientHeight*.5).length-1
 r.changed=true;r.offset=Math.min(10-r.p,Math.max(0,step))
 const track=select('.dockY input')
 if(track){track.value=r.p+r.offset;rangePaint(track);track.previousElementSibling.textContent=(r.p+r.offset)*10+'%';track.nextElementSibling.textContent=track.value+' / 10'}
 }
 if(!isText()&&RP().fit&&RP().fit!=='Screen'&&!continuous())el.dataset.fit=RP().fit
 const active=select('.thumbY .currentY');if(active)active.parentNode.scrollLeft=active.offsetLeft-active.parentNode.clientWidth/2
}
function previewPage(n,r){return act('<div class="miniY">'+fixedPage(n,r.i)+'</div>'+n,()=>{if(has('picker'))trail.pop();seek(n)},'previewY '+(n===r.p?'currentY':''),'Page '+n)}
views.picker=()=>sheet('Pages','<div class="pagegridY">'+range(10).map(k=>previewPage(k+1,R())).join('')+'</div>',hint('Page '+R().p+' of 10 · '+R().p*10+'%'),'startY')
views.chapters=()=>{
 const r=R()
 return sheet('Contents',bookLabel(r.i,'Chapter '+r.p+' of '+chapterNames.length)+chapterNames.map((x,k)=>pressed(act('<small>'+pad2(k+1)+'</small><span class="grow">'+x+'</span>'+(k+1===r.p?I('book',19):''),()=>{trail.pop();seek(k+1)},'chapterLink',x),k+1===r.p)).join(''),'','startY contentsY')
}
const fontNames=['Serif','Sans','Monospace','OpenDyslexic','AccessibleDfA','iA Writer Duospace','Atkinson Hyperlegible','Literata','Source Serif 4','Libre Baskerville','Crimson Pro','Cormorant Garamond','Merriweather']
const fontCSS=n=>n==='Crimson Pro'?'Crimson':n==='Sans'?'Manrope':n==='Monospace'?'monospace':n+', Georgia,serif'
views.fonts=()=>sheet('Font',fontNames.map(n=>pressed(act('<span style="font:500 27px '+fontCSS(n)+'">Aa</span><span class="grow">'+n+'</span>'+(RP().font===n?I('check',19):''),()=>{RP().font=n;RP().type='Custom';pop()},'fontChoice',n),RP().font===n)).join(''),'','fontList')
function typeSlider(p,key,title,min,max,step){
 const size=key==='size',text=v=>size?v+'%':Number(v).toFixed(2)
 const caption='<span>'+title+'</span><b>'+text(p[key])+'</b>'
 const sync=el=>{
   rangePaint(el)
   p[key]=+el.value
   $('b',el.closest('.typeSlider')).textContent=text(p[key])
   $$('.readingText',D2()).forEach(node=>node.style.setProperty(size?'--fontY':'--leading',size?text(p[key]):p[key]))
 }
 const adjust=v=>act(I(v>0?'plus':'minusY',16),()=>{p[key]=Math.max(min,Math.min(max,+(p[key]+step*v).toFixed(2)));paint()},'round',(v>0?'Increase ':'Decrease ')+title)
 return '<div class="typeSlider"><div>'+caption+'</div>'+tools(adjust(-1),'<input aria-label="'+title+'" type="range" min="'+min+'" max="'+max+'" step="'+step+'" value="'+p[key]+'" '+hook(sync,'input')+'>',adjust(1))+'</div>'
}
function diagramChoices(p,key,title,options,paths){
 return '<div class="diagramSet"><h3>'+title+'</h3><div role="group" aria-label="'+title+'">'+options.map((v,k)=>pressed(act('<svg aria-hidden="true" viewBox="0 0 46 36" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><path d="'+paths[k]+'"/></svg><span>'+v+'</span>',()=>{p[key]=v;paint()},'',v),v===(p[key]??options[0]))).join('')+'</div></div>'
}
const pageDrawings=['M12 4H34V32H12ZM17 24L23 11L29 24M19 20H27','M12 1V13H34V1M12 35V23H34V35M23 7V28M19 24L23 28L27 24','M12 4H34V32H12ZM17 11H29M17 16H29M17 21H25','M4 5H42V31H4ZM23 5V31M9 12H18M9 17H18M28 12H37M28 17H37']
function pageLayouts(p,comic=false){
 const opts=comic?['Auto','Single','Spread']:['Auto','Scroll','Page','Spread']
 return diagramChoices(p,'layout','Pages',opts,comic?[pageDrawings[0],...pageDrawings.slice(2)]:pageDrawings)
}
const numbers=()=>toggle('Hide page numbers',V,'hideNumbers')
const turnStyle=p=>chooseSetting(p,'turn','Page turn',['Slide','Curl'])
function readingPanel(content){
 return sheet('Reading settings',content,'','readerTool',pop,true)
}
views.text=o=>{
 const p=RP(),tab=o.tab||'Text'
 const tabs=seg(['Text','Spacing','Page','Layout'],tab,t=>{o.tab=t;paint();select('.readerTool .roll').scrollTop=0})
 let body=''
 if(tab==='Text'){
  body=seg(['Book’s own','Custom'],p.type||'Book’s own',x=>{p.type=x;paint()},'Typography').replace('class="segments"','class="typeSource"')
  body+=p.type==='Custom'?act('<span class="grow">Font</span><b style="font-family:'+fontCSS(p.font)+'">'+p.font+'</b>'+I('right',16),()=>push('fonts'),'fontRow')+typeSlider(p,'size','Text size',50,200,5)+typeSlider(p,'height','Line height',1.1,2.2,.05)+chooseSetting(p,'align','Alignment',['Auto','Left','Justify']):hint('The publisher sets the typeface, size and line height. Choose Custom to adjust them for this book.')
 }else if(tab==='Spacing'){
  const paths=[10,5,15].map(a=>'M2 3H44V33H2Z'+[9,15,21,27].map(y=>'M'+a+' '+y+'H'+(46-a)).join(''))
  body=diagramChoices(p,'margin','Margins',['Normal','Narrow','Wide'],paths)+chooseSetting(p,'gap','Paragraph spacing',['Small','None','Medium','Large'])+chooseSetting(p,'indent','First line indent · em',['0','1','2','3'])
 }else if(tab==='Page'){
  body='<div class="pageSamples">'+Object.entries(paperPal).map(([v,c])=>pressed(act('<span style="color:'+c[1]+';background:'+c[0]+'">Aa</span>'+v,()=>{p.paper=V.paper=v;paint()},'paperSample',v),p.paper===v)).join('')+'</div>'+numbers()
 }else body=pageLayouts(p)+(continuous()?hint('Scroll through chapters without page turns.'):turnStyle(p))
 return readingPanel(tabs+body)
}
views.comicprefs=o=>{
 const p=RP(),tab=o.tab||'Reading'
 const tabs=seg(['Reading','Display'],tab,x=>{o.tab=x;paint()})
 const layout=chooseSetting(p,'mode','Layout',modes)+chooseSetting(p,'direction','Direction',directions)
 const page=continuous()?hint('Scroll vertically through the issue. Switch to Paged for spreads and page turns.'):pageLayouts(p,true)
 const display=(continuous()?hint('Page turns and fit are available in Paged mode.'):chooseSetting(p,'fit','Fit',['Screen','Width','Height'])+turnStyle(p))+numbers()
 return readingPanel(tabs+(tab==='Reading'?layout+page:display))
}
views.note=()=>sheet('Note 12','<p class="synopsis">The winter crossing follows the old channel, now dry from April to September.</p>',primary('Go to note',()=>{R().backPage=R().p;trail.pop();seek(10)}),'noteY')
views.selection=()=>sheet('Selected text','<p class="synopsis">'+esc(R().selection||'ferryman')+'</p>',tools(act('Copy',()=>{pop();toast('Selection copied · preview')},'minor'),primary('Translate',()=>replace('translate'))),'noteY')
const nativeNames={French:'Français',English:'English',Spanish:'Español',German:'Deutsch',Italian:'Italiano',Russian:'Русский',Japanese:'日本語'}
const translations={French:'passeur',English:'ferryman',Spanish:'barquero',German:'Fährmann',Italian:'traghettatore',Russian:'паромщик',Japanese:'渡し守'}
V.target='French';V.from='English';V.languages=['English','French'];V.provider='On device'
views.translate=o=>{
 const mode=o.mode||(!V.languages.includes(V.target)&&V.provider==='On device'?'model':'')
 const pick=(label,keyName)=>act(label+I('down',15),()=>push('language',{keyName}),'linkY')
 const content='<div class="languagePair">'+pick(V.from,'from')+icon('swap',()=>{[V.target,V.from]=[V.from,V.target];paint()},'Swap')+pick(V.target,'target')+'</div>'+hint(esc(R().selection||translations[V.from]))
 let result=mode==='model'?empty('Download '+V.target+'?',platform==='iOS'?'Confirm the download in the system prompt.':'About 30 MB. Once downloaded, this language works offline.','Download',()=>{o.mode='working';paint();later(950,()=>{V.languages.push(V.target);o.mode='';paint()})}):mode==='working'?bar(62):mode==='transfail'?empty('Translation unavailable','The language download was interrupted.','Try again',()=>{o.mode='model';paint()}):'<div class="translationWord">'+heading(translations[V.target])+'</div>'+hint(mode==='fallback'?'DeepL quota reached · Translated on this device':'Translated · '+V.provider)+(V.target==='French'?band('In this sentence')+'<p class="synopsis">Le passeur maintint le bateau contre les marches en bois.</p>':'')+row('Provider',()=>push('translation'),V.provider)
 return sheet('Translation',content+result,mode&&mode!=='fallback'?'':tools(act('Copy',()=>toast('Translation copied · preview'),'minor'),act((o.full?'Open in…':'Open full')+I('diagonal',17),()=>{if(o.full)return push('shareY');o.full=true;paint()},'linkY')),o.full?'':'noteY')
}
views.language=o=>{
 const options=Object.keys(translations).filter(v=>normalize(v+' '+nativeNames[v]).includes(normalize(o.q||'')))
 const list=installed=>options.filter(v=>V.languages.includes(v)===installed)
 const group=installed=>list(installed).length?band(installed?'On device':'Available to download')+list(installed).map(v=>check(v,V[o.keyName]===v,()=>{V[o.keyName]=v;pop()},v===nativeNames[v]?'':nativeNames[v])).join(''):''
 return sheet('Choose language',field('Search',o,'q','Language','search',true)+(options.length?group(true)+group(false):hint('No matching languages. Try a different name.')))
}
views.end=({i,l})=>{
 const a=l?.ids||siblings(i),next=a.slice(a.indexOf(i)+1).find(k=>pct(k)!==100)
 return sheet('Finished',item(i,()=>detail(i),B(i).author)+reviewBox(i)+(next?band('Up next in '+esc(l?.name||B(i).series))+item(next,()=>{trail.length=0;openReader(next,l)}):''), (next?primary('Read next',()=>{trail.length=0;openReader(next,l)}):'')+act(l?'Back to list':'Back to library',()=>{if(l){home(1);openList(l)}else home()},'minor'),'finishY')
}
Object.assign(scenes,{opening:()=>push('opening',{i:5}),epub:()=>begin(5,{bars:false,p:5}),chrome:()=>begin(5),pdf:()=>begin(7),zoomed:()=>begin(7,{scale:2,bars:false}),cbz:()=>begin(6,{p:2}),cbr:()=>{begin(12,{p:2});RP().mode='Scroll';paint()},rtl:()=>{begin(6,{p:2});RP().direction=directions[1];paint()},scroll:()=>{begin(5);RP().layout='Scroll';paint()},endnote:()=>begin(5,{p:10,backPage:3}),end:()=>{begin(5,{p:10});push('end',{i:5})}})
for(let k of ['chapters','fonts','selection','note','translate','comicprefs','picker','text','spacing','layout','paper','fallback','model','transfail','language'])scenes[k]=()=>{
 begin(['comicprefs','picker'].includes(k)?6:5,{p:3})
 if(['text','spacing','layout','paper','fonts'].includes(k)){RP().type='Custom';push('text',{tab:({spacing:'Spacing',layout:'Layout',paper:'Page'})[k]||'Text'});if(k==='fonts')push('fonts')}
 else if(['model','transfail','fallback','language'].includes(k)){if(k==='model')V.target='Italian';push('translate',{mode:k});if(k==='language')push('language',{keyName:'target'})}
 else push(k)
}
for(const reason of Object.keys(reasons))scenes[reason]=()=>push('errorRead',{reason,i:reason==='nopages'?12:reason==='lost'||reason==='locked'?7:5})
views.shareY=()=>sheet('Open in…',hint('System share preview')+heading(translations[V.target])+row('Copy translation',()=>{pop();toast('Copied · preview')})+row('Notes',()=>{pop();toast('Notes handoff · preview')}))
Object.assign(scenes,{share:()=>{scenes.translate();push('shareY')},full:()=>{begin(5);push('translate',{full:true})},signIn:()=>openSetting('kavita',{server:'Kavita'}),shelfSort:()=>{scenes.shelf();push('shelfSort',{prefs:shelfPrefs['In progress'],k:'In progress'})},listSort:()=>{scenes.manual();push('listSort',{l:manual})},move:()=>{scenes.edit();push('move',{d:top().d,k:1})},bulk:()=>{scenes.select();push('bulk',{ids:top().ids})},resetlog:()=>{scenes.review();select('#flows .roll .danger').click()},changeRule:()=>{scenes.smart();push('rule',{d:top().draft})},placeSort:()=>{scenes.placeLists();push('placeSort',{parent:top()})}})

