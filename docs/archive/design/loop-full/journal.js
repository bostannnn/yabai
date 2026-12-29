function starsY(i){
 return band('Your rating',score(i)?score(i).toFixed(1)+' ★':'Tap to rate')+'<div class="starScale">'+range(10).map(k=>act('<span>★</span>',()=>{journalScores[i]=score(i)===(k+1)/2?0:(k+1)/2;renderJournal(true);paint()},(score(i)*2>k?'filled ':'')+(k%2?'half2':''),((k+1)/2)+' stars')).join('')+'</div>'
}
function reviewBox(i){return starsY(i)+area('Private review',reviews,i,'Only you can see this')}
function journalBook(i){push('review',{i})}
function journalYear(year=true){annual=year;period=11;renderJournal();home(2)}
views.review=({i})=>{
 const ds=historyDays.flat().filter(x=>x.t&&x.id===i).reverse()
 return sheet('Reading journal',item(i,()=>detail(i),'Open in library')+reviewBox(i)+band('Sessions',timeText(sum(ds,x=>x.t)))+(ds.map(x=>info(x.d+' '+short(x.m),x.p+' pages · '+timeText(x.t))).join('')||hint('No sessions recorded yet.'))+row('Remove from journal',()=>ask('Remove this history?','Ratings and reviews on your server stay.','Remove',()=>{
 ds.forEach(x=>Object.assign(x,{p:0,t:0,finished:0}));journalScores[i]=0;delete reviews[i];trail.length=0;renderJournal(true);paint();toast('Removed from journal')
 }),'','',I('close'),'danger'),primary('Done',pop))
}
views.day=({x})=>{
 const minutes=x.h*60+x.t, end=pad2(Math.floor(minutes/60)%24)+':'+pad2(minutes%60)
 const summary='<div class="sessionStats"><div>'+over('Reading time')+heading(timeText(x.t))+'</div><div>'+over('Pages')+heading(x.p)+'</div></div>'
 const timeline='<div class="sessionLine">'+clock(x.h)+'<span></span>'+end+'</div>'
 return sheet(x.d+' '+moName(x.m),item(x.id,()=>entry(x.id),x.finished?'Finished':B(x.id).author)+summary+timeline)
}
views.chart=o=>{
 const hours=o.kind==='hours',time=hours||o.kind==='time',data=hours?j.byHour:annual?historyDays.map(a=>sum(a,x=>time?x.t:x.p)):j.allDays.map(x=>x.p)
 const max=Math.max(...data,1)
 const spark='<div class="sparkY">'+data.map((v,k)=>'<span style="--height:'+Math.max(3,100*v/max)+'%;--c:'+(v===max?'var(--gold)':v?'var(--ink)':'var(--hair)')+'"></span>').join('')+'</div>'
 const hero=over(annual?'2026':moName(period))+heading(time?timeText(sum(data,x=>x)):fmt(sum(data,x=>x))+' pages')+spark
 return sheet(hours?'Time by hour':time?'Time by month':annual?'Pages by month':'Pages by day',hero+data.map((v,k)=>{
 const label=hours?clock(k)+' – '+clock(k+1):annual?months[k]:short(period)+' '+(k+1)
 const fn=hours?()=>{pop();showHour(k)}:annual?()=>{pop();jumpMonth(k)}:v?()=>daySheet(k+1):null
 return row(label,fn,bar(v/max*100),time?timeText(v):fmt(v)+' pages','',v===max?'peakY':'')
 }).join(''))
}
views.titles=o=>{
 let ids=o.ids||j.finished.map(x=>x.id).reverse()
 if(o.wait)ids=ids.filter(i=>!score(i))
 return sheet(o.title||'Finished',(!o.ids?seg(['Finished','Waiting for a rating'],o.wait?'Waiting for a rating':'Finished',v=>{o.wait=v!=='Finished';paint()}):'')+
 (ids.map(i=>{let b=j.titles.find(x=>x.id===i);return item(i,()=>entry(i),b?timeText(b.t)+' · '+b.count+' days':B(i).author,score(i)?'<span class="ratingY">'+score(i)+' ★</span>':'Rate')}).join('')||empty('All caught up','Every finished title has a rating.')))
}
views.taste=o=>{
 const k=o.k||'Genre',ids=j.finished.map(x=>x.id),groups={}
 ids.forEach(i=>(k==='Writer'||k==='Artist'?comic(i)?[k==='Writer'?B(i).author:'M. Vale']:[]:values(i,k)).forEach(t=>(groups[t]??=[]).push(i)))
 return sheet('Most read',seg(['Genre','Author','About','Writer','Artist'],k,t=>{o.k=t;paint()})+(Object.entries(groups).sort((a,b)=>b[1].length-a[1].length).map(([v,a])=>row(esc(v),()=>push('titles',{title:v,ids:a}),'',a.length+' finished'+I('right',15),jacketGroup(a),'tasteRow')).join('')||hint('No finished comics in this period.')))
}
views.readtime=()=>{
 const parts=[false,true].map(c=>j.titles.filter(b=>comic(b.id)===c))
 return sheet('Reading time',heading(timeText(j.t))+parts.map((a,k)=>band(k?'Comics':'Books',timeText(sum(a,x=>x.t)))+bar(sum(a,x=>x.t)*100/j.t)+a.map(x=>item(x.id,()=>entry(x.id),B(x.id).format,timeText(x.t))).join('')).join(''))
}
views.logEmpty=o=>pageView('Journal',heading(o.new?'Journal':'2025')+empty(o.new?'Your first page awaits':'No reading in 2025',o.new?'Reading days, finished books and reviews will appear here.':'Your latest reading was in December 2026.',o.new?'Open library':'Go to December',()=>o.new?home():journalYear(false)))
function moreJournal(keep){
 if(!aggregate().days.length){select('.journal').innerHTML='<div class="flow">'+heading('Journal')+hint('No reading in this period.')+btn('Open library','go(0)','primary')+btn('See all of 2026','setPeriod(true)','minor')+'</div>';return}
 nativeJournal(keep)
 if(j.days.length===1){const label=select('.daysBox .bh');if(label)label.innerHTML=label.innerHTML.replace('days read','day read')}
 const container=select('.journal .beta')
 container.insertAdjacentHTML('beforeend','<div class="flow moreJ">'+btn('Books & comics  ›',"Y.journal(0)",'lineRow')+btn('Most read · All categories  ›',"Y.journal(1)",'lineRow')+btn('Finished lists  ›',"Y.journal(2)",'lineRow')+btn('Earlier periods  ›',"Y.journal(3)",'lineRow')+'</div>')
}
Y.journal=k=>push(['readtime','taste','listwin','logEmpty'][k])
function bindJournal(){
 renderJournal=moreJournal;entry=journalBook;daySheet=d=>{const x=historyDays[period][d-1];if(x?.t)push('day',{x})}
 hourly=()=>push('chart',{kind:'hours'});plotSheet=t=>push('chart',{kind:t?'time':'pages'})
 finishedSheet=()=>push('titles');facet=ids=>push('titles',{ids,title:'Finished titles'})
 ratingsList=h=>push('titles',{title:h?h+' stars':'Ratings',ids:j.titles.map(b=>b.id).filter(i=>!h||score(i)===h).sort((a,b)=>score(b)-score(a))})
}
Object.assign(scenes,{journal:()=>journalYear(),stacks:()=>{journalYear();ratings(1)},month:()=>journalYear(false),quiet:()=>push('logEmpty'),newlog:()=>push('logEmpty',{new:true}),sparse:()=>{historyDays[11].slice(1).forEach(x=>x.t=x.p=x.finished=0);journalYear(false)}})
for(const [k,f] of Object.entries({day:()=>daySheet(7),hours:()=>hourly(),daily:()=>plotSheet(false),monthly:()=>plotSheet(true),ratings:()=>ratingsList(),review:()=>entry(15),history:()=>entry(5),finished:()=>finishedSheet(),unrated:()=>push('titles',{wait:true}),taste:()=>push('taste'),listwin:()=>push('listwin'),readtime:()=>push('readtime')}))
 scenes[k]=()=>{if(k==='readtime'||k==='taste'){historyDays[10][6].id=6;historyDays[10][6].finished=6}journalYear(!['day','daily'].includes(k));f()}
