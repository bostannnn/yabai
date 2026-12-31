// ---- The device --------------------------------------------------------------------------------
let form = 0, mode = 'graphite'
const SIZES = [{ w: 390, h: 844 }, { w: 1280, h: 800 }]
const screen = () => SIZES[form]
const pad = () => form === 1
const RAIL = 88

const $ = (q, host = document) => host.querySelector(q)
const $$ = (q, host = document) => [...host.querySelectorAll(q)]
const el = html => { const t = document.createElement('template'); t.innerHTML = html.trim(); return t.content.firstElementChild }
const device = () => $('.device')
const scaleNow = () => device().getBoundingClientRect().width / screen().w
const toDevice = e => { const d = device().getBoundingClientRect(), s = scaleNow(); return { x: (e.clientX - d.x) / s, y: (e.clientY - d.y) / s } }
/** Where an element is right now, in device units. */
const box = n => { const d = device().getBoundingClientRect(), r = n.getBoundingClientRect(), s = scaleNow(); return { x: (r.x - d.x) / s, y: (r.y - d.y) / s, w: r.width / s, h: r.height / s } }
const fade = (n, from, to, ms = 160) => n.animate([{ opacity: from }, { opacity: to }], { duration: ms, easing: 'linear', fill: to === 0 ? 'forwards' : 'none' }).finished.catch(() => {})

// ---- Books -------------------------------------------------------------------------------------
const byId = new Map(books.map(b => [b.id, b]))
const B = id => byId.get(id)
const READING = [5, 3, 20, 4, 9, 17, 23, 30]
const LEFT = { 5: '5 h 9 min', 3: '1 h 20 min', 20: '32 min', 4: '1 h 58 min', 9: '1 h 54 min', 17: '9 h 21 min', 23: '4 h 25 min', 30: '3 h 13 min' }
const pageOf = i => PLACE[i] ?? Math.max(1, Math.round(B(i).pages * B(i).percent / 100))
const percentOf = i => B(i).percent && (Math.round(pageOf(i) / B(i).pages * 100) || B(i).percent)
const ABOUT = {
  5: 'On a river that changes course every winter, a surveyor inherits a ferry, a box of maps and a promise no one remembers making. At the last crossing before the thaw, a passenger asks for a town she drew as a child.',
  17: 'A brass compass arrives at the observatory with a needle pointing straight down. To find its maker, the youngest apprentice must follow an abandoned railway through the salt flats.',
  20: 'Two cities share one horizon and disagree about where the moon belongs. When the tide fails to turn, a reluctant astronomer sets off across the dry seabed.',
  3: 'After seven years at sea, Elin returns to a coast where fruit grows white with salt and the orchards are slowly walking inland.'
}
/** A comic is flat: square corners and no spine. A series shows the issue that comes next. */
const cover = (id, cls = '', attr = '') => { const i = face(id); return '<span class="cov ' + (drawn(i) ? 'flat ' : '') + cls + '" data-book="' + i + '" ' + attr + '><img alt="" draggable="false" src="' + B(i).cover + '"></span>' }

// ---- Colour ------------------------------------------------------------------------------------
// The strongest hue of the cover, as on Loop's reading card, but deep enough for white text.
const hues = new Map()
async function readHue(i) {
  const img = new Image()
  img.src = B(i).cover
  await img.decode()
  if (B(i).format === 'CBZ') jackets.set(i, img)
  hues.set(i, hueOf(img))
}
function hueOf(img) {
  const c = document.createElement('canvas')
  c.width = 48
  c.height = 72
  const ink = c.getContext('2d', { willReadFrequently: true })
  ink.drawImage(img, 0, 0, 48, 72)
  const d = ink.getImageData(0, 0, 48, 72).data, bins = Array.from({ length: 24 }, () => ({ w: 0, n: 0, x: 0, y: 0 }))
  for (let k = 0; k < d.length; k += 4) {
    const [r, g, b] = [d[k], d[k + 1], d[k + 2]], hi = Math.max(r, g, b), ch = hi - Math.min(r, g, b)
    if (ch < 22 || hi < 48) continue
    const hue = (60 * (hi === r ? (g - b) / ch : hi === g ? 2 + (b - r) / ch : 4 + (r - g) / ch) + 360) % 360, q = bins[Math.round(hue / 15) % 24]
    const w = (ch / 100) ** 2.1 * (.35 + hi / 255)
    q.n++
    q.w += w
    q.x += Math.cos(hue * Math.PI / 180) * w
    q.y += Math.sin(hue * Math.PI / 180) * w
  }
  const best = bins.filter(b => b.n > 24).sort((a, b) => b.w - a.w)[0]
  return best ? Math.round((Math.atan2(best.y, best.x) * 180 / Math.PI + 360) % 360) : 262
}
/** Green and yellow look brighter than blue at the same lightness: go darker until white text is readable. */
function readable(h, s, l, least) {
  const part = n => { const k = (n + h / 30) % 12, a = s / 100 * Math.min(l, 100 - l) / 100, v = l / 100 - a * Math.max(-1, Math.min(k - 3, 9 - k, 1)); return v <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4 }
  while (l > 6 && 1.05 / (.2126 * part(0) + .7152 * part(8) + .0722 * part(4) + .05) < least) l--
  return 'hsl(' + h + ' ' + s + '% ' + l + '%)'
}
/** Three tones of one colour. Yellow and orange go towards copper, or they turn into mud. */
function tones(id) {
  const h = hues.get(face(id)), warm = h >= 15 && h < 78
  return {
    deep: warm ? readable(h - 12, 68, 25, 8) : readable(h, 46, 22, 8), night: 'hsl(' + (warm ? (h + 336) % 360 + ' 56% 12%' : (h + 341) % 360 + ' 52% 13%') + ')',
    glow: warm ? readable(h - 2, 76, 44, 5.8) : readable((h + 14) % 360, 60, 40, 5.8)
  }
}
const toneStyle = i => Object.entries(tones(i)).map(([k, v]) => '--' + k + ':' + v).join(';')
const field = i => '<i class="art" style="' + toneStyle(i) + '"></i>'

// ---- Icons and small pieces --------------------------------------------------------------------
const ICONS = {
  'Not started':'M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0', 'In progress':'M12 6Q8 3 2 5v14q6-2 10 1 4-3 10 1V5q-6-2-10 1v14',
  'On hold':'M8 5v14M16 5v14', Dropped:'M7 7h10v10H7Z', Finished:'M21 12a9 9 0 1 1-9-9q2 0 3.5.7M8 11l4 4 9-10',
  folder: 'M3 6.5A1.5 1.5 0 0 1 4.5 5H9l2.5 3h8A1.5 1.5 0 0 1 21 9.5V18a1.5 1.5 0 0 1-1.5 1.5h-15A1.5 1.5 0 0 1 3 18Z', library: 'M3 4h3v16H3ZM9 4h3v16H9ZM14.5 5l3-.8 4 15-3 .8Z', lists: 'M9 6h12M9 12h12M9 18h12M3.5 6h.6M3.5 12h.6M3.5 18h.6', journal: 'M3.5 8.5a9.3 9.3 0 1 1-.2 6.5M2 4v5h5m5-2v5l3.5 2',
  search: 'M16 16l5 5M18 10.5a7.5 7.5 0 1 1-15 0 7.5 7.5 0 1 1 15 0', settings: 'M12 8.8a3.2 3.2 0 1 0 0 6.4 3.2 3.2 0 0 0 0-6.4M12 2.8v2.4M12 18.8v2.4M2.8 12h2.4M18.8 12h2.4M5.5 5.5l1.7 1.7M16.8 16.8l1.7 1.7M5.5 18.5l1.7-1.7M16.8 7.2l1.7-1.7',
  more: 'M5 12h.01M12 12h.01M19 12h.01', down: 'M12 3v12M7 11l5 5 5-5M4 20h16', chevron: 'M6 9l6 6 6-6', right: 'M9 5l7 7-7 7', left: 'M15 5l-7 7 7 7', close: 'M6 6l12 12M6 18L18 6',
  filter: 'M3 7h11M18 7h3M3 17h3M10 17h11M16 4.5a2.5 2.5 0 1 0 0 5 2.5 2.5 0 0 0 0-5M8 14.5a2.5 2.5 0 1 0 0 5 2.5 2.5 0 0 0 0-5', sort: 'M4 6h9M4 12h6M4 18h3M17 5v14M13.5 15.5L17 19l3.5-3.5',
  check: 'M4 12l5 5L20 6', plus: 'M4 12h16M12 4v16', book: 'M12 6Q8 3 2 5v14q6-2 10 1 4-3 10 1V5q-6-2-10 1v14', arrow: 'M4 12h16M13 5l7 7-7 7', done: 'M21 12a9 9 0 1 1-5.5-8.3M8 11.5l3.2 3.2L21 5', add: 'M3 6h12M3 12h8M3 18h7M18 12v8M14 16h8', wide: 'M4 5h16v14H4ZM10 5v14M17 9l-3 3 3 3', pile: 'M8 4.5h8v15H8ZM4.5 7.5v9M1.8 9.5v5M19.5 7.5v9M22.2 9.5v5', comics: 'M5 3.5h14v17H5ZM5 11h14M12.5 11v9.5', star: 'M12 2.8l2.9 6 6.5.8-4.8 4.5 1.3 6.5L12 17.4l-5.9 3.2 1.3-6.5L2.6 9.6l6.5-.8Z'
}
const icon = (k, n = 21, w = 2) => '<svg aria-hidden="true" width="' + n + '" height="' + n + '" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="' + (k === 'more' ? 2.8 : w) + '" stroke-linecap="round" stroke-linejoin="round"><path d="' + ICONS[k] + '"/></svg>'
const round = (k, name, act, cls = '') => '<button class="round ' + cls + '" aria-label="' + name + '" data-act="' + act + '">' + icon(k) + '</button>'
const line = (share, cls = '') => '<i class="line ' + cls + '"><i style="width:' + share + '%"></i></i>'
const stars = n => '<span class="stars" role="img" aria-label="' + n + ' of 5 stars">' + [1, 2, 3, 4, 5].map(k => '<svg aria-hidden="true" width="17" height="17" viewBox="0 0 24 24" class="' + (k <= n ? 'on' : '') + '"><path d="' + ICONS.star + '"/></svg>').join('') + '</span>'
/** One piece of the line per issue; the piece you are in fills page by page. */
const parted = i => '<i class="line thick parted">' + issuesOf(B(i).parent).map(x => '<i><i' + (x === i ? ' class="nowY"' : '') + ' style="width:' + (B(x).percent === 100 ? 100 : percentOf(x)) + '%"></i></i>').join('') + '</i>'
const fillOf = n => n && ($('.nowY', n) || $('.line>i', n))
const mark = i => State.has(i) ? '<i class="here" aria-label="On this device">' + icon('down', 13, 2.6) + '</i>' : '<i class="here" aria-label="' + progress(i) + '">' + icon(progress(i), 16) + '</i>'
/** The last word on a tile: how far, or how good it was. */
const howFar = i => B(i).aside ? [B(i).aside, B(i).percent && percentOf(i) + '%'].filter(Boolean).join(' · ') : B(i).percent === 100 ? B(i).rating ? '★ ' + B(i).rating : 'Finished' : B(i).percent ? percentOf(i) + '%' : ''
const under = i => (B(i).percent && B(i).percent < 100 ? line(percentOf(i)) : line(0, 'none'))
/** A series lies as a small stack: the issue that comes next, and the two after it. */
function heap(i) {
  const ids = issuesOf(i), at = ids.indexOf(face(i)), three = [0, 1, 2].map(k => ids[(at + k) % ids.length])
  return '<span class="heap">' + three.map((x, k) => cover(x, '', 'style="--n:' + k + ';--shade:' + k * .2 + '"')).reverse().join('') + '</span>'
}
const jacket = i => '<span class="jacketY">' + (B(i).issues ? heap(i) : cover(i)) + mark(i) + '</span>'
const inTile = i => {
  const b = B(i), w = howFar(i)
  return jacket(i) + under(i) + '<b>' + b.title + '</b><small><span>' + (b.issues ? b.issues.length + ' ' + issueWord(b, b.issues.length) : b.author) + '</span>' + (w ? '<em>' + w + '</em>' : '') + '</small>'
}
/** Inside its series an issue needs only its number. */
const inIssue = i => jacket(i) + under(i) + '<b>' + (rightToLeft(i) ? 'Volume ' : '#') + B(i).part + '</b>' + (B(i).percent ? '<em>' + (B(i).percent === 100 ? icon('check', 15, 2.8) : 'Page ' + pageOf(i)) + '</em>' : '')
const tile = (i, inside = inTile) => '<button class="tile' + (inside === inIssue ? ' issue' : '') + '" data-act="' + (issuesOf(i) ? 'series' : 'detail') + '" data-id="' + i + '" aria-label="' + B(i).title + (issuesOf(i) ? ', ' + issuesOf(i).length + ' ' + issueWord(B(i), 2) : ', details') + '">' + inside(i) + '</button>'
