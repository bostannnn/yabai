async function qa6(){
 const err=[],check=(v,k)=>{if(!v)err.push(k)},Q=select
 const rect=q=>Q(q).getBoundingClientRect()
 const hit=q=>{const b=rect(q);return document.elementFromPoint(b.x+b.width/2,b.y+b.height/2)?.closest('button')===Q(q)}
 const columns=[],meta=[]
 manual=true;go(0)
 for(let f of [2,0,1]){
  size(f)
  for(let mode of [0,1]){
   let list=[]
   const measure=()=>['.hero','.name span','.heroCover','.track','.tabs','.shelf .tile','.shelf .tile .book'].map(q=>JSON.stringify(rect(q))).join()
   const p=measure()
   for(let z=0;z<5;z++){
    density(z)
    list.push(+D2().style.getPropertyValue('--cols'))
    check(p===measure(),'change '+f+' '+mode+' '+z)
    check(rect('.grid').width>=Q('.grid').scrollWidth*(rect('.grid').width/Q('.grid').offsetWidth)-1,'overflow grid '+f+' '+z)
    check(!mode||!Q('.hero').offsetHeight,'not hidden')
    check(hit('.paneBtn'),'button '+f+','+z)
   }
   columns.push(list)
   density(2);Q('.paneBtn').click()
   check(focused===!mode,'focus toggle')
  }
  if(f){
   check(hit('.magnify'),'search btn')
   Q('.magnify').click();check(document.activeElement===Q('.barsearch input'),'search focus')
   findBooks('glass');check(matches.length===2,'search')
   check(hit('.endQuery'),'search end '+f)
   searchMode(false)
   check(hit('.titlebar button')||f===1,'filter')
   setDock(true);checkOne('language|ru');check(matches.length===4,'filter')
   resetFilters();setDock(false)
  }
  Q('.titlebar button:last-child').click()
  check(Q('.sizer'),'sort sheet');slideSize(3);dismiss(2)
 }
 size(2);density(2)
 Q('.tabs button:nth-child(2)').click()
 Q('.shelf').scrollTop=114;let t=Q('.shelf').scrollTop
 density(1);check(Q('.shelf').scrollTop===t,'shelf scroll')
 density(3);Q('.scroller').scrollTop=410;const a=anchor6()
 toggle6();check(Q('.tabs').classList.contains('finished'),'switch')
 check(Q('.grid').children[a.i].getBoundingClientRect().bottom>=rect('.scroller').top,'lost place')
 toggle6();check(Q('.shelf').scrollTop===t,'shelf scroll on focus')
 go(2)
 for(let f of [0,1,2]){
  size(f)
  for(let m of [11,10,0,12]){
   if(m===12)setPeriod(true);else jumpMonth(m)
   for(let v of [0,1]){
    ratings(v)
    let e=Q('.journal')
    check(e.scrollWidth<=e.offsetWidth+1,'wide '+[f,v,m])
    for(let b of $$('.ratingsBox :is(.freqs6,.rank6,.singleStack6,.oneRate6), .rhythm6,.totaltime,.clocknum,.mean6',e))check(b.scrollWidth<=b.offsetWidth+2,'box '+b.className+' '+[f,v,m]+' '+b.scrollWidth+'/'+b.offsetWidth)
    if(f&&[11,12].includes(m))meta.push([f,m,v,Q('.alpha').offsetHeight,Q('.beta').offsetHeight])
    check($$('.hour6').length===24,'hours')
    Q('.hour6').click();check(Q('.readout6 b').textContent===timeText(j.byHour[0]),'label')
    check($$('#jstyle button').length===2,'controls')
   }
  }
 }
 ratings(0);Q('.freq6:nth-child(9)').click()
 check($$('.rateRow').length===1,'4.5 rating');Q('.rateRow').click();stars(4);saveEntry(15);check(score(15)===4,'save')
 return {err,columns,meta}
}
