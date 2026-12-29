// Bind the approved editable study to the new flows, without writing into Loop 06.
const fs=require('node:fs'),path=require('node:path')
process.chdir(__dirname)
const read=f=>fs.readFileSync(f,'utf8'), base='../loop-06/source/', src=f=>read(base+f)
const data=f=>fs.readFileSync(base+f).toString('base64')
const {books}=JSON.parse(src('catalog.json'))
books.forEach(b=>b.cover='data:image/jpeg;base64,'+data(b.cover))
const fonts=src('fonts.css').replace('FONT_HERE',data('fonts/manrope.ttf'))+['','-Italic'].map(i=>'@font-face{font-family:Crimson;src:url(data:font/ttf;base64,'+data('fonts/CrimsonPro'+i+'-Variable.ttf')+');font-style:'+(i?'italic':'normal')+';font-weight:200 900}').join('')
const css=src('styles.css').replace('FONTS_HERE',()=>fonts)+read('flow.css')+read('reader.css')+read('controls.css')+read('shelves.css')+read('secondary.css')
const root='../../../', ios=root+'.claude/worktrees/ios-phone-walkthrough-e77ecf/ios/YabaiKit/Sources/FeatureSettings/THIRD_PARTY_NOTICES.md'
if(fs.existsSync(ios))fs.writeFileSync('ios-notices.md',read(ios))
const intro=src('app.js').replace('DATA_HERE',()=>JSON.stringify(books)).replace('HELPERS_HERE',()=>src('helpers.js').replace('page=i=>','page=i=>B(i).spot||')).replace('\ninit()\n','\nconst boot=init()\n').replace("!select('.reader,.sheet')","!select('.reader,.sheet,.stage,.scrimY')").replace('shelfIds=[5,3,20,4,17,9,23,30]','shelfIds=reading').replace('minutes[current]+\' left\'','minutes[current]+\' left\'')
const code=intro+'\n;(()=>{\nconst notices='+JSON.stringify([read(root+'THIRD_PARTY_NOTICES.md'),read('ios-notices.md')])+';\n'+['inventory','shell','controls','secondary','book','library','journal','reader','lists','settings','start'].map(f=>read(f+'.js')).join('\n')+'\n})();'
new Function(code)
const html=src('layout.html').replace('Parallel and Aurora 06','Yabai · Full study').replace('STYLES_HERE',()=>css).replace('JOURNAL_AND_LIBRARY_HERE',()=>code).replace('<strong>Loop</strong>','<a href="index.html">← Gallery</a><select id="jump" aria-label="Review a screen"></select>')
const output='Yabai.'+process.pid+'.tmp'
fs.writeFileSync(output,html)
fs.renameSync(output,'Yabai.html')
