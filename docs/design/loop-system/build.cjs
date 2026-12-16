// Everything needed for an offline build lives in this directory.
const fs=require('node:fs'),assert=require('node:assert/strict')
process.chdir(__dirname)
const read=f=>fs.readFileSync(f,'utf8'),src=f=>read('screens/base/'+f)
const data=f=>fs.readFileSync('screens/base/'+f).toString('base64')
const {resolve,ratio,styles}=require('./foundations/resolve.cjs')
const tokens=resolve(JSON.parse(read('foundations/tokens.json')))
const roles=['onBackground','muted','action','positive','alert','highlight','danger']
const csv=['Palette,Foreground,Background,Ratio']
const test=(key,fg,bg,a,b,min=4.5)=>{
 const score=ratio(a,b)
 assert(score>=min,key+' '+fg+' / '+bg+' '+score)
 csv.push([key,fg,bg,score.toFixed(2)].join(','))
}
assert.equal(new Set(tokens.palettes.map(p=>p.key)).size,11)
for(const t of tokens.palettes){
 for(const f of roles)for(const b of ['background','raised'])test(t.key,f,b,t[f],t[b])
 test(t.key,'onAction','action',t.onAction,t.action)
 test(t.key,'onPrimary','primary',t.onPrimary,t.primary)
}
for(const [paper,[page,ink]] of Object.entries(tokens.papers))test(paper,'ink','page',ink,page,10)
fs.writeFileSync('checks/contrast.csv',csv.join('\n')+'\n')
const {books}=JSON.parse(src('catalog.json'))
books.forEach(b=>b.cover='data:image/jpeg;base64,'+data(b.cover))
const fonts=src('fonts.css').replace('FONT_HERE',data('fonts/manrope.ttf'))+['','-Italic'].map(i=>'@font-face{font-family:Crimson;src:url(data:font/ttf;base64,'+data('fonts/CrimsonPro'+i+'-Variable.ttf')+');font-style:'+(i?'italic':'normal')+';font-weight:200 900}').join('')
const css=src('styles.css').replace('FONTS_HERE',()=>fonts)+styles(tokens)+['flow','reader','controls','shelves','secondary','specimens'].map(f=>read('components/'+f+'.css')).join('\n')
const constants='const LOOP='+JSON.stringify(tokens)+';\n'
const intro=constants+"const embedded=new URLSearchParams(location.search).has('embed');document.body.classList.toggle('embedded',embedded);\n"+src('app.js').replace('DATA_HERE',()=>JSON.stringify(books)).replace('HELPERS_HERE',()=>src('helpers.js'))
const notices=JSON.stringify(['android','ios'].map(k=>read('screens/'+k+'-notices.md')))
const files=['screens/inventory','screens/flows/shell','components/controls','components/secondary','components/specimens',...['book','library','journal','reader','lists','settings','start'].map(k=>'screens/flows/'+k)]
const code=intro+'\n;(()=>{\nconst notices='+notices+';\n'+files.map(f=>read(f+'.js')).join('\n')+'\n})();'
new Function(code)
const html=src('layout.html').replace('STYLES_HERE',()=>css).replace('JOURNAL_AND_LIBRARY_HERE',()=>code)
fs.writeFileSync('screens/Yabai.html',html)
fs.writeFileSync('studio/tokens.js','// Generated from foundations/tokens.json\n'+constants)
console.log(csv.length-1,'contrast checks passed')
require('./implementation/generate.cjs')
