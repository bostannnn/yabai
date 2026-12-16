// Publish only complete browser runs. Copy selected, unretouched screenshots into the study.
const fs=require('node:fs'),path=require('node:path')
const dir=process.argv[2]
const {groups,routes}=new Function(fs.readFileSync('inventory.js','utf8')+';return {groups,routes}')()
const {checks,errors}=JSON.parse(fs.readFileSync(path.join(dir,'checks.json')))
if(errors.length||checks.some(c=>c.wide.length))throw Error('Check errors and overflow first')
const sizes=['Phone','Portrait','Landscape'],themes={0:'Graphite',7:'Paper',2:'High contrast'}
const saved='book series library filters journal review stacks chrome cbz pdf manual smart lists start downloads settings themes sort membership select text listpick refined facet rule pages applied group spacing paper layout fonts comicprefs chapters translate end broken waiting connect connected files failed switcher account sync cache order translation search hits quick day taste hours edit create clear coverfail signIn languages update checksum language model install'.split(' ')
const rows=['Group,Scene,Label,Phone Graphite,Phone Paper,Phone High contrast,Portrait Graphite,Portrait Paper,Portrait High contrast,Landscape Graphite,Landscape Paper,Landscape High contrast']
const cases=[0,1,2].flatMap(size=>[0,7,2].map(theme=>({size,theme})))
const link=(v,{size,theme})=>'Yabai.html?view='+v+'&size='+size+'&theme='+theme
fs.mkdirSync('proofs',{recursive:true})
const cells=Object.entries(groups).map(([group,items])=>'<h2>'+group+'</h2>'+Object.entries(items).map(([v,t])=>{
 const row=[group,v,t]
 let html='<div class="row"><b>'+t+'</b>'
 for(const c of cases){
 const {size,theme}=c,check=checks.find(x=>x.scene===v&&x.form===size&&x.theme===theme)
 if(!check)throw Error('Missing '+v+' '+size+' '+theme)
 row.push('pass');const name=v+'-'+size+'-'+theme+'.jpg'
 if(saved.includes(v))fs.copyFileSync(path.join(dir,name),'proofs/'+name)
 html+='<a href="'+link(v,c)+'" title="'+sizes[size]+' · '+themes[theme]+'">'+['Ph','Pt','Ls'][size]+' '+themes[theme][0]+'</a>'
 }
 rows.push(row.join(','))
 return html+'</div>'
}).join('')).join('')
fs.writeFileSync('coverage.csv',rows.join('\n')+'\n')
fs.writeFileSync('verification.html',`<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Yabai · Render checks</title>
<style>@font-face{font-family:Manrope;src:url(assets/manrope.ttf);font-weight:200 800}body{color-scheme:dark;background:#101114;color:#eee;font:560 16px/1.5 Manrope,sans-serif;max-width:1180px;margin:auto;padding:40px 4vw}a{color:#cdbfff;text-underline-offset:4px}h1{font-size:clamp(38px,6vw,80px);letter-spacing:-.06em;line-height:1.04}p{color:#cfccd7;max-width:72ch}h2{margin-top:42px}.row{display:grid;grid-template-columns:4fr repeat(9,1fr);align-items:center;gap:4px;border-top:1px solid #444;font-size:14px}.row a{padding:10px 0;text-align:center;text-decoration:none}.row a:hover{background:#29282e}.row a:nth-of-type(3n+1){color:#9df6dc}.proof{display:grid;gap:16px;grid-template-columns:1fr 1.65fr 2.7fr;align-items:center;margin-top:30px}.proof img{border-radius:8px;display:block;width:100%}select{font:inherit;background:#262531;border:0;border-radius:8px;padding:12px;max-width:100%}@media(max-width:750px){.row{grid-template-columns:repeat(3,1fr)}.row b{grid-column:span 3;padding:10px 0}.proof{grid-template-columns:1fr}.proof a:first-child{width:60%;margin:auto}}</style>
<a href="index.html">← Gallery</a>　<a href="coverage.csv">Download CSV</a>
<h1>${checks.length.toLocaleString('en-US')} renders<br>across ${Object.keys(routes).length} scenes</h1>
<p>Headless Chrome loaded each entry with reduced motion and waited for the fonts and app shell. No uncaught page errors or horizontal overflow above 4 px in the tested rows, headings, sheets and scroll containers. These checks cover initial layouts. Selected screenshots and separate interaction tests supplement them. They do not establish native parity or accessibility compliance.</p>
<h2>Captured screens</h2><select aria-label="Screen" id="sceneChoice">${saved.map(v=>'<option value="'+v+'">'+routes[v]+'</option>').join('')}</select> <select aria-label="Theme" id="themeChoice"><option value="0">Graphite</option><option value="7">Paper</option><option value="2">High contrast</option></select>
<div class="proof"></div><script>
function show(){document.querySelector('.proof').innerHTML=['Phone','Portrait','Landscape'].map((name,i)=>{let url='proofs/'+sceneChoice.value+'-'+i+'-'+themeChoice.value+'.jpg';return '<a href="'+url+'"><img alt="'+name+'" src="'+url+'"></a>'}).join('')}
document.onchange=show;show()</script>
<h2>Coverage</h2><p>Each link reopens its tested configuration. Ph, Pt and Ls mean phone, portrait tablet and landscape tablet. G, P and H mean Graphite, Paper and High Contrast. The sizes are 390 × 844, 960 × 1280 and 1280 × 800.</p>${cells}</html>`)

