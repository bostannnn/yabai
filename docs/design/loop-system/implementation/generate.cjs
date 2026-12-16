const assert=require('node:assert/strict'),fs=require('node:fs')
const load=file=>fs.readFileSync(file,'utf8')
const {groups,routes,phases,work,components,patterns}=new Function(['screens/inventory.js','implementation/plan.js','patterns/catalog.js'].map(load).join('\n')+';return {groups,routes,phases,work,components,patterns}')()
const seen=new Set()
for(const w of work){
 if(w.depends!=='–')for(const ref of w.depends.split(' '))assert(seen.has(ref),'Invalid dependency '+ref)
 assert(!seen.has(w.id));seen.add(w.id)
}
assert.deepEqual(work.flatMap(w=>w.scenes).sort(),Object.keys(routes).sort(),'Every scene must be assigned exactly once')
for(const [title,key,desc,more] of [...components,...patterns]){
 for(const k of [key,...more.split(' ')])assert(Object.hasOwn(routes,k)||load('components/specimens.js').includes('views.'+k+'='),'Unknown example '+k)
}
const android=name=>name.includes('/')||name==='app'?name:'app/src/main/java/com/example/unifiedreader/'+name+'.kt'
const swift='../../../ios/YabaiKit/Sources/'
const ios=name=>name==='—'?'':name.startsWith('Feature')||name.startsWith('Yabai')?name:'YabaiApp/'+name+'.swift'
const quote=v=>'"'+v.replaceAll('"','""')+'"'
const ledger=[['Phase','Step','Step title','Scene','Label','Design','Android entry','iOS entry relative to Sources','Coverage notes','Acceptance check']]
const target=(s,n)=>'../screens/Yabai.html?view='+s+'&size='+n
let md=load('implementation/intro.md').trim()+'\n'
for(const [i,title] of phases.entries()){
 md+='\n## '+i+' · '+title+'\n'
 for(const w of work.filter(w=>w.phase===i)){
  const a=android(w.android),b=ios(w.ios)
  md+='\n### '+w.id+'　'+w.name+'\n\n'
  md+='Depends on '+(w.depends==='–'?'the design baseline':w.depends.split(' ').join(', '))+'.\n\n'
  md+='[Android · '+w.android+'](../../../../'+a+')　'+(b?'[iOS · '+w.ios+'](../'+swift+b+')':'Android only')+'\n\n'+w.check+'\n'
  if(w.scenes.length)md+='\n'+w.scenes.map(s=>'['+routes[s]+']('+target(s,0)+')').join(' · ')+'\n'
  for(const s of w.scenes)ledger.push([title,w.id,w.name,s,routes[s],target(s,0),a,b,!b?'Android only':s==='quick'?'iOS long press, Android item menu':s==='share'?'System handoff preview':'Check platform parity',w.check])
 }
}
fs.writeFileSync('implementation/coverage.csv',ledger.map(row=>row.map(quote).join(',')).join('\n')+'\n')
fs.writeFileSync('implementation/ROADMAP.md',md)
console.log(work.length,'steps,',ledger.length-1,'unique scenes')
if(process.argv.includes('--owners')){
 for(const w of work){
  assert(fs.existsSync('../../../'+android(w.android)),w.android)
  if(ios(w.ios))assert(fs.existsSync(swift+ios(w.ios)),w.ios)
 }
 console.log('All source entry paths exist in this checkout')
}
