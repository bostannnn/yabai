// Merge complete rechecks over the baseline by scene, size and theme.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict')
const routes=new Function(fs.readFileSync(path.join(__dirname,'../screens/inventory.js'),'utf8')+';return routes')()
const tested=new Map()
for(const root of process.argv.slice(2)){
 const data=JSON.parse(fs.readFileSync(path.join(root,'checks.json')))
 assert.deepEqual(data.errors,[])
 for(const item of data.checks){
  assert.deepEqual(item.wide,[])
  tested.set([item.scene,item.form,item.theme].join('-'),item)
 }
}
const csv=['Scene,Size,Theme,Trail,Layout']
const size=['Phone','Portrait','Landscape'],theme={0:'Graphite',7:'Paper',2:'High Contrast'}
for(const scene of [...Object.keys(routes),'actionsKit','choicesKit','inputsKit','iconsKit']){
 for(const form of [0,1,2])for(const mode of [0,7,2]){
  const key=[scene,form,mode].join('-')
  assert(tested.has(key),'Missing '+key)
  csv.push([scene,size[form],theme[mode],tested.get(key).trail.join(' > '),'pass'].join(','))
 }
}
fs.writeFileSync(path.join(__dirname,'layouts.csv'),csv.join('\n')+'\n')
console.log(csv.length-1,'unique layouts including the four additional specimens')
