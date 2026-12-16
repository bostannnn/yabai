// Resolve shared roles once, without the browser or a platform colour library.
const rgb=hex=>hex.slice(1).match(/../g).map(pair=>parseInt(pair,16))
const mix=(from,to,n)=>'#'+rgb(from).map((part,i)=>Math.round(part*n+rgb(to)[i]*(1-n)).toString(16).padStart(2,'0')).join('')
function ratio(a,b){
 const light=hex=>rgb(hex).reduce((sum,c,i)=>{
   c/=255
   return sum+[.2126,.7152,.0722][i]*(c<=.04045?c/12.92:((c+.055)/1.055)**2.4)
 },.05)
 return Math.max(light(a)/light(b),light(b)/light(a))
}
function resolve(tokens){
 const palettes=tokens.palettes.map(p=>{
   const hc=p.key==='high_contrast',fg=p.onBackground,bg=p.background
   const colors={...p,action:p.primary,onAction:p.onPrimary,
     raised:mix(bg,fg,.94),muted:hc?fg:mix(fg,bg,.64),
     ...tokens.status[p.dark?'dark':'light'],...tokens.overrides[p.key]}
   if(hc)for(const k of ['positive','alert','highlight','danger'])colors[k]=fg
   const contrast={}
   for(const role of ['onBackground','muted','action','onAction','positive','alert','highlight','danger']){
     const ground=role==='onAction'?colors.action:bg
     contrast[role]=+ratio(colors[role],ground).toFixed(2)
   }
   return {...colors,contrast}
 })
 return {...tokens,palettes}
}
function styles(t){
 const props=Object.entries(t.dimensions).map(([k,v])=>'--'+k+'Px:'+v+'px')
 const type=n=>Object.entries(t.type).map(([k,v])=>'--'+k+'Size:'+v[n]+'px;--'+k+'Weight:'+v[2]).join(';')
 return '.device{'+props.join(';')+';'+type(0)+'}.device.pad{'+type(1)+'}'
}
module.exports={resolve,styles,ratio}
