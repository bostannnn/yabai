// Run "node validate_gallery.cjs" after refresh.py. Read-only and offline.
// Checks image signatures and gallery behavior. Native reruns and visual review are separate.
const assert = require('node:assert/strict')
const {createHash} = require('node:crypto')
const {readFileSync, statSync} = require('node:fs')
const {resolve} = require('node:path')
const vm = require('node:vm')

const local = url => resolve(__dirname, url.split(/[?#]/)[0])
const html = readFileSync(local('index.html'), 'utf8')
const json = html.match(/<script id="data" type="application\/json">([\s\S]*?)<\/script>/)[1]
const rows = JSON.parse(json)
const platforms = ['Android', 'iOS']
const images = new Set()
const primary = new Map()
const devices = new Set()
const before = new Set()
const isDevice = url => /\/walk106-/.test(url)

assert.equal(rows.length, 192)
assert.equal(new Set(rows.map(r => r.id)).size, rows.length)
assert.equal(readFileSync(local('remaining.csv'), 'utf8').trim().split('\n').length, 1)
for (const row of rows) {
  assert.ok(statSync(local(row.design)).isFile(), row.id)
  images.add(row.reference)
  if (row.later) images.add(row.later)
  for (const [, url] of row.tablet || []) images.add(url)
  for (const theme of row.palettes || []) {
    for (const url of [theme.reference, theme.android, theme.swift]) images.add(url)
  }
  for (const os of platforms) {
    const item = row[os]
    if (os === 'iOS' && row.step === '7.3') {
      assert.equal(item.level, 'N/A', row.id)
      assert.equal(item.image, '', row.id)
      continue
    }
    assert.equal(item.level, os === 'Android' ? 'Android app' : 'iPhone simulator', row.id)
    if (item.source) statSync(local(item.source))
    for (const [label, url] of [['Main', item.image], ...(item.extras || [])]) {
      assert.ok(label && url, row.id)
      images.add(url)
      if (isDevice(url)) devices.add(row)
      if (label.startsWith('Before ·')) before.add(row)
    }
    const hash = createHash('sha256').update(readFileSync(local(item.image))).digest('hex')
    assert.ok(!primary.has(hash), item.image + ' duplicates ' + primary.get(hash))
    primary.set(hash, item.image)
  }
}
assert.equal(primary.size, 367)
for (const url of images) {
  const data = readFileSync(local(url))
  const magic = url.endsWith('.png') ? '89504e470d0a1a0a' : 'ffd8ff'
  assert.ok(data.length > 1000 && data.subarray(0, magic.length / 2).toString('hex') === magic, url)
}
console.log(rows.length, 'scenarios,', primary.size, 'unique app captures,', images.size, 'image paths')

// Supply just the elements and events used by the local index. Execute its own script
// so the checks cover the real URL preset, filters and click handlers.
class Element {
  constructor(tag) {
    this.tag = tag
    this.value = ''
    this.children = []
    this.attributes = {}
  }
  append(...nodes) {
    for (const node of nodes) node.parentNode = this
    this.children.push(...nodes)
  }
  replaceChildren(...nodes) { this.children = []; this.append(...nodes) }
  add(option) { this.append(option) }
  get options() { return this.children }
  setAttribute(key, value) { this.attributes[key] = value }
  getAttribute(key) { return this.attributes[key] }
  descendants() { return this.children.flatMap(n => [n, ...n.descendants()]) }
  querySelectorAll(selector) {
    return this.descendants().filter(n => selector === '.shot img'
      ? n.tag === 'img' && n.parentNode.className === 'shot' : n.tag === selector)
  }
  querySelector(selector) { return this.querySelectorAll(selector)[0] }
}
class Option extends Element {
  constructor(label, value) { super('option'); this.textContent = label; this.value = value }
}
const elements = new Map(Array.from(html.matchAll(/<(\w+)[^>]* id="([^"]+)"/g), ([, tag, id]) => [id, new Element(tag)]))
const get = id => elements.get(id) || get('cards').descendants().find(n => n.id === id)
get('data').textContent = json
const status = get('status')
const menu = html.match(/<select id="status".*?>([\s\S]*?)<\/select>/)[1]
for (const [, value, label] of menu.matchAll(/<option value="([^"]*)">([^<]+)<\/option>/g)) {
  status.add(new Option(label, value))
}
const location = {search: '?show=walk106', hash: '#library', replace(hash) { this.hash = hash }}
const document = {
  getElementById: get, createElement: tag => new Element(tag),
  querySelectorAll: selector => get('cards').querySelectorAll(selector)
}
vm.runInNewContext(html.match(/<script>([\s\S]*?)<\/script>/)[1], {
  location, document, window: {}, URLSearchParams, Option, Image: class extends Element {
    constructor() { super('img') }
  }
}, {filename: 'index.html'})
const ids = () => get('scenes').options.map(o => o.value)
function open(row) {
  get('scenes').onchange({target: {value: row.id}})
  assert.equal(location.hash, '#' + row.id)
  assert.equal(get('title').textContent, row.label)
  return get('cards').children
}
function checkImage(card, url) {
  const img = card.querySelector('.shot img')
  assert.equal(img.src, url)
  assert.equal(img.parentNode.href, url)
}
assert.equal(status.value, 'walk106')
assert.equal(get('scenes').value, 'library')
assert.deepEqual(ids(), Array.from(devices, r => r.id))
assert.equal([...devices].filter(r => r.tablet).length, 5)
for (const row of devices) {
  const [loop, ...apps] = open(row)
  if (row.tablet) {
    const picker = loop.querySelector('select')
    assert.equal(picker.options.length, 3)
    for (const size of [2, 1, 0]) {
      picker.value = picker.options[size].value
      picker.onchange()
      checkImage(loop, size ? row.tablet[size - 1][1] : row.reference)
      assert.equal(new URLSearchParams(get('prototype-link').href.split('?')[1]).get('size'), String(size))
    }
  }
  for (const [index, os] of platforms.entries()) {
    const item = row[os]
    const options = (item.extras || []).filter(([, url]) => isDevice(url))
    if (!options.length) continue
    const card = apps[index], picker = card.querySelector('select')
    assert.equal(picker.options.length, 1 + options.length)
    const restored = options.find(([, url]) => /-(after-relaunch|restart-again)\.png$/.test(url))
    checkImage(card, isDevice(item.image) ? item.image : (restored || options[0])[1])
    for (const [i, [label, url]] of options.entries()) {
      picker.value = picker.options[i + 1].value
      picker.onchange()
      checkImage(card, url)
      assert.equal(card.querySelector('small').textContent, label)
    }
    picker.value = ''
    picker.onchange()
    checkImage(card, item.image)
  }
  if (['filters', 'focus', 'clear', 'library'].includes(row.id)) {
    const audio = apps[0].querySelectorAll('a').filter(a => a.href.endsWith('.wav'))
    assert.equal(new Set(audio.map(a => a.href)).size, { filters: 2, focus: 4, clear: 1, library: 2 }[row.id], 'Missing TalkBack link')
    for (const clip of audio) {
      const data = readFileSync(local(clip.href))
      assert.equal(data.toString('ascii', 0, 4), 'RIFF')
      assert.equal(data.toString('ascii', 8, 12), 'WAVE')
      assert.ok(data.length > 44)
    }
  }
}
function checkWalk(pass, expected) {
  status.value = pass
  status.oninput()
  assert.deepEqual(ids().sort(), [...new Set(Object.values(expected).flat())].sort())
  for (const scene of ids()) {
    const row = rows.find(row => row.id === scene)
    const [loop, ...apps] = open(row)
    checkImage(loop, row.reference)
    for (const [index, os] of platforms.entries()) {
      const item = row[os]
      const variants = (item.extras || []).filter(([, url]) => url.includes('/' + pass + '-'))
      assert.equal(variants.length > 0, expected[os].includes(scene), os + ' ' + scene)
      if (!variants.length) continue
      const card = apps[index], picker = card.querySelector('select')
      checkImage(card, variants[0][1])
      assert.equal(picker.options.length, variants.length + 1)
      for (const [label, url] of variants) {
        picker.value = url
        picker.onchange()
        checkImage(card, url)
        assert.equal(card.querySelector('small').textContent, label)
      }
    }
  }
}
const walk112 = JSON.parse(readFileSync(local('verified-112.json'), 'utf8'))
const upgrade = walk112.release_upgrade
assert.equal(upgrade.before.userId, upgrade.after.userId)
assert.equal(upgrade.before.firstInstallTime, upgrade.after.firstInstallTime)
assert.equal(upgrade.apks[0].signerSHA256, upgrade.apks[1].signerSHA256)
assert.equal(upgrade.both_installed_base_apks_byte_equal, true)
assert.equal(upgrade.before.versionName, upgrade.apks[0].version)
assert.equal(upgrade.after.versionName, upgrade.apks[1].version)
for (const [prefix, files] of [
  ['', walk112.simulator],
  ['android/walk112-debug-', walk112.android_debug.captures],
  ['android/walk112-release-', upgrade.gallery],
]) {
  for (const [name, digest] of Object.entries(files)) {
    const path = prefix + name
    assert.ok(images.has(path), path)
    assert.equal(createHash('sha256').update(readFileSync(local(path))).digest('hex'), digest, path)
  }
}
checkWalk('walk112', {'Android': ['cbz', 'install', 'latest', 'library', 'permission', 'themes', 'update', 'updated', 'version'], 'iOS': ['library', 'month', 'search']})
checkWalk('walk111', { Android: [], iOS: ['clear'] })
const sizes = JSON.parse(readFileSync(local('verified-111.json'), 'utf8')).ios.screens
for (const [device, captures] of Object.entries(sizes)) {
  assert.equal(new Set(captures.map(frame => frame.category)).size, 12, device)
  for (const frame of captures) {
    assert.ok(images.has(frame.image), frame.image)
    assert.equal(createHash('sha256').update(readFileSync(local(frame.image))).digest('hex'), frame.sha256)
    assert.equal(frame.ocr_labels, 4)
    assert.equal(frame.frames_pt.length, 4)
  }
}
checkWalk('walk110', {
  Android: ['library', 'focus', 'quick', 'filters', 'downloads', 'downloaded', 'clear', 'cbz'],
  iOS: ['library', 'issues', 'focus', 'clear']
})
checkWalk('walk109', {
  Android: ['focus', 'quick', 'filters', 'downloads', 'downloaded', 'clear', 'cbz'],
  iOS: ['focus', 'connect', 'waiting', 'downloads', 'downloaded', 'clear', 'cbz']
})
checkWalk('walk108', {
  Android: ['loading', 'focus', 'quick', 'older', 'notapp'],
  iOS: ['loading', 'focus', 'quick', 'series', 'library', 'downloads', 'downloaded', 'clear', 'cbz', 'book', 'filters']
})
checkWalk('walk107', {
  Android: ['library', 'downloads', 'downloaded', 'cbz', 'settings', 'permission'],
  iOS: ['library', 'downloads', 'downloaded', 'cbz']
})
status.value = ''
status.oninput()
const library = rows.find(row => row.id === 'library')
const android = open(library)[1]
const swap = get('palette').querySelector('button')
const devicePicker = android.querySelector('select')
devicePicker.value = devicePicker.options[1].value
devicePicker.onchange()
swap.onclick()
checkImage(android, library.later)
assert.equal(devicePicker.value, '')
assert.equal(android.querySelector('small').textContent, library.Android.level)
swap.onclick()
checkImage(android, library.Android.image)
swap.onclick()
devicePicker.value = devicePicker.options[1].value
devicePicker.onchange()
checkImage(android, devicePicker.value)
assert.equal(swap.getAttribute('aria-pressed'), 'false')

const themes = rows.find(row => row.id === 'themes')
const cards = open(themes)
const picker = get('palette').querySelector('select')
assert.equal(picker.options.length, 12)
for (const option of picker.options) {
  const sample = themes.palettes.find(p => p.key === option.value)
  picker.value = option.value
  picker.onchange()
  checkImage(cards[0], sample ? sample.reference : themes.reference)
  checkImage(cards[1], sample ? sample.android : themes.Android.image)
  checkImage(cards[2], sample ? sample.swift : themes.iOS.image)
}

for (const [filter, expected] of Object.entries({
  both: 175, batch: 84, todo: 0, sharedTodo: 0, exclusiveTodo: 0, before: before.size
})) {
  status.value = filter
  status.oninput()
  assert.equal(ids().length, expected, filter)
}
assert.ok(before.size > 0)
assert.deepEqual(ids(), Array.from(before, r => r.id))
for (const row of before) {
  const [loop, ...apps] = open(row)
  for (const [i, os] of platforms.entries()) {
    const earlier = (row[os].extras || []).filter(([label]) => label.startsWith('Before ·'))
    const buttons = apps[i].querySelectorAll('button')
    assert.equal(buttons.length, earlier.length)
    for (const [j, button] of buttons.entries()) {
      button.onclick()
      checkImage(apps[i], earlier[j][1])
      assert.equal(button.getAttribute('aria-pressed'), 'true')
      button.onclick()
      checkImage(apps[i], row[os].image)
      assert.equal(button.getAttribute('aria-pressed'), 'false')
    }
  }
  checkImage(loop, row.reference)
}
console.log(devices.size, 'device scenarios,', [...images].filter(isDevice).length, 'device images,',
  before.size, 'before-and-after scenarios. Gallery checks passed.')
