// Rebuild both self-contained HTML studies with only Node's standard library.
const fs = require('node:fs')
const path = require('node:path')
const read = file => fs.readFileSync(path.join(__dirname, file), 'utf8')
const data = file => fs.readFileSync(path.join(__dirname, file)).toString('base64')
const out = path.resolve(process.argv[2] || path.join(__dirname, '..', 'rebuilt'))
const { books } = JSON.parse(read('catalog.json'))
for (const b of books) b.cover = 'data:image/jpeg;base64,' + data(b.cover)
const fonts = read('fonts.css').replace('FONT_HERE', data('fonts/manrope.ttf')) +
  ['', '-Italic'].map(i => '@font-face{font-family:Crimson;src:url(data:font/ttf;base64,' +
    data('fonts/CrimsonPro' + i + '-Variable.ttf') + ');font-style:' +
    (i ? 'italic' : 'normal') + ';font-weight:200 900}').join('')
const css = read('styles.css').replace('FONTS_HERE', () => fonts)
const script = read('app.js').replace('DATA_HERE', () => JSON.stringify(books))
  .replace('HELPERS_HERE', () => read('helpers.js'))
const library = read('layout.html').replace('STYLES_HERE', () => css)
  .replace('JOURNAL_AND_LIBRARY_HERE', () => script)
const journal = library.replace("annual=location.hash.includes('year')", "annual=!location.hash.includes('month')")
  .replace("let form=location.hash.includes('phone')?0:location.hash.includes('portrait')?1:2",
    "let form=location.hash.includes('wide')?2:location.hash.includes('portrait')?1:0")
  .replace("const startScreen=location.hash.includes('journal')?2:0", "const startScreen=2")
fs.mkdirSync(out, { recursive: true })
for (const [name, content] of [['Parallel-06', library], ['Aurora-06', journal]]) {
  fs.writeFileSync(path.join(out, name + '.html'), content)
}
