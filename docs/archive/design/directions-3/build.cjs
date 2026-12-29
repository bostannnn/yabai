// Reuse the artwork, type and sample library from Loop. No network or runtime dependencies.
const fs=require('node:fs'),path=require('node:path')
process.chdir(__dirname)
const base='../../../design/loop-system/screens/base/'
const read=p=>fs.readFileSync(p,'utf8')
const js=read('../directions/loop-data.js')
const inline=(p,mime)=>'data:'+mime+';base64,'+fs.readFileSync(base+p).toString('base64')
const fontCss=read('../directions/study.css').split('/* Independent publisher */')[0].replace(/\.\.\/loop-system\/screens\/base\/(fonts\/[\w.-]+)/g,(_,p)=>inline(p,'font/ttf'))
const licences=['CrimsonPro','Manrope'].map(f=>read(base+'fonts/'+f+'-OFL.txt')).join('\n')
const data=js.replace(/covers\/\d+.jpg/g,p=>inline(p,'image/jpeg'))
const html=read('index.html').replace('<link rel="stylesheet" href="../directions/study.css">',()=>'<style>'+fontCss+'</style>')
 .replace('<script src="../directions/loop-data.js"></script>',()=>'<script>'+data+'</script>')
 .replace('<link rel="stylesheet" href="study.css">',()=>'<style>'+read('study.css')+'</style>')
 .replace('<script src="study.js"></script>',()=>'<script>'+read('study.js')+'</script><script type="text/plain" id="font-licenses">'+licences+'</script>')
const out='../../../output/directions/'
fs.mkdirSync(out,{recursive:true})
fs.writeFileSync(out+'Materials.html',html)
console.log('Wrote '+path.resolve(out+'Materials.html'))
