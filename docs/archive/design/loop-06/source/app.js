

const books=DATA_HERE;
HELPERS_HERE
Object.assign(icons,{download:'M12 3v12m-5-5 5 5 5-5M4 16v4h16v-4',cloud:'M7 18h11a4 4 0 0 0 0-8 6 6 0 0 0-12-1 4.5 4.5 0 0 0 1 9',more:'M5 12h.2M12 12h.2M19 12h.2',filter:'M3 6h18M6 12h12M10 18h4',sort:'M4 7h3m4 0h9M4 17h9m4 0h3M7 7a2 2 0 1 0 4 0 2 2 0 1 0-4 0m6 10a2 2 0 1 0 4 0 2 2 0 1 0-4 0',history:'M4 5v5h5M4 10a8.5 8.5 0 1 1 1 8m7-11v5l3 2',gear:'M10 2h4l.6 3.1 2.4 1.4 3-.8 2 3.4-2.4 2.2v2.2l2.2 1.9-2 3.3-3-.8-2.3 1.4L14 22h-4l-.6-2.9L7 17.7l-3 .8-2-3.4 2.2-2v-2.4L2 8.8l2-3.4 3 .9L9.4 5ZM9 12a3 3 0 1 0 6 0 3 3 0 1 0-6 0',expand:'M4 10V4h6m4 0h6v6m0 4v6h-6m-4 0H4v-6',collapse:'M10 4v6H4m16 0h-6V4M4 14h6v6m4 0v-6h6'})
const $=(q,d=document)=>d.querySelector(q),$$=(q,d=document)=>Array.from(d.querySelectorAll(q)),M=[0,0],themes=[{"id":"Graphite","name":"Graphite","dark":true,"primary":"#B7C7D9","onPrimary":"#223244","primaryContainer":"#33475E","onPrimaryContainer":"#D6E4F5","secondary":"#C4CFD8","onSecondary":"#29333B","secondaryContainer":"#3F4A54","onSecondaryContainer":"#E0E8EF","tertiary":"#E4B8A7","onTertiary":"#4A2B20","tertiaryContainer":"#664134","onTertiaryContainer":"#FFDBCE","error":"#FFB4AB","onError":"#690005","errorContainer":"#93000A","onErrorContainer":"#FFDAD6","background":"#101214","onBackground":"#E7EAEE","surface":"#171A1D","onSurface":"#E7EAEE","surfaceDim":"#101214","surfaceBright":"#363A3F","surfaceContainerLowest":"#0B0D0F","surfaceContainerLow":"#1D2125","surfaceContainer":"#252A2F","surfaceContainerHigh":"#30363C","surfaceContainerHighest":"#3C434A","surfaceVariant":"#454B52","onSurfaceVariant":"#C8D0D8","outline":"#98A2AD","outlineVariant":"#4E5660","inverseSurface":"#E1E5EA","inverseOnSurface":"#262A2E","inversePrimary":"#405F7A","scrim":"#000000"},{"id":"OledReader","name":"OLED Reader","dark":true,"primary":"#B9C7FF","onPrimary":"#202A55","primaryContainer":"#303A68","onPrimaryContainer":"#E0E5FF","secondary":"#BFC6D8","onSecondary":"#292E3A","secondaryContainer":"#3F4552","onSecondaryContainer":"#DDE3F2","tertiary":"#E5B8C8","onTertiary":"#462534","tertiaryContainer":"#603B4A","onTertiaryContainer":"#FFD9E6","error":"#FFB4AB","onError":"#690005","errorContainer":"#93000A","onErrorContainer":"#FFDAD6","background":"#000000","onBackground":"#E7EAF2","surface":"#08090B","onSurface":"#E7EAF2","surfaceDim":"#000000","surfaceBright":"#2A2D33","surfaceContainerLowest":"#000000","surfaceContainerLow":"#0C0E12","surfaceContainer":"#14171D","surfaceContainerHigh":"#20242C","surfaceContainerHighest":"#2D323B","surfaceVariant":"#3E4654","onSurfaceVariant":"#C4CAD6","outline":"#8D96A6","outlineVariant":"#3E4654","inverseSurface":"#E4E7EF","inverseOnSurface":"#1C1F26","inversePrimary":"#4B5D9E","scrim":"#000000"},{"id":"HighContrast","name":"High Contrast","dark":true,"primary":"#FFFFFF","onPrimary":"#111111","primaryContainer":"#FFFFFF","onPrimaryContainer":"#000000","secondary":"#FFD166","onSecondary":"#201600","secondaryContainer":"#5C4300","onSecondaryContainer":"#FFE7A3","tertiary":"#82D4FF","onTertiary":"#001F2D","tertiaryContainer":"#004D68","onTertiaryContainer":"#C2EFFF","error":"#FFB4AB","onError":"#690005","errorContainer":"#93000A","onErrorContainer":"#FFDAD6","background":"#000000","onBackground":"#FFFFFF","surface":"#0C0C0C","onSurface":"#FFFFFF","surfaceDim":"#000000","surfaceBright":"#3A3A3A","surfaceContainerLowest":"#000000","surfaceContainerLow":"#121212","surfaceContainer":"#1F1F1F","surfaceContainerHigh":"#2C2C2C","surfaceContainerHighest":"#3A3A3A","surfaceVariant":"#4E4E4E","onSurfaceVariant":"#ECECEC","outline":"#FFFFFF","outlineVariant":"#777777","inverseSurface":"#FFFFFF","inverseOnSurface":"#000000","inversePrimary":"#000000","scrim":"#000000"},{"id":"CrimsonCourt","name":"Crimson Court","dark":true,"primary":"#FF6B86","onPrimary":"#4B0015","primaryContainer":"#7F1C35","onPrimaryContainer":"#FFD9E0","secondary":"#E8C276","onSecondary":"#3A2900","secondaryContainer":"#594000","onSecondaryContainer":"#FFE4A7","tertiary":"#C8B6FF","onTertiary":"#30185F","tertiaryContainer":"#4A3279","onTertiaryContainer":"#E7DDFF","error":"#FFB4AB","onError":"#690005","errorContainer":"#93000A","onErrorContainer":"#FFDAD6","background":"#280C19","onBackground":"#FBE6EC","surface":"#2E101D","onSurface":"#FBE6EC","surfaceDim":"#280C19","surfaceBright":"#562A3E","surfaceContainerLowest":"#10040A","surfaceContainerLow":"#30121F","surfaceContainer":"#381626","surfaceContainerHigh":"#451B2F","surfaceContainerHighest":"#512238","surfaceVariant":"#5E2E40","onSurfaceVariant":"#E7B4C3","outline":"#C47A8D","outlineVariant":"#6E3048","inverseSurface":"#F8E8EE","inverseOnSurface":"#381626","inversePrimary":"#A1304A","scrim":"#000000"},{"id":"Terminal95","name":"Terminal 95","dark":true,"primary":"#7CFF8A","onPrimary":"#003910","primaryContainer":"#0E5A26","onPrimaryContainer":"#C8FFD0","secondary":"#FFD166","onSecondary":"#3A2800","secondaryContainer":"#5A4000","onSecondaryContainer":"#FFE8A6","tertiary":"#6DE7FF","onTertiary":"#003640","tertiaryContainer":"#005462","onTertiaryContainer":"#B9F4FF","error":"#FFB4AB","onError":"#690005","errorContainer":"#93000A","onErrorContainer":"#FFDAD6","background":"#041D0E","onBackground":"#CFF7D6","surface":"#07210F","onSurface":"#CFF7D6","surfaceDim":"#041D0E","surfaceBright":"#1E4029","surfaceContainerLowest":"#010803","surfaceContainerLow":"#0A2513","surfaceContainer":"#0E2C18","surfaceContainerHigh":"#13361F","surfaceContainerHighest":"#1A4128","surfaceVariant":"#1D4029","onSurfaceVariant":"#8FD49C","outline":"#5CE486","outlineVariant":"#1F5A31","inverseSurface":"#E4F8E7","inverseOnSurface":"#0E2C18","inversePrimary":"#006D29","scrim":"#000000"},{"id":"VhsNight","name":"VHS Night","dark":true,"primary":"#7FE6F2","onPrimary":"#052F35","primaryContainer":"#1E5360","onPrimaryContainer":"#C5F7FC","secondary":"#FF5CA8","onSecondary":"#5A0030","secondaryContainer":"#85205A","onSecondaryContainer":"#FFD9EA","tertiary":"#E1D7BA","onTertiary":"#363017","tertiaryContainer":"#4F472C","onTertiaryContainer":"#FEEFCB","error":"#FFB4AB","onError":"#690005","errorContainer":"#93000A","onErrorContainer":"#FFDAD6","background":"#16102F","onBackground":"#F0ECFF","surface":"#1C1538","onSurface":"#F0ECFF","surfaceDim":"#16102F","surfaceBright":"#3D3566","surfaceContainerLowest":"#0A0718","surfaceContainerLow":"#1E173C","surfaceContainer":"#241C46","surfaceContainerHigh":"#2D2456","surfaceContainerHighest":"#372D64","surfaceVariant":"#443A70","onSurfaceVariant":"#C2B8E6","outline":"#9B94C2","outlineVariant":"#4A3F78","inverseSurface":"#ECEAF4","inverseOnSurface":"#2D2456","inversePrimary":"#006874","scrim":"#000000"},{"id":"Blueprint","name":"Blueprint","dark":true,"primary":"#9BE7FF","onPrimary":"#003544","primaryContainer":"#0E6584","onPrimaryContainer":"#D2F6FF","secondary":"#FFC857","onSecondary":"#3E2D00","secondaryContainer":"#5E4300","onSecondaryContainer":"#FFE3A1","tertiary":"#B8D8FF","onTertiary":"#173351","tertiaryContainer":"#2F4A69","onTertiaryContainer":"#D7E9FF","error":"#FFB4AB","onError":"#690005","errorContainer":"#93000A","onErrorContainer":"#FFDAD6","background":"#0B2A4D","onBackground":"#EDF6FF","surface":"#0F3159","onSurface":"#EDF6FF","surfaceDim":"#0B2A4D","surfaceBright":"#2F5582","surfaceContainerLowest":"#051A33","surfaceContainerLow":"#0F335C","surfaceContainer":"#123A66","surfaceContainerHigh":"#1A4574","surfaceContainerHighest":"#23517F","surfaceVariant":"#2E5683","onSurfaceVariant":"#AED0EE","outline":"#8BCBE0","outlineVariant":"#3F72A0","inverseSurface":"#E5F3FF","inverseOnSurface":"#173047","inversePrimary":"#00687F","scrim":"#000000"},{"id":"Light","name":"Paper","dark":false,"primary":"#405F6B","onPrimary":"#FFFFFF","primaryContainer":"#D3E7EF","onPrimaryContainer":"#09232D","secondary":"#476A53","onSecondary":"#FFFFFF","secondaryContainer":"#CDEBDA","onSecondaryContainer":"#072111","tertiary":"#86504E","onTertiary":"#FFFFFF","tertiaryContainer":"#FFDAD7","onTertiaryContainer":"#34100F","error":"#BA1A1A","onError":"#FFFFFF","errorContainer":"#FFDAD6","onErrorContainer":"#410002","background":"#FFF8F0","onBackground":"#1B1C1F","surface":"#FFFBF7","onSurface":"#1B1C1F","surfaceDim":"#E3D7CA","surfaceBright":"#FFFBF7","surfaceContainerLowest":"#FFFFFF","surfaceContainerLow":"#FFF3E7","surfaceContainer":"#F7EBDE","surfaceContainerHigh":"#F0E3D6","surfaceContainerHighest":"#E8DCCF","surfaceVariant":"#EDE4D9","onSurfaceVariant":"#514941","outline":"#82766B","outlineVariant":"#D2C8BC","inverseSurface":"#303033","inverseOnSurface":"#F3EFEA","inversePrimary":"#AFCBD4","scrim":"#1B1C1F"},{"id":"SepiaReading","name":"Sepia Reading","dark":false,"primary":"#665037","onPrimary":"#FFFFFF","primaryContainer":"#ECD8BC","onPrimaryContainer":"#241A0D","secondary":"#5F5941","onSecondary":"#FFFFFF","secondaryContainer":"#E7DDBF","onSecondaryContainer":"#1F1C0D","tertiary":"#7B4E3F","onTertiary":"#FFFFFF","tertiaryContainer":"#FFDBCF","onTertiaryContainer":"#321207","error":"#BA1A1A","onError":"#FFFFFF","errorContainer":"#FFDAD6","onErrorContainer":"#410002","background":"#F7EBD8","onBackground":"#211A12","surface":"#FFF7EA","onSurface":"#211A12","surfaceDim":"#DACDB9","surfaceBright":"#FFF8EF","surfaceContainerLowest":"#FFFFFF","surfaceContainerLow":"#FDF0DD","surfaceContainer":"#F4E5CE","surfaceContainerHigh":"#EAD9C0","surfaceContainerHighest":"#E0CEB3","surfaceVariant":"#E8DDCC","onSurfaceVariant":"#50483B","outline":"#807464","outlineVariant":"#D0C3B0","inverseSurface":"#362F24","inverseOnSurface":"#FBEEDA","inversePrimary":"#DCC5A5","scrim":"#1D160F"},{"id":"PanelPop","name":"Panel Pop","dark":false,"primary":"#006E8F","onPrimary":"#FFFFFF","primaryContainer":"#C8F1FF","onPrimaryContainer":"#001F29","secondary":"#C8176B","onSecondary":"#FFFFFF","secondaryContainer":"#FFD8E8","onSecondaryContainer":"#3F001C","tertiary":"#8A6500","onTertiary":"#FFFFFF","tertiaryContainer":"#FFE27A","onTertiaryContainer":"#2A2000","error":"#BA1A1A","onError":"#FFFFFF","errorContainer":"#FFDAD6","onErrorContainer":"#410002","background":"#FFFDF6","onBackground":"#15171C","surface":"#FFFFFF","onSurface":"#15171C","surfaceDim":"#D7DFEA","surfaceBright":"#FFFFFF","surfaceContainerLowest":"#FFFFFF","surfaceContainerLow":"#EFF9FF","surfaceContainer":"#FFF1F6","surfaceContainerHigh":"#FFF4BF","surfaceContainerHighest":"#E1F1FF","surfaceVariant":"#DEE7F5","onSurfaceVariant":"#344252","outline":"#3B4758","outlineVariant":"#A9B7C9","inverseSurface":"#20232A","inverseOnSurface":"#F4F7FF","inversePrimary":"#7AD9FF","scrim":"#000000"},{"id":"DetectiveFile","name":"Detective File","dark":false,"primary":"#233D5A","onPrimary":"#FFFFFF","primaryContainer":"#C7D5E8","onPrimaryContainer":"#0B2038","secondary":"#8E2219","onSecondary":"#FFFFFF","secondaryContainer":"#FFDAD5","onSecondaryContainer":"#410002","tertiary":"#8A6B2F","onTertiary":"#FFFFFF","tertiaryContainer":"#FFDEA0","onTertiaryContainer":"#2C2000","error":"#BA1A1A","onError":"#FFFFFF","errorContainer":"#FFDAD6","onErrorContainer":"#410002","background":"#E2C68A","onBackground":"#2A1F0E","surface":"#F3E2BC","onSurface":"#2A1F0E","surfaceDim":"#D2B678","surfaceBright":"#FFF2D2","surfaceContainerLowest":"#FFF6DA","surfaceContainerLow":"#F6E6C0","surfaceContainer":"#F0DDB0","surfaceContainerHigh":"#F7EACB","surfaceContainerHighest":"#EBD6A8","surfaceVariant":"#E6D2A8","onSurfaceVariant":"#5A4628","outline":"#786B52","outlineVariant":"#B89E6A","inverseSurface":"#382F20","inverseOnSurface":"#FCECC7","inversePrimary":"#A8C8EA","scrim":"#1D160F"}]
let counter=0
let shelfIds=[3,20,4,17,9,23,30],done=all.filter(i=>pct(i)===100),order=[5,...shelfIds,...all.filter(i=>!reading.includes(i))],states=M.map(()=>({finished:false,filter:0,sort:0})),F=['All titles','In progress','Finished','Unread'],S=['Last read','Title','Author']
let reduced=matchMedia('(prefers-reduced-motion: reduce)').matches,paused=reduced,one=0,devices=[],time=0,last=0,playing=false,elapsed=0,manual=false,prev=-1
const D=n=>devices[n-1],get=(n,sel)=>$(sel,D(n))
const ico=(k,cmd,l)=>btn(I(k,k==='more'?23:20),cmd,'',l)
const libraryIcons={
 home:'M3 4h3v16H3ZM9 4h3v16H9ZM14.5 5l3-.8 4 15-3 .8Z',
 download:'M12 3v12m-5-5 5 5 5-5M4 16v2a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-2',
 list:'M9 6h12M9 12h12M9 18h12M3.3 6a.6.6 0 1 1 1.2 0 .6.6 0 1 1-1.2 0m0 6a.6.6 0 1 1 1.2 0 .6.6 0 1 1-1.2 0m0 6a.6.6 0 1 1 1.2 0 .6.6 0 1 1-1.2 0',
 history:'M3.5 8.5a9.3 9.3 0 1 1-.2 6.5M2 4v5h5m5-2v5l3.5 2',
 filter:'M2 12a10 10 0 1 0 20 0 10 10 0 1 0-20 0M6.5 9h11m-9 3h7m-5 3h3',
 sort:'M8 20V4m-5 5 5-5 5 5m3-5v16m-5-5 5 5 5-5',
 order:'M7 9l5-5 5 5M7 15l5 5 5-5',
 gear:'M10 2h4l.7 2.4 2 .8 2.3-1.1L21 6l-1 2.3.8 2L23 11v2l-2.2.7-.8 2 1 2.3-2 2-2.3-1.1-2 .8L14 22h-4l-.7-2.3-2-.8L5 20l-2-2 1.1-2.3-.8-2L1 13v-2l2.3-.7.8-2L3 6l2-1.9 2.3 1.1 2-.8ZM8.1 12a3.9 3.9 0 1 0 7.8 0 3.9 3.9 0 1 0-7.8 0'
}
Object.assign(icons,libraryIcons)
function updateActions(){
 const so=select('.titlebar button:last-child'),fil=select('.titlebar button:first-child'),s=states[1]
 so.innerHTML=I(config[3]===0?'order':'sort',18)+S[s.sort]
 so.title='Sort by '+S[s.sort]+(form===2?' · Cover size '+sizes5[zoom]:'');fil.title='Filters · '+F[s.filter]
 so.setAttribute('aria-label',so.title);fil.setAttribute('aria-label',fil.title);so.classList.toggle('chosen',!!s.sort)
select('.context').innerHTML=(s.filter?btn(F[s.filter]+' ×',"choose(2,'filter',0)",'','Remove '+F[s.filter]+' filter'):'')+(s.sort?btn('By '+S[s.sort]+' ×',"choose(2,'sort',0)",'','Restore last read order'):'')
}
const config=[2,1,3,2,2],positions={}, dims=[[390,844],[960,1280],[1280,800]]
let form=location.hash.includes('phone')?0:location.hash.includes('portrait')?1:2
const startScreen=location.hash.includes('journal')?2:0
let screenId=-1
function decorate(){tablet();select('.scroller').insertAdjacentHTML('beforeend','<div class="sideTitle">Continue reading'+ico('more','details(2,current)','Current book details')+'</div>');
 const d=D2()
 ;['top','tabs','cards','actions','nav'].forEach((a,i)=>d.dataset[a]=config[i])
 $$('nav button',d).forEach(el=>{el.title=el.textContent;el.setAttribute('aria-label',el.textContent)})
 const grid=select('.grid');grid.insertAdjacentHTML('beforebegin','<div class="context"></div>')
 const wrap=document.createElement('div')
 wrap.className='shelfwrap'
 select('.tabs').before(wrap);wrap.append(select('.tabs'),select('.shelf'))
 select('.mast').insertAdjacentHTML('afterend','<section class="journal" aria-label="Reading journal"></section>')
 $('#current').insertAdjacentHTML('beforeend','<option value="-1">Missing cover</option>')
}
function changeBook(v){selectBook(+v<0?current:+v,+v<0,true).then(()=>{if(+v<0)$('#current').value=-1})}
function go(k){
 const d=D2()
 dismiss(2)
 if(k===screenId){select(k===0?'.scroller':'.journal').scrollTo({top:0,behavior:paused?'instant':'smooth'});return}
 screenId=k;highlightNav()
 d.dataset.screen=k===0?'library':'journal'
 $$('.screens button').forEach((el,i)=>el.setAttribute('aria-pressed',i===k/2))
 $$('nav button',d).forEach((el,i)=>{if(i===k)el.setAttribute('aria-current','page');else el.removeAttribute('aria-current')})
 document.body.classList.toggle('inJournal',k===2);if(k===2)observeCards()
 resize()
 anim(select(k===0?'.scroller':'.journal'),[{opacity:.4},{opacity:1}],220)
}
function size(i){
 if(window.ready&&i!==form){dismiss(2);if(!i){searchOpen=false;term='';select('.barsearch input').value='';dock=false}}
 form=i;const d=D2();if(window.ready)catalog(2)
 d.classList.toggle('pad',!!i)
 d.classList.toggle('wide',i===2)
 d.classList.toggle('tall',i===1)
 d.classList.toggle('phone',!i)
 $$('.sizes button').forEach((el,k)=>el.setAttribute('aria-pressed',k===i))
 applyLayout();resize();if(screenId===2)observeCards()
}
function resize(){
 let d=D2(),h=d.parentNode,[w,v]=dims[form],maxW=innerWidth-(innerWidth<=550?10:48),maxH=innerHeight-$('aside').offsetHeight-54
 const sc=Math.min(maxW/w,Math.max(275,maxH)/v,form===0?1.12:1)
 d.style.transform='scale('+sc+')';d.style.width=w+'px';d.style.height=v+'px'
 h.style.width=w*sc+'px';h.style.height=v*sc+'px';h.style.borderRadius=(form===0?46:26)*sc+'px'
 fit(2)
}

const months='January February March April May June July August September October November December'.split(' ')
const short=m=>months[m].slice(0,3),sum=(a,fn=x=>x)=>a.reduce((s,x)=>s+fn(x),0),fmt=x=>x.toLocaleString('en-US')
const timeText=n=>n<60?n+' min':Math.floor(n/60)+' h'+(n%60?' '+n%60+' min':'')
const range=n=>Array.from({length:n},(_,i)=>i),clock=h=>String(h).padStart(2,'0')+':00'
const moName=m=>months[m]+' 2026',journalScores={},reviews={}
let period=11,annual=location.hash.includes('year'),j,activeHour=-1,allRead=false
const finishedByMonth=[[],[1],[],[2],[11],[],[13],[14],[18],[19,21],[27,29,31],[15]]
function daysOf(m){
 const l=new Date(2026,m+1,0).getDate(),days=[],last=m===11?12:l
 const complete=finishedByMonth[m]
 const bookset=[4,20,3,5,17,9,23,30]
 for(let d=1;d<=l;d++){
 let t=0,p=0,id=bookset[(d+m)%bookset.length],h=0,finished=0
 if(m===11&&d<=12){
 t=[104,43,189,92,70,133,109,88,54,112,83,63][d-1]
 p=[76,55,183,124,80,62,81,104,68,124,92,63][d-1]
 id=[15,4,20,4,3,15,15,5,3,4,20,5][d-1]
 h=[0,11,1,2,23,16,1,0,10,2,16,23][d-1]
 if(d===7)finished=15
 }else if(m<11){
 const index=[7,16,26].indexOf(d)
 if(index>=0&&complete[index])finished=complete[index]
 if((d*5+m*7)%11>1||finished){
 t=22+((m*33+d*29)%87);p=14+((m*7+d*31)%89);h=[0,1,2,8,13,16,19,21,23][(d+m*2)%9]
 if(finished)id=finished
 }
 }
 days.push({m,d,t,p,h,id,finished,after:d>last})
 }
 return days
}
const historyDays=range(12).map(daysOf)
function aggregate(){
 const allDays=annual?historyDays.flat():historyDays[period],days=allDays.filter(x=>x.t),finished=days.filter(x=>x.finished)
 const byHour=range(24).map(()=>0)
 for(const x of days){
 let rem=x.t,h=x.h
 while(rem>0){byHour[h%24]+=Math.min(60,rem);h++;rem-=60}
 }
 const titles=[...new Set(days.map(x=>x.id))].map(id=>{let ds=days.filter(x=>x.id===id);return {id,t:sum(ds,x=>x.t),p:sum(ds,x=>x.p),count:ds.length,finish:ds.find(x=>x.finished)}}).sort((a,b)=>b.t-a.t)
 return {days,allDays,t:sum(days,x=>x.t),p:sum(days,x=>x.p),titles,finished,byHour}
}
function dial(){
 const max=Math.max(...j.byHour),peak=j.byHour.indexOf(max)
 let spokes=range(24).map(h=>{
 const y=38+39*Math.sqrt(j.byHour[h]/max)
 return '<g transform="rotate('+h*15+' 100 100)"><path d="M100 62 V22" stroke="var(--trace)" stroke-linecap="round" stroke-width="8"/><path class="spoke" style="--delay:'+h*12+'ms" d="M100 62 V'+(100-y)+'" stroke="'+(h===peak?'var(--warm)':j.byHour[h]?'var(--cool)':'transparent')+'" stroke-linecap="round" stroke-width="8"/></g>'
 }).join('')
 return '<button class="dial" aria-label="When you read. Peak hour '+clock(peak)+'. View hourly totals" onclick="hourly()"><svg aria-hidden="true" viewBox="0 0 200 200">'+spokes+'<g text-anchor="middle" fill="var(--sub)" font-size="11.5" font-weight="570"><text x="100" y="12">00</text><text x="193" y="104">06</text><text x="100" y="196">12</text><text x="7" y="104">18</text></g></svg><span><b>'+clock(peak)+'</b>Peak hour</span></button>'
}
function hourly(){
 const peak=j.byHour.indexOf(Math.max(...j.byHour))
 panel(2,'When you read','<p>Most reading time between '+clock(peak)+' and '+clock((peak+1)%24)+'</p><div class="hourList">'+j.byHour.map((t,h)=>'<div><span>'+clock(h)+'</span><i><i style="width:'+100*t/j.byHour[peak]+'%;background:var(--'+(peak===h?'warm':'cool')+')"></i></i><b>'+(t?timeText(t):'—')+'</b></div>').join('')+'</div>')
}
function recap(){
 const hr=Math.floor(j.t/60),min=j.t%60
 return '<div class="recap"><div class="dialrow"><div class="bigtime"><h3>Reading time</h3><div class="dur '+(hr>=100?'triple':'')+'">'+hr+'<i>h</i>'+(min?'<span> '+min+'<i>m</i></span>':'')+'</div><div class="avg">'+timeText(Math.round(j.t/j.days.length))+' per <br>reading day</div></div>'+(styleJ?wave():dial())+'</div><div class="numbers"><div><b>'+j.days.length+'</b>Days read</div><div><b>'+fmt(j.p)+'</b>Pages</div><button onclick="finishedSheet()"><b>'+j.finished.length+'</b>Finished '+I('right',13)+'</button></div></div>'
}
function heading(name,n='',action='',link='See all'){
 return '<div class="jhead"><h2>'+name+(n!==''?' <span>'+n+'</span>':'')+'</h2>'+(action?btn(link,action):'')+'</div>'
}
function calendar(){
 let start=(new Date(2026,period,1).getDay()+6)%7,max=Math.max(...j.days.map(x=>x.t))
 let cells=j.allDays.map(x=>{
 const v=x.t/max,style=x.t?' style="--actual:'+100*v+'%;--heat:'+Math.round(20+v*80)+'%;--lag:'+x.d*14+'ms"':''
 return '<button '+(!x.t?'disabled':'onclick="daySheet('+x.d+')"')+' class="day '+(v>(themes[theme].dark?.39:.50)?'hot ':'')+(x.after?'future ':'')+(x.t?'lit ':'')+(period===11&&x.d===13?'today':'')+'"'+style+' aria-label="'+months[period]+' '+x.d+', '+(x.t?timeText(x.t)+(x.finished?', finished '+B(x.id).title:''):x.after?'Upcoming':'No reading')+'"><span>'+x.d+(x.finished?'<i>★</i>':'')+'</span></button>'
 }).join('')
 return '<div class="calendar">'+heading('Reading days')+'<div class="days">'+'MTWTFSS'.split('').map(l=>'<span>'+l+'</span>').join('')+'<i></i>'.repeat(start)+cells+'</div><div class="heatkey"><span>Less</span>'+[10,30,50,73,100].map(h=>'<i style="--heat:'+h+'%"></i>').join('')+'<span>More</span>'+(j.finished.length?'<span class="starKey">★ <span>Finished</span></span>':'')+'</div></div>'
}
function yearGrid(){
 const max=Math.max(...j.days.map(x=>x.t))
 return '<div class="calendar yearGrid">'+heading('Reading days')+'<div class="months">'+historyDays.map((days,m)=>{
 let offset=(new Date(2026,m,1).getDay()+6)%7,active=days.filter(x=>x.t).length
 return btn('<b>'+short(m)+'</b><span>'+active+'d</span><div>'+'<i></i>'.repeat(offset)+days.map(x=>'<i style="--heat:'+(x.t?20+80*x.t/max:0)+'%" class="'+(x.finished?'finishDot':'')+'"></i>').join('')+'</div>','jumpMonth('+m+')','month',months[m]+', '+active+' reading days')
 }).join('')+'</div><div class="heatkey">Tap a month to explore its days<span class="starKey">● <span>Finished</span></span></div></div>'
}
function daySheet(d){
 const x=j.allDays[d-1]
 if(!x||!x.t)return
 panel(2,new Date(2026,period,d).toLocaleDateString('en-GB',{weekday:'long',day:'numeric',month:'long'}),'<p>'+timeText(x.t)+' · '+x.p+' pages</p>'+btn('<img src="'+B(x.id).cover+'" alt=""><span>'+B(x.id).title+'<small>'+B(x.id).author+'</small></span>'+I('right',18),'entry('+x.id+')','option')+'<p>Started at '+clock(x.h)+(x.finished?' · Finished this day':'')+'</p>')
}
function plot(time=false){
 const v=annual?historyDays.map(ds=>sum(ds,x=>time?x.t:x.p)):j.allDays.map(x=>x.p)
 const max=Math.max(...v),idx=v.indexOf(max),when=annual?months[idx]:short(period)+' '+(idx+1)
 const values=v.map((n,k)=>{
 let text=annual?short(k):String(k+1),show=annual?true:k%7===0
 return '<div class="column '+(k===idx?'peak':'')+'"><i style="height:'+Math.max(3,100*n/max)+'%;--lag:'+k*13+'ms"></i><span>'+(show?(annual?text[0]:text):'')+'</span></div>'
 }).join('')
 return '<div class="plot">'+heading(time?'Time by month':annual?'Pages per month':'Pages per day','','plotSheet('+time+')','Details')+'<p>Most '+(annual?'in ':'on ')+when+' · '+(time?timeText(max):fmt(max)+' pages')+'</p><button class="chart" aria-label="View all values" onclick="plotSheet('+time+')">'+values+'</button></div>'
}
function plotSheet(time){
 const data=annual?historyDays.map(ds=>sum(ds,x=>time?x.t:x.p)):j.allDays.map(x=>x.p)
 panel(2,time?'Time by month':annual?'Pages per month':'Pages per day',data.map((n,k)=>n?btn('<span>'+(annual?months[k]:short(period)+' '+(k+1))+'</span>'+(time?timeText(n):n+' pages')+I('right',15),annual?'dismiss(2);jumpMonth('+k+')':'daySheet('+(k+1)+')','option'):'').join(''))
}
function rowBook({id,t,p,count,finish}){
 let b=B(id)
 return btn('<img src="'+b.cover+'" alt=""><span><strong>'+b.title+'</strong><small>'+(finish?'Finished '+finish.d+' '+short(finish.m):b.author)+'</small><i><i style="width:'+100*t/j.titles[0].t+'%"></i></i></span><span class="spent">'+timeText(t)+'<small>'+count+(count===1?' day':' days')+'</small></span>','entry('+id+')','reading',b.title+', '+timeText(t))
}
const score=id=>journalScores[id]??(id===15?4.5:id===31?0:B(id).rating||0)
function readList(){
 return '<div class="readList">'+heading('What you read',j.titles.length,j.titles.length>6?'showRead()':'',allRead?'Show less':'See all')+'<p>By reading time · Books only</p>'+j.titles.slice(0,allRead?99:6).map(rowBook).join('')+'</div>'
}
function showRead(){allRead=!allRead;select('.readList').outerHTML=readList()}
function finishList(data){
 return data.map(({id,d,m})=>btn('<img src="'+B(id).cover+'" alt=""><span>'+B(id).title+'<small>'+d+' '+short(m)+' · '+(score(id)?score(id)+' ★':'Needs rating')+'</small></span>'+I('right',16),'entry('+id+')','option')).join('')
}
function finishedSheet(){
 panel(2,'Finished',finishList(j.finished)||'<p>No books finished in this period.</p>')
}
function finishSection(){
 if(!j.finished.length)return ''
 const items=j.finished.slice().reverse(),pending=items.filter(x=>!score(x.id))
 return '<div class="finishes">'+heading('Finished',items.length,items.length>3?'finishedSheet()':'')+(items.length===1?finishList(items):'<div class="endrail">'+items.map(x=>btn(book(x.id)+'<span>'+(score(x.id)?score(x.id)+' ★':x.d+' '+short(x.m))+'</span>','entry('+x.id+')','',B(x.id).title)).join('')+'</div>')+(pending.length&&items.length>1?heading('Needs rating',pending.length)+finishList(pending):'')+'</div>'
}
function entry(id){
 const b=B(id),it=j.titles.find(x=>x.id===id)
 if(!it)return
 panel(2,'Journal entry',book(id,'large')+'<h2>'+b.title+'</h2><p>'+b.author+' · '+timeText(it.t)+' · '+fmt(it.p)+' pages</p><div class="stars"></div><textarea class="review" placeholder="Write a review" aria-label="Review"></textarea>'+btn('Save entry','saveEntry('+id+')','push')+btn('Open in library','details(2,'+id+')','other')+'<small class="local">Changes last until you reload this prototype.</small>')
 select('.review').value=reviews[id]||''
 stars(score(id))
}
function stars(v){
 const el=select('.stars');el.dataset.value=v
 el.innerHTML=range(5).map(k=>'<button class="star" aria-label="Rate '+(k+1)+' stars" onclick="rate(event,'+k+')" style="--part:'+100*clamp(v-k)+'%">★</button>').join('')+btn(v?v+' / 5 ×':'Clear','stars(0)','clear','Clear rating')
}
function rate(e,k){stars(k+(e.clientX&&e.clientX-e.currentTarget.getBoundingClientRect().left<e.currentTarget.getBoundingClientRect().width/2?.5:1))}
function saveEntry(id){
 journalScores[id]=+select('.stars').dataset.value;reviews[id]=select('.review').value;dismiss(2)
 renderJournal(true)
}
function taste(){
 const vals=j.titles.map(x=>score(x.id)).filter(Boolean)
 let rating=vals.length?'<div class="ratings">'+heading('Ratings')+'<p>'+ (sum(vals)/vals.length).toFixed(1)+' ★ average · '+vals.length+' rated</p>'+[5,4,3,2,1].map(n=>{
 let tally=vals.filter(v=>Math.max(1,Math.floor(v))===n).length
 return '<div class="rline"><b>'+n+' ★</b><i><i style="width:'+100*tally/vals.length+'%"></i></i><span>'+tally+'</span></div>'
 }).join('')+'</div>':''
 if(j.finished.length<2)return rating
 const facets=['genres','author'].map(key=>{
 let tags={}
 j.finished.forEach(({id})=>{for(let value of [].concat(B(id)[key]))(tags[value]??=[]).push(id)})
 return '<h3>'+(key==='genres'?'Genres':'Authors')+'</h3>'+Object.entries(tags).sort((a,b)=>b[1].length-a[1].length).slice(0,3).map(([v,arr])=>btn('<span>'+v+'</span>'+arr.length+I('right',14),'facet(['+arr.join(',')+'])','option')).join('')
 }).join('')
 return rating+'<div class="most">'+heading('Most read')+'<p>From the '+j.finished.length+' books you finished</p>'+facets+'</div>'
}
function facet(ids){panel(2,'Finished books',finishList(j.finished.filter(x=>ids.includes(x.id))))}
function jumpMonth(m){period=m;setPeriod(false)}
function setPeriod(year){annual=year;allRead=false;renderJournal()}
function shift(d){if(!annual&&period+d>=0&&period+d<12)jumpMonth(period+d)}
function oldJournal(keep=false){
 let el=select('.journal'),y=keep?el.scrollTop:0
 j=aggregate()
 D2().dataset.design=styleJ
 $$('#jstyle button').forEach((el,k)=>el.setAttribute('aria-pressed',k===ratingKind))
 el.innerHTML='<div class="period"><div><h1>'+(annual?'2026':months[period]+' <span>2026</span>')+'</h1><div class="arrows" style="display:'+(annual?'none':'flex')+'"><button aria-label="Previous month" onclick="shift(-1)" '+(annual||!period?'disabled':'')+'>'+I('left',19)+'</button><button aria-label="Next month" onclick="shift(1)" '+(annual||period===11?'disabled':'')+'>'+I('right',19)+'</button></div></div><div class="segs"><button aria-pressed="'+(!annual)+'" onclick="setPeriod(false)">Month</button><button aria-pressed="'+annual+'" onclick="setPeriod(true)">Year</button></div></div><div class="jbody"><div class="timecol">'+recap()+'<div class="plots">'+(annual?plot(true):'')+plot()+'</div></div>'+(annual?yearGrid():calendar())+'<div class="jbooks">'+readList()+'</div><div class="jextras">'+finishSection()+taste()+'</div></div>'
 el.scrollTop=y
}
let styleJ=1
function design(v){
 styleJ=v
 dismiss(2)
 renderJournal()
}
function wave(){
 let max=Math.max(...j.byHour),peak=j.byHour.indexOf(max)
 return '<button class="wave" aria-label="When you read. Peak hour '+clock(peak)+'. View hourly totals" onclick="hourly()"><span class="wavehead"><b>When you read</b><span>Peak at '+clock(peak)+' '+I('right',14)+'</span></span><span class="wavebars">'+j.byHour.map((t,h)=>'<i class="'+(h===peak?'ispeak':'')+'" style="--lag:'+h*16+'ms;height:'+Math.max(5,100*t/max)+'%"></i>').join('')+'</span><span class="ticks"><span>00</span><span>06</span><span>12</span><span>18</span></span></button>'
}

let focusDay=-1
function readingPeriod(){
 return '<div class="jperiod"><div class="monthtitle"><h1>'+(annual?'2026':months[period]+' <em>2026</em>')+'</h1>'+(annual?'':'<div class="arrows"><button aria-label="Previous month" onclick="shift(-1)" '+(!period?'disabled':'')+'>'+I('left',19)+'</button><button aria-label="Next month" onclick="shift(1)" '+(period===11?'disabled':'')+'>'+I('right',19)+'</button></div>')+'</div><div class="segs"><button aria-pressed="'+(!annual)+'" onclick="setPeriod(false)">Month</button><button aria-pressed="'+annual+'" onclick="setPeriod(true)">Year</button></div></div>'
}
function hoursMarkup(){
 let m=j.t%60
 return '<strong class="jduration">'+Math.floor(j.t/60)+'<i>h</i>'+(m?'<small>'+m+'<i>m</i></small>':'')+'</strong>'
}
function keyStats(withTime=false){
 return '<div class="metrics">'+(withTime?'<div>'+hoursMarkup()+'<span>Reading time</span></div>':'')+'<div><b>'+j.days.length+'</b><span>Days read</span></div><div><b>'+fmt(j.p)+'</b><span>Pages</span></div><button onclick="finishedSheet()"><b>'+j.finished.length+'</b><span>Finished '+I('right',13)+'</span></button></div>'
}
function horizon(){
 const max=Math.max(...j.byHour),peak=j.byHour.indexOf(max),start=12
 let curves=range(16).map(k=>{
 const path=range(97).map(r=>{
  let t=start+r/4,h=Math.floor(t),u=t-h
  let v=(1-u*u*(3-2*u))*j.byHour[h%24]+u*u*(3-2*u)*j.byHour[(h+1)%24]
  let y=174+k*1.6-(v/max)*(154-k*5.8)
  return (r?'L':'M')+(r*7.5)+' '+y.toFixed(2)
 }).join(' ')
 return '<path d="'+path+'" stroke="url(#ink'+k+')" fill="none" stroke-width="1.45" style="--n:'+k+'"/>'
 }).join('')
 let defs=range(16).map(k=>'<linearGradient id="ink'+k+'"><stop stop-color="var(--violet)"/><stop offset=".58" stop-color="var(--flare)"/><stop offset="1" stop-color="var(--violet)"/></linearGradient><linearGradient id="body'+k+'" x2="0" y2="1"><stop stop-color="var(--violet)" stop-opacity=".29"/><stop offset="1" stop-color="var(--night)" stop-opacity=".65"/></linearGradient>').join('')
 const px=((peak-start+24)%24)/24*100
 return '<button class="horizon" onclick="hourly()" aria-label="When you read. Open hourly totals"><span class="skytitle">When you read <span>Peak at '+clock(peak)+' '+I('right',15)+'</span></span><span class="mount"><svg viewBox="0 0 720 205" preserveAspectRatio="none" aria-hidden="true"><defs>'+defs+'</defs>'+curves+'</svg><i style="left:'+px+'%"></i></span><span class="skyaxis"><span>Noon</span><span>18</span><span>Midnight</span><span>06</span><span>Noon</span></span></button>'
}
function dayTiles(covers){
 if(annual)return yearGrid()
 const start=(new Date(2026,period,1).getDay()+6)%7,max=Math.max(...j.days.map(x=>x.t))
 let days=j.allDays.map(x=>{
  const val=x.t/max,detail=x.t?(covers?B(x.id).title+', ':'')+timeText(x.t):x.after?'Upcoming':'No reading'
  return '<button class="dateTile '+(x.t?'hasDay ':'')+(x.after?'yet ':'')+(period===11&&x.d===13?'now ':'')+(val>.48?'bright':'')+'" style="--strength:'+Math.round(22+val*78)+'%;--lag:'+x.d*14+'ms" '+(x.t?'onclick="daySheet('+x.d+')"':'disabled')+' aria-label="'+short(period)+' '+x.d+', '+detail+(x.finished?', finished':'')+'">'+(covers&&x.t?'<img src="'+B(x.id).cover+'" alt="">':'')+'<span>'+x.d+'</span>'+(x.finished?'<i>★</i>':'')+(x.t?'<small>'+timeText(x.t).replace(' min','m').replace(' h','h')+'</small>':'')+'</button>'
 }).join('')
 return '<div class="dateBlock">'+heading(covers?'A month in books':'Reading days')+'<div class="tileDays">'+'MTWTFSS'.split('').map(l=>'<span>'+l+'</span>').join('')+'<i></i>'.repeat(start)+days+'</div><div class="dateCaption">'+(covers?'Cover of the day':'Time read each day')+(j.finished.length?'<span>★ &nbsp;Finished</span>':'')+'</div></div>'
}
function dusk(){
 return '<div class="sky">'+readingPeriod()+'<div class="skyrow"><div class="total"><h3>Reading time</h3>'+hoursMarkup()+'<p>'+timeText(Math.round(j.t/j.days.length))+' per reading day</p></div>'+horizon()+'</div></div>'+keyStats()+'<div class="split">'+dayTiles(false)+'<div class="analyses">'+(annual?plot(true):'')+plot()+finishSection()+'</div></div><div class="split tail">'+readList()+'<div>'+taste()+'</div></div>'
}
function folio(){
 return readingPeriod()+'<div class="foliohead">'+keyStats(true)+'</div><div class="split">'+dayTiles(true)+'<div class="bookcolumn">'+readList()+'</div></div><div class="split tail"><div>'+heading('When you read')+straightHours()+finishSection()+'</div><div>'+(annual?plot(true):'')+plot()+taste()+'</div></div>'
}
function straightHours(){
 const peak=j.byHour.indexOf(Math.max(...j.byHour))
 return '<p>Peak at '+clock(peak)+'</p><button class="chart" aria-label="Hourly totals" onclick="hourly()">'+j.byHour.map((v,k)=>'<div class="column '+(k===peak?'peak':'')+'"><i style="height:'+Math.max(3,100*v/j.byHour[peak])+'%;--lag:'+k*16+'ms"></i><span>'+(k%6?'':clock(k).slice(0,2))+'</span></div>').join('')+'</button>'
}
function tempoValue(i){
 const x=j.allDays[i]
 return annual?sum(historyDays[i],v=>v.t):x.t
}
function tape(){
 const count=annual?12:j.allDays.length,vs=range(count).map(tempoValue),max=Math.max(...vs)
 focusDay=vs.indexOf(max)
 let bars=vs.map((v,i)=>{
 let h=v?Math.round(v/max*19)+1:0
 return '<button class="beat" aria-pressed="'+(i===focusDay)+'" '+(!v?'disabled':'')+' onclick="focusBeat('+i+')" onpointerenter="if(event.buttons===1&&event.pointerType===\'mouse\')focusBeat('+i+')" style="--lag:'+i*12+'ms" aria-label="'+(annual?months[i]:short(period)+' '+(i+1))+' '+timeText(v)+'"><span>'+range(20).map(n=>'<i class="'+(n<h?'live':'')+'"></i>').join('')+'</span><b>'+(annual?short(i)[0]:i+1)+'</b></button>'
 }).join('')
 return '<div class="tape">'+bars+'</div><div class="focusline">'+beatDetails(focusDay)+'</div>'
}
function beatDetails(i){
 let x=j.allDays[i]
 let pages=annual?sum(historyDays[i],v=>v.p):x.p
 return btn('<strong>'+(annual?months[i]:short(period)+' '+(i+1))+'</strong><span>'+timeText(tempoValue(i))+' · '+fmt(pages)+' pages</span>'+(annual?'':'<em>'+B(x.id).title+'</em>')+I('right',17),annual?'jumpMonth('+i+')':'daySheet('+(i+1)+')')
}
function focusBeat(i){
 if(!tempoValue(i))return
 focusDay=i
 $$('.beat',D2()).forEach((el,k)=>el.setAttribute('aria-pressed',k===i))
 select('.focusline').innerHTML=beatDetails(i)
}
function tempo(){
 return readingPeriod()+'<div class="tempoStage"><div class="speaker"><h3>Reading time</h3>'+hoursMarkup()+'<p>'+timeText(Math.round(j.t/j.days.length))+' per reading day</p>'+keyStats()+'</div><div class="transport">'+tape()+'</div></div><div class="mix"><div>'+heading('When you read')+straightHours()+'</div><div>'+plot()+'</div></div><div class="split">'+dayTiles(false)+'<div>'+readList()+finishSection()+'</div></div>'+taste()
}
function formerRender(keep=false){
 const el=select('.journal'),y=keep?el.scrollTop:0
 j=aggregate()
 D2().dataset.design='v'+styleJ
 D2().dataset.year=annual
 D2().dataset.palette=theme
 $$('#jstyle button').forEach((b,k)=>b.setAttribute('aria-pressed',ratingKind===k))
 el.innerHTML=[dusk,folio,tempo][styleJ]()
 el.scrollTop=y;journalInput(el)
}
function journalInput(el){
 const h=el.querySelector('.horizon')
 if(h){
 const label=h.querySelector('.skytitle span'),saved=label.innerHTML,overlay=document.createElement('span')
 overlay.className='probe';h.querySelector('.mount').appendChild(overlay)
 h.onpointermove=e=>{
 const b=h.getBoundingClientRect(),at=Math.min(24,Math.max(0,Math.round((e.clientX-b.x)/b.width*24))),hour=(at+12)%24
 overlay.style.display='block';overlay.style.left=Math.min(99.8,100*at/24)+'%'
 label.textContent=clock(hour)+' · '+timeText(j.byHour[hour])
 }
 h.onpointerleave=()=>{overlay.style.display='none';label.innerHTML=saved}
 }
 const bars=el.querySelector('.tape')
 if(bars){
 bars.onpointermove=e=>{
 if(!e.buttons)return
 const b=bars.getBoundingClientRect(),k=Math.floor((e.clientX-b.x)*bars.children.length/b.width)
 if(k>=0&&k<bars.children.length&&focusDay!==k)focusBeat(k)
 }
 }
}

let seenObserver,scrollTween=0
const pad2=v=>String(v).padStart(2,'0')
function totalText(){
 const hr=Math.floor(j.t/60),min=j.t%60
 return '<strong class="bigNum clocknum '+(min?'longNum':'')+'"><span data-roll="'+hr+'">'+hr+'</span><sub>h</sub>'+(min?'<small>'+min+'<sub>m</sub></small>':'')+'</strong>'
}
function numLabel(v,label){
 return '<strong class="bigNum"><span data-roll="'+v+'">'+fmt(v)+'</span><sub>'+label+'</sub></strong>'
}
function card(cl,children){return '<div class="block '+cl+'">'+children+'</div>'}
function hourDial(){
 const max=Math.max(...j.byHour),peak=j.byHour.indexOf(max)
 let spokes=range(48).map(n=>{
 let h=n>>1,a=20+17*(j.byHour[h]/max)
 return '<g transform="rotate('+n*7.5+' 100 100)"><path d="M100 48V9" stroke="currentColor" opacity=".14" stroke-width="5.6" stroke-linecap="round"/><path class="strokehour" style="--d:'+n*11+'ms" d="M100 48V'+(48-(j.byHour[h]?a:1))+'" stroke="currentColor" opacity="'+(h===peak?1:j.byHour[h]?.82:.26)+'" stroke-width="5.6" stroke-linecap="round"/></g>'
 }).join('')
 return '<button class="clockface" onclick="hourly()" aria-label="Explore reading by hour"><svg viewBox="0 0 200 200">'+spokes+'<g class="hand"><circle cx="100" cy="3" r="3" fill="currentColor"/></g></svg><span><b>'+clock(peak)+'</b>Peak hour</span></button>'
}
function hourPanelLegacy(){
 const avg=timeText(Math.round(j.t/j.days.length))
 let hero='<div class="totaltime"><h3>Reading time</h3>'+totalText()+'<p>'+avg+' per reading day</p></div>'
 return card('hoursBox',hero+(styleJ===0?hourDial():styleJ===1?horizon():straightHours()))
}
function calendarPanel(){
 const max=Math.max(...j.days.map(x=>x.t)),art=styleJ===2
 let inside=''
 if(annual){
  inside='<div class="seasons">'+historyDays.map((ds,k)=>btn('<span>'+short(k)+'<b>'+ds.filter(x=>x.t).length+'d</b></span><i class="micro">'+'<i></i>'.repeat((new Date(2026,k,1).getDay()+6)%7)+ds.map(x=>'<i class="'+(x.finished?'tip':'')+'" style="--level:'+(x.t?.28+.72*x.t/max:.1)+'"></i>').join('')+'</i>',"jumpMonth("+k+")",'season','Explore '+months[k])).join('')+'</div>'
 }else{
 const offset=(new Date(2026,period,1).getDay()+6)%7
 inside='<div class="dates">'+'MTWTFSS'.split('').map(l=>'<span>'+l+'</span>').join('')+'<i></i>'.repeat(offset)+j.allDays.map((x,k)=>{
 let val=x.t/max
 return '<button class="daykey '+(x.t?'has ':'')+(x.finished?'fin ':'')+(x.after?'future ':'')+(period===11&&x.d===13?'todayKey ':'')+(val>.48?'dense':'')+'" style="--k:'+k+';--v:'+val+';--val:'+Math.round(val*100)+'%" data-point="'+k+'" '+(x.t?'onclick="daySheet('+x.d+')"':'disabled')+' aria-label="'+months[period]+' '+x.d+', '+(x.t?timeText(x.t)+', '+B(x.id).title:'No activity')+'">'+(art&&x.t?'<img alt="" src="'+B(x.id).cover+'">':'')+'<b>'+x.d+'</b>'+(x.finished?'<em>★</em>':'')+(x.t?'<small>'+timeText(x.t).replace(' min','m').replace(' h','h')+'</small>':'')+'</button>'
 }).join('')+'</div>'
 }
 return card('daysBox','<div class="bh">'+numLabel(j.days.length,'days read')+'<span class="completeKey">★ Finished</span></div>'+inside)
}
function pagePanel(time=false){
 const v=annual?historyDays.map(ds=>sum(ds,x=>time?x.t:x.p)):j.allDays.map(x=>x.p)
 const max=Math.max(...v),idx=v.indexOf(max)
 const labels=v.map((n,k)=>annual?short(k):short(period)+' '+(k+1))
 const vText=n=>time?timeText(n):fmt(n)+' pages'
 const def='Most '+(annual?'in ':'on ')+labels[idx]+' · '+vText(max)
 let bars=v.map((n,k)=>{
 let show=annual||k%7===0
 return '<button data-point="'+k+'" class="pcol '+(idx===k?'mostPages':'')+'" style="--k:'+k+';--value:'+n/max+'" '+(n>0?'onclick="'+(annual?'jumpMonth('+k+')':'daySheet('+(k+1)+')')+'"':'disabled')+' aria-label="'+labels[k]+', '+vText(n)+'"><i></i><span>'+(show?(annual?labels[k][0]:String(k+1)):'')+'</span></button>'
 }).join('')
 let graph=''
 if(styleJ===1){
 const pts=v.map((n,k)=>[k*600/(v.length-1),110-n/max*102])
 let d='M'+pts[0].join(' ')
 for(let k=1;k<pts.length;k++){let [x,y]=pts[k],[l,p]=pts[k-1],m=(x+l)/2;d+=' C'+[m,p,m,y,x,y].join(' ')}
 graph='<svg class="curve" viewBox="0 0 600 120" preserveAspectRatio="none"><defs><linearGradient id="tint'+Number(time)+'" x2="0" y2="1"><stop stop-color="currentColor" stop-opacity=".55"/><stop offset="1" stop-color="currentColor" stop-opacity="0"/></linearGradient></defs><path d="'+d+' V120H0Z" fill="url(#tint'+Number(time)+')"/><path d="'+d+'" stroke="currentColor" fill="none" stroke-width="3.3" vector-effect="non-scaling-stroke" pathLength="1"/>'+pts.map(([x,y],k)=>v[k]?'<circle cx="'+x+'" cy="'+y+'" r="'+(idx===k?6:3)+'" fill="currentColor"/>':'').join('')+'</svg>'
 }
 return card('pagesBox'+(time?' perMonth':''),'<div class="bh">'+(time?'<h2>Time by month</h2>':numLabel(j.p,'pages'))+btn('Details '+I('right',13),'plotSheet('+time+')','slim')+'</div><p data-default="'+def+'">'+def+'</p><div class="pbars">'+bars+graph+'</div>')
}
function bookPanel(){
 const bars=j.titles.map(({id,t},i)=>'<button style="flex:'+t+';--k:'+i+'" class="c'+(i%5)+'" onclick="entry('+id+')" aria-label="'+B(id).title+', '+timeText(t)+'"></button>').join('')
 const rows=j.titles.slice(0,allRead?99:6).map(({id,t,count},i)=>{
 const b=B(id)
 return btn('<img src="'+b.cover+'" alt=""><span class="infoBook"><b>'+b.title+'</b><small>'+b.author+'</small><i><i style="width:'+100*t/j.titles[0].t+'%"></i></i></span><span class="bookTime">'+timeText(t)+'<small>'+count+(count===1?' day':' days')+'</small></span>','entry('+id+')','jrbook c'+i%5)
 }).join('')
 return card('readingBox','<div class="bh"><h2>What you read <small>'+j.titles.length+'</small></h2>'+(j.titles.length>6?btn(allRead?'Less':'See all','expandBooks()','slim'):'')+'</div><div class="mixbar">'+bars+'</div><div class="booklist">'+rows+'</div>')
}
function expandBooks(){
 allRead=!allRead
 select('.readingBox').outerHTML=bookPanel()
 select('.readingBox').classList.add('in')
}
function medal(){
 let a=j.finished.slice().reverse()
 if(!a.length)return ''
 return card('awardBox','<div class="bh">'+numLabel(a.length,'finished')+btn('See all '+I('right',13),'finishedSheet()','slim')+'</div><div class="wins">'+a.map(({id,m,d})=>btn(book(id)+'<span><b>'+B(id).title+'</b><small>'+short(m)+' '+d+' · '+(score(id)?score(id)+' ★':'Rate book')+'</small></span>','entry('+id+')','win')).join('')+'</div>')
}
function oldRatingPanel(){
 const list=j.titles.filter(({id})=>score(id)),avg=list.length?sum(list,x=>score(x.id))/list.length:0
 const pending=j.finished.filter(x=>!score(x.id))
 if(!list.length&&!pending.length)return ''
 let dist=range(5).map(k=>{
 let n=list.filter(x=>Math.max(1,Math.floor(score(x.id)))===5-k).length
 return '<div class="distribution" style="--k:'+k+'"><span>'+(5-k)+' ★</span><i><i style="width:'+100*n/(list.length||1)+'%"></i></i><b>'+n+'</b></div>'
 }).join('')
 return card('ratingsBox','<div class="bh"><h2>Ratings</h2><span>'+list.length+' rated</span></div>'+(list.length?'<div class="ratingContent"><div><strong class="bigNum">'+avg.toFixed(1)+'</strong><span class="printStars" style="--avg:'+avg/5*100+'%">★★★★★</span></div><div>'+dist+'</div></div>':'')+(pending.length?'<div class="pending">'+pending.map(x=>btn('<span>Rate '+B(x.id).title+'</span>'+I('right',17),'entry('+x.id+')')).join('')+'</div>':''))
}
function genrePanel(){
 if(j.finished.length<2)return ''
 let nice=['genres','author'].map(key=>{
  let tags={};j.finished.forEach(({id})=>{for(let value of [].concat(B(id)[key]))(tags[value]??=[]).push(id)})
  let top=Object.entries(tags).sort((a,b)=>b[1].length-a[1].length).slice(0,4)
  return '<div><h3>'+(key==='genres'?'Genres':'Authors')+'</h3>'+top.map(([t,ids],i)=>btn('<i style="width:'+ids.length/top[0][1].length*100+'%"></i><span>'+t+'</span><b>'+ids.length+'</b>',"facet(["+ids.join(',')+"])","facetBar c"+i)).join('')+'</div>'
 }).join('')
 return card('genreBox','<h2>Most read</h2><div>'+nice+'</div>')
}
function renderJournal(keep=false){
 const el=select('.journal'),y=keep?el.scrollTop:0,d=D2()
 j=aggregate()
 d.dataset.design=['pop','aurora','edition'][styleJ];d.dataset.year=annual;d.dataset.palette=theme
 d.dataset.rich=!!(theme===0||theme===1||theme===7)
 $$('#jstyle button').forEach((b,k)=>b.setAttribute('aria-pressed',ratingKind===k))
 let hours=hourPanel(),pages=pagePanel(),days=calendarPanel(),wins=medal(),rating=ratingPanel(),extra=genrePanel(),titles=bookPanel(),by=annual?pagePanel(true):''
 const col=(s,c)=>'<div class="col '+s+'">'+c+'</div>'
 let groups=[
  col('alpha',hours+days+by+rating)+col('beta',pages+wins+titles+extra),
  hours+col('alpha',days+titles+(annual?wins:''))+col('beta',rating+pages+by+(annual?'':wins)+extra),
  col('alpha',days+pages+by+rating)+col('beta',hours+titles+wins+extra)
 ]
 el.classList.add('issue');el.innerHTML=readingPeriod()+'<div class="story">'+groups[styleJ]+'</div>'
 el.scrollTop=y
 $$(".season",el).forEach((b,k)=>b.dataset.point=k)
 journalInput(el)
 starlight(el)
 linkData(el)
 observeCards()
}
function observeCards(){
 if(seenObserver)seenObserver.disconnect()
 if(screenId!==2)return
 const el=select('.journal')
 seenObserver=new IntersectionObserver(entries=>{
   for(let a of entries)if(a.isIntersecting){
    a.target.classList.add('in'); if(!manual&&!paused)animateTotal(a.target)
    seenObserver.unobserve(a.target)
   }
 },{root:el,threshold:0.065})
 $$('.block',el).forEach(b=>seenObserver.observe(b))
}
function lightDay(k){
 const el=select('.journal')
 $$('.highlight',el).forEach(e=>e.classList.remove('highlight'))
 if(k!==null)$$('[data-point="'+k+'"]',el).forEach(e=>e.classList.add('highlight'))
 $$('.pagesBox p',el).forEach(p=>{
 const time=p.closest('.pagesBox').classList.contains('perMonth')
 const days=k!==null?annual?historyDays[k]:[j.allDays[k]]:[]
 p.textContent=k===null?p.dataset.default:(annual?months[k]:short(period)+' '+(k+1))+' · '+timeText(sum(days,x=>x.t))+' · '+fmt(sum(days,x=>x.p))+' pages'
 })
}
function linkData(el){
 $$('[data-point]',el).forEach(e=>{
 if(e.disabled)return
 e.onpointerenter=e.onfocus=()=>lightDay(+e.dataset.point)
 e.onpointerleave=e.onblur=()=>lightDay(null)
 })
}
function replay(){select('.journal').scrollTo({top:0,behavior:paused?"instant":"smooth"})}
function oldReplay(){
 if(reduced)return
 if(paused)pause()
 renderJournal(true)
}

function animateTotal(block){
 const e=block.querySelector('[data-roll]')
 if(!e)return
 const target=+e.dataset.roll,begin=performance.now()
 const step=tm=>{
 if(!e.isConnected)return
 const p=paused?1:clamp((tm-begin)/670)
 e.textContent=fmt(Math.round(target*(1-Math.pow(1-p,3))))
 if(p<1)requestAnimationFrame(step)
 }
 requestAnimationFrame(step)
}

function shell(n,m){
let hero=''
return `<div class="holder"><div class="device s2">${statusBar}
<div class="mast bar">${btn(I('cloud',19)+'Grimmory'+I('down',14),'aux('+n+',5)','pill glass')}<div class="row glass">${ico('download','aux('+n+',6)','Downloads')}${ico('more','aux('+n+',7)','Library options')}</div></div>
<div class="scroller"><div class="hero"><div class="art"><i></i><b></b></div>${btn(hero,'read('+n+',5)','feature','Resume Glass Meridian on page 225')}${btn(I('more',22),'details('+n+',5)','more','Glass Meridian details')}</div>
<div class="tabs">${btn('In progress <span>8</span>','switchShelf('+n+',false)','on')}${btn('Finished <span>12</span>','switchShelf('+n+',true)')}${btn('See all','seeAll('+n+')')}</div><div class="shelf"></div><div class="bar titlebar"><h3>All titles <small>36</small></h3><div class="row">${btn(I('filter',17)+'Filters','choice('+n+',0)','pill')}${btn(I('sort',16)+'Last read','choice('+n+',1)','pill')}</div></div><div class="grid"></div></div>
<nav>${['Library','Lists','Journal','Settings','Search'].map((l,k)=>btn(I(['home','list','history','gear','search'][k],21)+l,'aux('+n+','+k+')')).join('')}</nav></div></div>`
}
function switchShelf(n,doneFlag,silent=false){
let s=states[n-1],prevLine=get(n,'.shelf');if(prevLine.dataset.last!==undefined)positions[prevLine.dataset.last]=prevLine.scrollLeft;prevLine.dataset.last=String(doneFlag);get(n,'.tabs').classList.toggle('finished',doneFlag);s.finished=doneFlag
$$('.tabs button',D(n)).slice(0,2).forEach((b,k)=>(b.classList.toggle('on',!!k===doneFlag),b.setAttribute('aria-pressed',!!k===doneFlag)))
let line=get(n,'.shelf');line.innerHTML=(doneFlag?done:shelfIds).map(i=>tile(n,i)).join('');line.scrollLeft=positions[doneFlag]||0;line.scrollTop=0
for(let [k,el] of [...line.children].entries()){
 let j=(doneFlag?done:shelfIds)[k],p=pct(j)
 let info=document.createElement('span');info.className='load';info.innerHTML='<span class="meterline"><i style="--pct:'+p+'%"></i></span>'
 el.title=B(j).title+' · '+B(j).author+' · '+status(j);el.setAttribute('aria-label',el.title);info.append(el.querySelector('em'));el.append(info)
}
if(!silent&&!paused&&!manual)$$('.tile',line).slice(0,4).forEach((el,k)=>el.animate([{opacity:.25,transform:['translateX(26px)','translateY(18px)','translateY(9px)','translateX(-11px)'][n-1]},{opacity:1,transform:'none'}],{duration:[380,330,490,240][n-1],delay:35*k,easing:'cubic-bezier(.15,.83,.3,1)',fill:'backwards'}))
}
let zoom=3,searchOpen=false
const sizes5=['Tiny','Small','Medium','Large','Huge']
let focused=location.hash.includes('focus')
function setup6(){
 const row=select('.mast .row')
 row.insertAdjacentHTML('afterbegin',btn('','toggle6()','paneBtn','Hide reading pane'))
 select('.mast').insertAdjacentHTML('afterbegin','<strong class="portraitSource"></strong>')
}
function updatePane6(){
 let b=select('.paneBtn')
 if(!b)return
 const action=(focused?'Show':'Hide')+' reading '+(form===2?'pane':'section')
 const path=form===2?'M9 4v16 M'+(focused?'14 9l3 3-3 3':'17 9l-3 3 3 3'):'M3 10h18 M9 '+(focused?'14l3 3 3-3':'17l3-3 3 3')
 b.innerHTML='<svg width="23" height="23" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round"><rect x="2.5" y="4" width="19" height="16" rx="3.3"/><path d="'+path+'"/></svg>'
 b.title=action;b.setAttribute('aria-label',action);b.setAttribute('aria-expanded',!focused)
 b.setAttribute('aria-controls','resume6 shelves6');select('.hero').id='resume6';select('.shelfwrap').id='shelves6'
 select('.portraitSource').textContent=source
}
function options6(){
 panel(2,'Library options',btn('<span>'+(focused?'Show':'Hide')+' Continue reading and shelves</span>'+I('right',17),'dismiss(2);toggle6()','option')+btn('<span>Sort and display</span>'+I('right',17),'sorting()','option'))
}
function setGeometry(){
 const d=D2(),gap=16,min=[70,96,140,176,240][zoom]
 const base=[354,822,1142][form],avail=form===2?focused&&!dock?base:752:form===1&&dock?406:base
 const w=(n,a=avail)=>(a+gap)/n-gap
 const actual=w(Math.floor((base+gap)/(min+gap)),base)
 let count=Math.max(1,Math.floor((avail+gap)/(Math.floor(actual)+gap)))
 if(Math.abs(Math.log(w(count+1)/actual))<Math.abs(Math.log(w(count)/actual)))count++
 if(!form&&zoom===3)count=2
 const edge=w(count)*1.5,cap=[30,54,84,86,86][zoom]
 for(let [key,value] of Object.entries({edge,cap,band:86,hh:264,bookSize:133,textH:109}))d.style.setProperty('--'+key,value+'px')
 d.style.setProperty('--cols',count)
 d.dataset.density=zoom
 $$('#views button').forEach((b,k)=>{b.setAttribute('aria-pressed',zoom===k);b.title=sizes5[k]+' covers'})
 d.classList.toggle('editing',searchOpen)
 d.classList.toggle('shelvesOff',focused)
 updatePane6()
}
function anchor6(){
 const sc=select('.scroller')
 if(!sc||!sc.scrollTop)return null
 let scale=sc.getBoundingClientRect().width/sc.offsetWidth
 let top=sc.getBoundingClientRect().top+(form?0:100*scale)
 let nodes=$$('.grid .tile',D2()),i=nodes.findIndex(e=>e.getBoundingClientRect().bottom>=top+8)
 if(i<0||nodes[i].getBoundingClientRect().y>top+60*scale)return null
 return {i,offset:Math.min(0,(nodes[i].getBoundingClientRect().y-top)/scale/nodes[i].offsetHeight)}
}
function restore6(a){
 const sc=select('.scroller')
 if(!a){sc.scrollTop=0;return}
 const tile=$$('.grid .tile',D2())[a.i]
 if(!tile)return
 const scale=sc.getBoundingClientRect().width/sc.offsetWidth
 sc.scrollTop+= (tile.getBoundingClientRect().y-sc.getBoundingClientRect().y)/scale-(form?0:100)-a.offset*tile.offsetHeight
}
function reflow6(fn){
 const pos=anchor6(),nodes=$$('.grid .tile',D2()),scale=D2().getBoundingClientRect().width/D2().offsetWidth
 const was=nodes.map(e=>e.getBoundingClientRect())
 fn();setGeometry();restore6(pos)
 if(paused||manual||!scale)return
 nodes.forEach((b,i)=>{
  let old=was[i],r=b.getBoundingClientRect()
  if(!old.width||!r.width||r.y>innerHeight||r.bottom<0)return
  const dx=(old.x-r.x)/scale,dy=(old.y-r.y)/scale
  if(Math.abs(dy)>400||Math.abs(dx)>470)anim(b,[{opacity:.08,translate:'0 14px'},{opacity:1,translate:'0 0'}],310)
  else anim(b,[{opacity:.48,transformOrigin:'top left',transform:'translate('+dx+'px,'+dy+'px) scale('+old.width/r.width+')'},{opacity:1,transformOrigin:'top left',transform:'none'}],340)
 })
}
function toggle6(){
 if(dock)setDock(false)
 reflow6(()=>focused=!focused)
 if(!focused){
 fit(2)
 if(form!==2)select('.scroller').scrollTop=0
 for(let q of ['.hero','.shelfwrap','.sideTitle'])anim(select(q),[{opacity:0,translate:form===2?'-28px 0':'0 -20px'},{opacity:1,translate:'0 0'}],290)
 }
}
function density(k){
 reflow6(()=>zoom=+k);updateActions()
}

function sorting(){
 panel(2,'Sort and display',S.map((t,j)=>btn('<span>'+t+'</span>'+(states[1].sort===j?I('check',19):''),"choose(2,'sort',"+j+")",'option')).join('')+
 '<div class="sizer"><label for="densitySlider">Cover size <strong>'+sizes5[zoom]+'</strong></label><input id="densitySlider" type="range" min="0" max="4" step="1" value="'+zoom+'" aria-valuetext="'+sizes5[zoom]+'" oninput="slideSize(+this.value)"><div>'+sizes5.map((s,k)=>btn(s,'slideSize('+k+')')).join('')+'</div></div>'+btn('Done','dismiss(2)','push'))
}
function slideSize(k){
 density(k);select('.sizer strong').textContent=sizes5[k]
 select('#densitySlider').value=k;select('#densitySlider').setAttribute('aria-valuetext',sizes5[k])
}
function searchMode(open){
 searchOpen=open
 const q=select('.barsearch input')
 D2().classList.toggle('editing',open)
 if(open){
 q.focus();q.select()
 anim(select('.barsearch'),[{opacity:0,clipPath:'inset(0 0 0 75% round 20px)'},{opacity:1,clipPath:'inset(0 0 0 0 round 14px)'}],240)
 }else{
 if(q.value||term){q.value='';findBooks('')}
 select('.magnify').focus({preventScroll:true})
 }
}
function newToolbar(){
 let box=select('.mast .row')
 box.insertAdjacentHTML('afterbegin',btn(I('search',21),'searchMode(!searchOpen)','magnify','Search library'))
 const q=select('.barsearch input')
 q.onkeydown=e=>{if(e.key==='Escape'){e.preventDefault();if(form)searchMode(false);else{q.value='';findBooks('');q.blur()}}}
 q.insertAdjacentHTML('afterend',btn('Done','searchMode(false)','endQuery'))
}

let ratingKind=location.hash.includes('stacks')?1:0
const scored=()=>j.titles.filter(({id})=>score(id)>0).sort((a,b)=>score(b.id)-score(a.id))
function ratings(k){
 ratingKind=k
 dismiss(2)
 $$('#jstyle button').forEach((b,i)=>b.setAttribute('aria-pressed',i===k))
 const box=select('.ratingsBox')
 if(box){
  box.outerHTML=ratingPanel()
  let target=select('.ratingsBox'),container=select('.journal')
  target.classList.add('in')
  keepVisible()
  let top=(target.getBoundingClientRect().top-container.getBoundingClientRect().top)/(container.getBoundingClientRect().height/container.offsetHeight)
  container.scrollTo({top:container.scrollTop+top-container.offsetHeight*.26,behavior:paused?'instant':'smooth'})
  anim(target,[{opacity:.35,translate:'0 13px'},{opacity:1,translate:'0 0'}])
 }else ratingsList()
}
function ratingsList(half=0){
 const rated=scored().filter(b=>!half||half===score(b.id))
 const rest=j.titles.filter(({id})=>!score(id))
 const row=({id})=>btn('<img src="'+B(id).cover+'" alt=""><span>'+B(id).title+'<small>'+B(id).author+'</small></span><b>'+(score(id)?score(id)+' ★':'Rate')+'</b>','entry('+id+')','rateRow')
 panel(2,half?half+' stars':'Ratings',rated.map(row).join('')+(!half&&rest.length?'<h3 class="unscored">Not yet rated</h3>'+rest.map(row).join(''):''))
}
function hourPanel(){
 const avg=timeText(Math.round(j.t/j.days.length)),max=Math.max(...j.byHour),peak=j.byHour.indexOf(max)
 let step=[15,30,60,120,180,240,360,600,900,1200,1800,2400].find(v=>v*2>=max)||Math.ceil(max/120)*60
 let top=step*2
 const shortTime=v=>v<60?v+'m':v/60+'h'
 const bars=j.byHour.map((t,h)=>'<button data-hr="'+h+'" class="hour6'+(h===peak?' chosen6':'')+'" aria-pressed="'+(peak===h)+'" aria-label="'+clock(h)+' to '+clock(h+1)+', '+timeText(t)+'" onclick="showHour('+h+')" style="--ix:'+h+';--v:'+100*t/top+'%"><i></i></button>').join('')
 const axis=[0,6,12,18,24].map(h=>'<span style="left:'+h/24*100+'%">'+clock(h)+'</span>').join('')
 return card('hoursBox hourCard6','<div class="totaltime"><h3>Reading time</h3>'+totalText()+'<p>'+avg+' per reading day</p></div>'+
 '<div class="rhythm6"><div class="timeLabel6"><strong>By hour</strong>'+btn('Details '+I('right',14),'hourly()','slim')+'</div>'+
 '<div class="chartField6"><div class="hourGrid6"><div><span>'+shortTime(top)+'</span></div><div><span>'+shortTime(step)+'</span></div><div><span>0</span></div></div><div class="times6">'+bars+'</div><div class="hoursAxis6">'+axis+'</div></div>'+
 '<div class="readout6" aria-live="polite"></div></div>')
}
function showHour(h){
 const peak=j.byHour.indexOf(Math.max(...j.byHour))
 const read=select('.readout6')
 if(!read)return
 $$('.hour6',D2()).forEach((el,k)=>{el.classList.toggle('chosen6',k===h);el.setAttribute('aria-pressed',k===h)})
 read.innerHTML='<span><em></em>'+(h===peak?'Peak · ':'')+clock(h)+'–'+clock(h+1)+'</span><b>'+timeText(j.byHour[h])+'</b>'
}
function hookTime6(el){
 const area=el.querySelector('.times6')
 if(!area)return
 showHour(j.byHour.indexOf(Math.max(...j.byHour)))
 let pressed=null,dragged=false
 area.onpointerdown=e=>{pressed=e.clientX;dragged=false}
 area.addEventListener('click',e=>{if(dragged&&e.detail){e.preventDefault();e.stopPropagation()}dragged=false},true)
 area.onpointermove=e=>{
 if(!e.buttons||pressed===null)return
 if(Math.abs(e.clientX-pressed)>4)dragged=true
 const b=area.getBoundingClientRect()
 showHour(Math.min(23,Math.max(0,Math.floor((e.clientX-b.x)/b.width*24))))
 }
 area.onkeydown=e=>{
 if(!['ArrowLeft','ArrowRight'].includes(e.key))return
 e.preventDefault()
 let i=(+e.target.dataset.hr+(e.key==='ArrowRight'?1:23))%24
 area.children[i].focus({preventScroll:true});showHour(i)
 }
}
function ratingPanel(){
 const list=scored(),avg=list.length?sum(list,x=>score(x.id))/list.length:0,n=list.length
 const pending=j.finished.filter(x=>!score(x.id))
 let header='<div class="bh"><h2>Ratings</h2>'+btn(n+' rated '+I('right',14),'ratingsList()','slim')+'</div>'
 const footer=pending.length?'<div class="pending">'+pending.map(x=>btn('<span>Rate '+B(x.id).title+'</span>'+I('right',17),'entry('+x.id+')')).join('')+'</div>':''
 const groups=range(10).map(i=>list.filter(({id})=>score(id)*2===i+1))
 const max=Math.max(...groups.map(a=>a.length))
 let body=''
 if(!n)body=btn('Rate a book '+I('right',17),'ratingsList()','noRating')
 else if(!ratingKind){
 if(n===1){
  const id=list[0].id
  body=btn('<div class="singleInfo"><div class="rateNumber">'+avg.toFixed(1)+'<span> / 5</span></div><div class="meter6">'+range(10).map(k=>'<i class="'+(k<avg*2?'active':'')+'" style="--ix:'+k+'"></i>').join('')+'</div><b>'+B(id).title+'</b><small>'+B(id).author+'</small></div><img src="'+B(id).cover+'" alt="">','entry('+id+')','oneRate6')
 }else{
 const columns=groups.map((g,i)=>{
 let r=(i+1)/2,c=g.length
 return '<button class="freq6 '+(c===max?'best6':'')+'" '+(c?'onclick="ratingsList('+r+')"':'disabled')+' aria-label="'+c+' books rated '+r+' stars" style="--ix:'+i+';--pct:'+100*c/max+'%"><span><i>'+(c?'<b>'+c+'</b>':'')+'</i></span><strong>'+r+'</strong></button>'
 }).join('')
 body='<div class="mean6"><div class="rateNumber">'+avg.toFixed(1)+'</div><span>★ Average</span></div><div class="freqs6">'+columns+'</div>'
 }
 }else{
 const rows=groups.map((g,i)=>{
 if(!g.length)return ''
 const r=(i+1)/2
 return btn('<strong>'+r.toFixed(1)+' <i>★</i></strong><span>'+g.slice(0,6).map(({id},k)=>'<img src="'+B(id).cover+'" alt="'+B(id).title+'" style="--ix:'+k+'">').join('')+'</span><b>'+g.length+'</b>'+I('right',16),g.length===1?'entry('+g[0].id+')':'ratingsList('+r+')','rank6')
 }).reverse().join('')
 body='<div class="mean6"><div class="rateNumber">'+avg.toFixed(1)+'</div><span>★ '+(n>1?'Average':'Your rating')+'</span></div>'+(n===1?btn('<img src="'+B(list[0].id).cover+'" alt=""><span><b>'+B(list[0].id).title+'</b><small>'+B(list[0].id).author+'</small></span>'+I('right',18),'entry('+list[0].id+')','singleStack6'):rows)
 }
 return card('ratingsBox graph6 '+(ratingKind?'stacks6':'signal6'),header+body+footer)
}

function starlight(el){
 hookTime6(el);
 keepVisible()
 const top=el.querySelector('.hoursBox')
 top.insertAdjacentHTML('afterbegin',ribbons());for(let [i,e] of [...el.querySelectorAll('.jrbook,.season')].entries())e.style.setProperty('--k',i);
 top.insertAdjacentHTML('afterbegin','<div class="veil" aria-hidden="true"><i></i><i></i><i></i></div>')
 let mount=el.querySelector('.mount svg')
 if(mount){
 let bands=Array.from(mount.querySelectorAll('path'))
 for(let [k,path] of bands.entries()){
  let shine=path.cloneNode()
  shine.setAttribute('pathLength',1)
  shine.setAttribute('stroke','white')
  shine.setAttribute('class','crest')
  mount.append(shine)
 }
 }
 for(const plot of $$('.curve',el)){
 let p=plot.querySelector('path[stroke]').cloneNode()
 p.setAttribute('stroke','#fff5ed');p.setAttribute('stroke-width',4)
 p.setAttribute('class','comet');plot.append(p)
 }
}
function ribbons(){
 let paths=range(22).map(k=>{
  const y=k*2.7
  return '<path d="M-60 '+(118+y)+' C180 '+(174-y)+' 264 '+(-5+y)+' 442 '+(62+y)+' S700 '+(130-y)+' 990 '+(5+y)+'" stroke-width="2.8" opacity="'+(.25*Math.sin(k*Math.PI/21)).toFixed(2)+'"/>'
 }).join('')
 return '<svg viewBox="0 0 720 200" preserveAspectRatio="none" class="silk" aria-hidden="true"><defs><linearGradient id="lumen"><stop stop-color="#fc76d8" stop-opacity="0"/><stop offset=".26" stop-color="#ff97ea"/><stop offset=".53" stop-color="#5aeeff"/><stop offset=".79" stop-color="#b6aeff"/><stop offset="1" stop-color="#ff78bd" stop-opacity="0"/></linearGradient></defs><g stroke="url(#lumen)" fill="none">'+paths+'</g></svg>'
}
let visibility5
function keepVisible(){
 if(visibility5)visibility5.disconnect()
 if(manual)return
 visibility5=new IntersectionObserver(items=>items.forEach(a=>a.target.classList.toggle('rest',!a.isIntersecting)),{root:select('.journal'),rootMargin:'72px'})
 $$('.issue .block',D2()).forEach(el=>visibility5.observe(el))
}

let pinned=true,layout=0
function desk(value) {
 layout=value
 if(dock)setDock(false)
 select('.scroller').scrollTop=0
 applyLayout()
 for(const a of ['.hero','.grid','.shelf'])anim(select(a),[{opacity:.4,translate:'0 4px'},{opacity:1,translate:'none'}],250)
}
function applyLayout(){
 const d=D2(),active=form===2
 d.classList.toggle('desk',false)
 d.classList.toggle('work',active)
 d.dataset.layout=layout
 document.body.classList.toggle('isWide',form===2)
 setGeometry()
 if(screenId===0)fit(2)
}

const checks=new Set()
let source='Grimmory',dock=false,term='',matches=[]
function tablet(){
 Object.assign(icons,{folder:'M2 7V5a1 1 0 0 1 1-1h6l2 2h10a1 1 0 0 1 1 1v12a1 1 0 0 1-1 1H3a1 1 0 0 1-1-1Z',plus:'M4 12h16M12 4v16'})
 let items=[['Grimmory','cloud',"library('Grimmory')"],['Local','folder',"library('Local')"],['Add','plus',"panel(2,'Add source','<p>Connect a server in the app. This preview uses sample books.</p>')"],['Lists','list','aux(2,1)'],['Journal','history','go(2)'],['Settings','gear','themePanel()']]
 D2().insertAdjacentHTML('beforeend','<div class="railnav" role="navigation" aria-label="Sources and tools">'+items.map(([t,i,c])=>btn(I(i,23)+'<span>'+t+'</span>',c)).join('')+'</div><div class="dock"></div>')
 select('.mast').insertAdjacentHTML('afterbegin','<label class="barsearch">'+I('search',21)+'<input type="search" aria-label="Search current source" placeholder="Search Grimmory" oninput="findBooks(this.value)" onkeydown="if(event.key===\'Escape\'){this.value=\'\';findBooks(\'\');this.blur()}"></label>')
 select('.titlebar button').onclick=()=>form?setDock(!dock):choice(2,0)
 document.addEventListener('keydown',e=>{if(!form||screenId!==0)return;if((e.ctrlKey||e.metaKey)&&e.key.toLowerCase()==='f'){e.preventDefault();searchMode(true)}else if(e.key==='Escape'&&dock&&!select('.sheet,.reader')&&e.target.tagName!=='INPUT')setDock(false)},true)
}
function library(name){
 if(source!==name){
 source=name;checks.clear();dock=false;term='';states[1].filter=0
 let q=select('.barsearch input');q.value='';q.placeholder='Search '+source
 select('.mast .pill').innerHTML=I(name==='Local'?'folder':'cloud',19)+name+I('down',14)
 catalog(2)
 }
 go(0);highlightNav()
}
function highlightNav(){
 $$('.railnav button').forEach(el=>{if(el.textContent===(screenId===2?'Journal':source))el.setAttribute('aria-current','page');else el.removeAttribute('aria-current')})
}
function findBooks(v){term=v.trim().toLowerCase();catalog(2);fit(2);select('.scroller').scrollTop=0}
function setDock(value){const a=anchor6();dock=value;catalog(2);fit(2);restore6(a)}
function checkOne(key){checks.has(key)?checks.delete(key):checks.add(key);catalog(2);select('.scroller').scrollTop=0}
function resetFilters(){checks.clear();states[1].filter=0;catalog(2)}
const groupData=[['status','Reading status',['Unread','In progress','Finished']],['language','Language',['en','ru']],['format','Format',['EPUB','PDF','CBZ']],['genres','Genre',['Fantasy','Mystery','Adventure','Romance','Science Fiction']]]
function matchesTag(id,group,v){let b=B(id);return group==='status'?(pct(id)===100?'Finished':pct(id)?'In progress':'Unread')===v:group==='genres'?b.genres.includes(v):b[group]===v}
function drawDock(){
 let el=select('.dock'),y=el.scrollTop
 el.innerHTML='<div class="bar"><h2>Filters</h2>'+ico('close','setDock(false)','Close filters')+'</div><div class="bar"><span>'+matches.length+' of '+order.length+' titles</span>'+btn('Clear all','resetFilters()')+'</div>'+groupData.map(([key,title,values])=>'<h3>'+title+'</h3>'+values.map(v=>{let count=order.filter(i=>matchesTag(i,key,v)).length;return count?'<label><input type="checkbox" '+(checks.has(key+'|'+v)?'checked':'')+' onchange="checkOne(\''+key+'|'+v+'\')">'+(v==='en'?'English':v==='ru'?'Russian':v)+'<span>'+count+'</span></label>':''}).join('')).join('')
 el.scrollTop=y
}
function catalog(n){
 const d=D2(),{filter,sort}=states[1]
 let ids=[order,reading,done,fresh][filter].slice()
 if(form){
 if(term)ids=ids.filter(i=>[B(i).author,B(i).title,...B(i).genres,...B(i).tags].join(' ').toLowerCase().includes(term))
 for(let [key] of groupData){const values=[...checks].filter(x=>x.startsWith(key+'|')).map(x=>x.split('|')[1]);if(values.length)ids=ids.filter(i=>values.some(v=>matchesTag(i,key,v)))}
 }
 if(sort){let key=['','title','author'][sort];ids.sort((a,b)=>B(a)[key].localeCompare(B(b)[key]))}
 matches=ids;d.classList.toggle('docked',!!form&&dock);applyLayout();d.classList.toggle('resultsOnly',!!form&&(dock||!!term))
 select('.grid').innerHTML=ids.map(i=>tile(2,i)).join('')||'<p class="emptyMsg">No matching titles</p>'
 select('.titlebar h3').innerHTML=(form&&term?'Search results':filter?['','Reading','Finished','Unread'][filter]:'All titles')+' <small>'+ids.length+'</small>'
 select('.titlebar button').classList.toggle('chosen',!!filter||!!form&&!!checks.size)
 select('.titlebar button').setAttribute('aria-expanded',!!form&&dock)
 updateActions()
 if(form)select('.context').insertAdjacentHTML('beforeend',[...checks].map(x=>btn(x.split('|')[1]+' ×',"checkOne('"+x+"')",'','Remove '+x.split('|')[1])).join(''))
 if(form&&dock)drawDock()
}

function dismiss(n){get(n,'.sheet,.reader')?.remove();for(const e of $$('.scroller,.mast,nav,.journal,.railnav,.dock',D(n)))e.inert=false}
function panel(n,title,content){dismiss(n);for(const e of $$('.scroller,.mast,nav,.journal,.railnav,.dock',D(n)))e.inert=true
D(n).insertAdjacentHTML('beforeend',`<div class="sheet" onclick="if(event.target===this)dismiss(${n})"><div role="dialog"><div class="bar"><h2>${title}</h2>${ico('close','dismiss('+n+')','Close')}</div>${content}</div></div>`)}
function choice(n,k){if(k)return sorting();let key=k?'sort':'filter';panel(n,k?'Sort by':'Reading status',(k?S:F).map((t,j)=>btn('<span>'+t+'</span>'+(states[n-1][key]===j?I('check',19):''),"choose("+n+",'"+key+"',"+j+")",'option')).join(''))}
function choose(n,k,j){states[n-1][k]=j;dismiss(n);catalog(n)}
function details(n,i){panel(n,'Book details',book(i,'large')+'<h2>'+B(i).title+'</h2><p>'+B(i).author+' · '+B(i).format+'</p><p>'+status(i)+' · '+B(i).pages+' pages</p>'+btn(I('book',19)+action(i)+(reading.includes(i)?' on page '+page(i):''),'read('+n+','+i+')','push'))}
function list(n,ids){return ids.map(i=>btn((missing&&i===current?'':('<img src="'+B(i).cover+'" alt="">'))+'<span>'+B(i).title+'</span>'+I('right',17),'details('+n+','+i+')','option')).join('')}
function seeAll(n){let f=states[n-1].finished;panel(n,f?'Finished':'In progress',list(n,f?done:reading))}
function aux(n,k){
if(k===0||k===2){go(k);return}if(k===3){themePanel();return}if(!k){get(n,'.scroller').scrollTo({top:0,behavior:paused?'instant':'smooth'});return}
if(k===7)return options6();let titles=['','Lists','Journal','Settings','Search','Grimmory','Downloads','Library options']
if(k===4){panel(n,'Search','<input placeholder="Title or author" oninput="lookup('+n+',this.value)"><div class="results">'+list(n,order)+'</div>');get(n,'.sheet input').focus({preventScroll:true});return}
panel(n,titles[k],'<p>This study covers Library and Journal. '+titles[k]+' stays in its current place.</p>')
}
function lookup(n,q){get(n,'.results').innerHTML=list(n,order.filter(i=>(B(i).title+' '+B(i).author).toLowerCase().includes(q.toLowerCase())))||'<p>No matches</p>'}
function read(n,i,auto=false){openId=i;dismiss(n);for(const e of $$('.scroller,.mast,nav,.journal,.railnav,.dock',D(n)))e.inert=true
D(n).insertAdjacentHTML('beforeend',`<div class="reader"><div class="bar">${ico('left','leave('+n+')','Return to library')}${B(i).title}<span></span></div><article><small>Sample page</small><h2>The Road Inland</h2><p>Inland, the hills lifted their heads above a line of blue pines. To the west the sea was so still that the moon had made a second home in it.</p><p>She took the map from the pocket of her coat and held it up against the sky. All night she had followed the same faint line of ink. Now, as the sun began to rise, it was fading.</p><p>At the bend in the road she stopped. Someone had left a light on in the old ferry house.</p></article><small class="foot">${pct(i)===100?1:page(i)} / ${B(i).pages}</small></div>`)
if(!paused&&!auto)get(n,'.reader').animate([from(n),to],{duration:420,easing:'cubic-bezier(.18,.8,.2,1)'})}
const from=n=>({transform:'translate('+(234)+'px,125px) scale(.3,.22)',borderRadius:'30px',opacity:.1}),to={transform:'translate(0px,0px) scale(1,1)',borderRadius:'0px',opacity:1}
function land(n){if(paused)return;let b=get(n,'.heroCover'),f=b.animate([{translate:'0px -14px',scale:1.05},{translate:'0px 3px',offset:.65},{translate:'0px 0px',scale:1}],{duration:460,easing:'ease-out'})}
const clamp=x=>Math.max(0,Math.min(x,1)),ease=x=>1-Math.pow(1-clamp(x),3),pulse=(x,a,b,d)=>ease((x-a)/d)-ease((x-b)/d)
let current=20,missing=false,theme=0
const cache=new Map(), samples=[20,5,3,4,9,17,23,30], minutes={20:'37 min',5:'5 h 9 min',3:'1 h 12 min',4:'2 h 8 min',9:'1 h 50 min',17:'9 h 13 min',23:'4 h 50 min',30:'3 h 45 min'}
function art(i){let b=B(i);return missing&&i===current?'<span class="emptycover">'+b.title+'<span>'+b.author+'</span></span>':'<img alt="" draggable="false" src="'+b.cover+'">'}
function book(i,c=''){return '<span class="book '+c+'">'+art(i)+'</span>'}
function tile(n,i){
let p=pct(i),stat=p===100?'✓':p?p+'%':''
let rem=p===100?'<strong>Finished</strong>':p?'<strong>'+(B(i).pages-page(i))+' pages</strong>left':''
return btn(book(i)+(p&&p<100?'<span class="mini" style="--pct:'+p+'%"></span>':'')+'<span class="remaining">'+rem+'</span>'+(n===1||n===3?'<span class="barline" style="--pct:'+p+'%"><i></i></span>':'')+'<b class="'+(B(i).title.length>18?'multiline':'')+'" >'+B(i).title+'</b><small>'+B(i).author+'</small><em>'+stat+'</em>'+(n===2?'<span class="pct"><svg viewBox="0 0 44 44" fill="none" stroke-width="3.5"><circle cx="22" cy="22" r="19" stroke="var(--line)"/><circle class="ring" cx="22" cy="22" r="19" stroke="var(--a)" transform="rotate(-90 22 22)" stroke-linecap="round" pathLength="100" stroke-dasharray="'+p+' 100"/></svg>'+stat+'</span>':''),'details('+n+','+i+')','tile',B(i).title)
}
async function extract(i){
if(cache.has(i))return cache.get(i)
try{
const img=new Image();img.src=B(i).cover;await img.decode()
let c=document.createElement('canvas');c.width=48;c.height=72;let ctx=c.getContext('2d',{willReadFrequently:true});ctx.drawImage(img,0,0,48,72);let d=ctx.getImageData(0,0,48,72).data
let bins=Array.from({length:24},()=>({w:0,n:0,x:0,y:0,r:0,g:0,b:0}))
for(let k=0;k<d.length;k+=4){
let r=d[k],g=d[k+1],b=d[k+2],hi=Math.max(r,g,b),lo=Math.min(r,g,b),ch=hi-lo
if(ch<22||hi<48||d[k+3]<180)continue
let hue=(60*(hi===r?(g-b)/ch:hi===g?2+(b-r)/ch:4+(r-g)/ch)+360)%360, q=bins[Math.round(hue/15)%24]
let w=Math.pow(ch/100,2.1)*(.35+hi/255);q.n++;q.w+=w;q.x+=Math.cos(hue*Math.PI/180)*w;q.y+=Math.sin(hue*Math.PI/180)*w;q.r+=r*w;q.g+=g*w;q.b+=b*w
}
let best=bins.filter(b=>b.n>24).sort((a,b)=>b.w-a.w)[0];if(!best)return null
let res={h:Math.round((Math.atan2(best.y,best.x)*180/Math.PI+360)%360),source:'#'+[best.r,best.g,best.b].map(x=>Math.round(x/best.w).toString(16).padStart(2,'0')).join('')};cache.set(i,res);return res
}catch{return null}
}
function updateHero(n){
let b=B(current),name=b.title
let f=get(n,'.feature')
f.innerHTML=book(current,'heroCover')+'<span class="meta">Continue reading · Yesterday</span><strong class="name"><span class="'+(name.length>16?'long':'')+'">'+name+'</span></strong><span class="author">'+b.author+'</span><span class="pageNo">Page '+page(current)+' of '+b.pages+'</span><span class="track"><i style="width:'+pct(current)+'%"></i></span><span class="stats"><b>'+pct(current)+'%</b><span>'+minutes[current]+' left</span></span>'
fit(n)
f.setAttribute('aria-label','Resume '+b.title)
f.onclick=()=>read(n,current);get(n,'.more').onclick=()=>details(n,current);get(n,'.more').setAttribute('aria-label',b.title+' details')
}
function fit(n){
const el=get(n,'.name span')
if(!el||!el.offsetWidth)return
el.style.removeProperty('font-size')
let size=parseFloat(getComputedStyle(el).fontSize)
while((el.offsetHeight>el.parentNode.offsetHeight||el.scrollWidth>el.clientWidth+1)&&size>19){el.style.fontSize=--size+'px'}
}
const n=2
let applied=null,openId=null,moving=false,started=0,token=0,temp=[],isDemo=false,heroActive=true
const D2=()=>D(2),select=q=>get(2,q),anim=(el,keyframes,duration=320)=>{if(!paused&&!manual&&el)return el.animate(keyframes,{duration,easing:'cubic-bezier(.18,.8,.18,1)'})}
function artSample(t){return '<span class="sample" style="--back:'+t.background+';--tint:'+t.primary+'"><i></i></span>'}
function themePanel(){panel(2,'App theme','<div class="themegrid">'+themes.map((t,i)=>btn(artSample(t)+t.name,'pickTheme('+i+');dismiss(2)',theme===i?'selected':'')).join('')+'</div>')}
function pickTheme(i){
theme=i;let t=themes[theme];$('#theme').value=i
for(const [k,v] of Object.entries(t))if(typeof v==='string'&&v.startsWith('#'))D2().style.setProperty('--'+k,v);D2().style.setProperty('--handle',t.dark?'color-mix(in srgb,var(--fg) 25%,var(--bg))':'#fff')
$$('#themes button').forEach((el,k)=>el.setAttribute('aria-pressed',k===i))
if(!applied)light(null);D2().dataset.dark=t.dark;if(j)renderJournal(true)
}
function light(sample){
applied=sample
const t=themes[theme],a=select('.art'),h=sample?.h??0
let blue=h>204&&h<304,magenta=h>=304||h<15
let base=sample?'hsl('+h+' 95% '+(blue?76:magenta?72:64)+'%)':t.primary
let hi=sample?'hsl('+((h+22)%360)+' 100% '+(blue?88:82)+'%)':'color-mix(in srgb,'+base+' 60%, white)'
let lo=sample?'hsl('+((h+341)%360)+' 100% '+(blue?70:magenta?67:64)+'%)':'color-mix(in srgb,'+base+' 78%, '+t.primaryContainer+')'
let extra=sample?'hsl('+((h+7)%360)+' 100% '+(blue?82:78)+'%)':t.secondary
if(!sample){
let rgb=base.slice(1).match(/../g).map(s=>parseInt(s,16)/255).map(v=>v<=.04045?v/12.92:((v+.055)/1.055)**2.4)
if(rgb[0]*.2126+rgb[1]*.7152+rgb[2]*.0722<.39){base='color-mix(in srgb,'+t.primary+' 43%,white)';hi=t.primaryContainer;lo='color-mix(in srgb,'+t.primary+' 48%, white)';extra='color-mix(in srgb,'+t.primary+' 20%,white)'}
}
for(let [k,v] of Object.entries({heroBase:base,glow:hi,heat:lo,wash:extra}))a.style.setProperty('--'+k,v)
a.style.backgroundColor=base
$('output').innerHTML='<i style="background:'+(sample?.source||t.primary)+'"></i>'+(sample?'Cover accent · '+sample.source.toUpperCase():'Theme fallback · '+t.name)
}
function ambient(t){
const a=select('.art')
a.style.setProperty('--w',Math.sin(t*.00089).toFixed(4))
a.style.setProperty('--v',Math.cos(t*.00089).toFixed(4))
}
async function selectBook(i,blank=false,keep=false){
const seq=++counter
let source=blank?null:await extract(i)
if(seq!==counter)return
for(const prior of $$('.art.previous',D2()))prior.remove();let prev=select('.art'),copy
if(!paused&&!manual&&applied!==undefined&&prev.style.backgroundColor){
copy=prev.cloneNode(true);copy.classList.add('previous');prev.after(copy)
}
current=i;missing=blank;light(source)
if(copy){const a=anim(copy,[{opacity:1},{opacity:0}],600);a.onfinish=()=>copy.remove()}
shelfIds=[5,3,20,4,17,9,23,30].filter(id=>id!==current)
order=[current,...shelfIds,...all.filter(j=>!reading.includes(j))]
$('#current').value=i;$('#blank').checked=blank
$$('#books button').forEach((el,k)=>el.setAttribute('aria-pressed',samples[k]===i))
if(!keep)states[1].finished=false
dismiss(2);updateHero(2);switchShelf(2,states[1].finished,true);catalog(2)
select('.scroller').scrollTop=0;select('.shelf').scrollLeft=0
anim(select('.heroCover'),[{translate:'0px 6px',opacity:.68},{translate:'0px 0px',opacity:1}],330)
anim(select('.name'),[{opacity:.25,translate:'0 4px'},{opacity:1,translate:'0 0'}],245)
anim(select('.track i'),[{transform:'scaleX(0)'},{transform:'scaleX(1)'}],540)
fit(2)
}
function leave(n){
let r=get(n,'.reader'),i=openId;const close=()=>{dismiss(n);if(i!==current&&reading.includes(i))selectBook(i);else if(screenId===0)land(n)}
let a=anim(r,[to,from(n)],290)
if(a)a.onfinish=()=>{if(r.isConnected)close()};else close()
}
function pause(){
if(reduced)return
paused=!paused;document.body.classList.toggle('paused',paused);$('#pause').textContent=paused?'Play motion':'Pause motion'
}
function stopDemo(){}
function tick(ms){
if(ms-last>31){let dt=Math.min(75,ms-last);last=ms
if(!paused&&!manual&&!document.hidden&&screenId===0&&!focused&&!dock&&heroActive&&!select('.reader,.sheet')){time+=dt;ambient(time)}}
requestAnimationFrame(tick)
}
async function init(){
$('#theme').innerHTML=themes.map((t,i)=>'<option value="'+i+'">'+t.name+'</option>').join('')
$('#themes').innerHTML=themes.map((t,i)=>'<button aria-label="'+t.name+'" title="'+t.name+'" style="--back:'+t.background+';--tint:'+t.primary+'" onclick="pickTheme('+i+')"><i></i></button>').join('')
$('#current').innerHTML=samples.map(i=>'<option value="'+i+'">'+B(i).title+'</option>').join('')
$('#books').innerHTML=samples.map(i=>btn('<img alt="" title="'+B(i).title+'" src="'+B(i).cover+'">','selectBook('+i+')','',B(i).title)).join('')
$('main').insertAdjacentHTML('beforeend',shell(2));devices=[null,$('.device')];decorate();newToolbar();setup6()
const sc=select('.scroller')
sc.addEventListener('scroll',()=>{heroActive=(form===2&&pinned)||sc.scrollTop<326;D2().classList.toggle('scrolled',sc.scrollTop>83);D2().style.setProperty('--snap',clamp((sc.scrollTop-10)/75))},{passive:true})
if(reduced){document.body.classList.add('paused');$('#tour').disabled=true;$('#pause').disabled=true;$('#pause').textContent='Motion off'}
pickTheme(0);size(form);ambient(1100);await selectBook(5);await document.fonts.ready;resize();renderJournal();go(startScreen)
document.addEventListener('pointerdown',e=>{if(isDemo&&!e.target.closest('#tour'))stopDemo()},true)
document.addEventListener('keydown',e=>{if(isDemo&&e.key!=='Tab')stopDemo();if(e.key==='Escape'){if(select('.reader'))leave(2);else dismiss(2)}})
window.addEventListener('resize',resize)
window.ready=true;requestAnimationFrame(tick)
}
init()
const rail=select('.shelf')
let drag=null,moved=false
rail.addEventListener('pointerdown',e=>{if(form===2&&pinned||e.pointerType!=='mouse'||e.button)return;moved=false;drag=[e.clientX,rail.scrollLeft]})
rail.addEventListener('pointermove',e=>{if(!drag)return
 const dx=e.clientX-drag[0]
 if(!moved&&Math.abs(dx)<6)return
 if(!moved){moved=true;rail.setPointerCapture(e.pointerId);rail.style.scrollSnapType='none'}
 rail.scrollLeft=drag[1]-dx
})
function endDrag(){if(!drag)return;drag=null
 if(moved){let x=rail.scrollLeft;rail.style.scrollSnapType='';rail.scrollTo({left:[...rail.children].map(c=>c.offsetLeft-rail.firstElementChild.offsetLeft).reduce((a,b)=>Math.abs(a-x)<Math.abs(b-x)?a:b),behavior:paused?'instant':'smooth'});setTimeout(()=>moved=false,50)}
}
window.addEventListener('pointerup',endDrag);window.addEventListener('pointercancel',endDrag)
rail.addEventListener('click',e=>{if(moved){e.preventDefault();e.stopPropagation()}},true)
