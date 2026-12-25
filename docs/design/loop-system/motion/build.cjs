// Builds index.html: one file that opens from disk without a network.
// Covers, titles, fonts, colours and sample text come from Loop. Nothing in Loop is changed.
const fs = require('node:fs')
const path = require('node:path')

const own = name => fs.readFileSync(path.join(__dirname, 'src', name), 'utf8')
const loop = name => path.join(__dirname, '..', name)
const base64 = name => fs.readFileSync(loop('screens/base/' + name)).toString('base64')

const books = JSON.parse(fs.readFileSync(loop('screens/base/catalog.json'), 'utf8')).books
  .map(b => ({ id: b.id, title: b.title, author: b.author, format: b.format, pages: b.pages, percent: b.percent, series: b.series, part: b.seriesNumber, rating: b.rating, genres: b.genres, language: b.language, cover: 'data:image/jpeg;base64,' + base64(b.cover) }))
const tokens = JSON.parse(fs.readFileSync(loop('foundations/tokens.json'), 'utf8'))
const modes = Object.fromEntries(['graphite', 'paper'].map(k => [k, { ...tokens.palettes.find(p => p.key === k), ...tokens.status[k === 'paper' ? 'light' : 'dark'], ...tokens.overrides[k] }]))

const reader = fs.readFileSync(loop('screens/flows/reader.js'), 'utf8')
const part = name => {
  const found = reader.match(new RegExp('const ' + name + '=(\\[[\\s\\S]*?\\])\\n(?=[a-z/])'))
  if (!found) throw Error('Loop changed: no ' + name)
  return found[1]
}

const fonts = [['Manrope', 'manrope.ttf', 'normal'], ['Crimson', 'CrimsonPro-Variable.ttf', 'normal']]
  .map(([name, file, style]) => '@font-face{font-family:' + name + ';src:url(data:font/ttf;base64,' + base64('fonts/' + file) + ');font-style:' + style + ';font-weight:200 900}').join('\n')
const code = [
  'const books=' + JSON.stringify(books), 'const modes=' + JSON.stringify(modes),
  'const chapters=' + part('chapterNames'), 'const prose=' + part('prose'),
  ...['engine', 'parts', 'comics', 'roll', 'state', 'fold', 'layers', 'book', 'library', 'detail', 'sheets', 'lists', 'journal', 'notes', 'shell'].map(f => own(f + '.js'))
].join('\n')
new Function(code)

const page = own('page.html')
  .replace('/* STYLES */', () => fonts + own('app.css') + own('shell.css'))
  .replace('/* CODE */', () => '(() => {\n' + code + '\n})()')
fs.writeFileSync(path.join(__dirname, 'index.html'), page)
console.log('index.html', Math.round(page.length / 1024) + ' KB')
