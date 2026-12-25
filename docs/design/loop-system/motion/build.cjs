// Adds the motion layer to the built Loop prototype. Run ../build.cjs first if Loop itself changed.
// Yabai.html is only read. The result is one file that opens from disk without a network.
const fs = require('node:fs')
const path = require('node:path')

const src = name => fs.readFileSync(path.join(__dirname, 'src', name), 'utf8')
let page = fs.readFileSync(path.join(__dirname, '../screens/Yabai.html'), 'utf8')

function put(anchor, text, where) {
  const at = page.indexOf(anchor)
  if (at < 0 || page.indexOf(anchor, at + 1) >= 0) throw Error('Loop changed: expected one ' + JSON.stringify(anchor))
  const from = where === 'after' ? at + anchor.length : at
  page = page.slice(0, from) + text + page.slice(where === 'replace' ? at + anchor.length : from)
}

const code = ['engine', 'stage', 'covers', 'panels', 'library', 'lists', 'journal', 'notes', 'lab'].map(f => src(f + '.js')).join('\n')
new Function(code)
put('<title>Loop · Yabai · Loop</title>', '<title>Depth and motion · Loop</title>', 'replace')
put('</style>', src('motion.css') + src('lab.css'), 'before')
put('<main>', src('lab.html') + '<main>', 'replace')
// Loop starts itself on the last line of its closure. The layer has to wrap its functions before that.
put('\nstart()\n', '\n' + code + '\nstart()\n', 'replace')

fs.writeFileSync(path.join(__dirname, 'index.html'), page)
console.log('index.html', Math.round(page.length / 1024) + ' KB')
