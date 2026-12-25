// ---- What the buttons change -------------------------------------------------------------------
// The prototype's own small library: what is being read, finished, downloaded and listed. Every
// build of the page starts from the same sample again.
const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December']
/** One finished book per month, January first. */
const FINISHED = [31, 29, 19, 27, 21, 18, 15, 14, 13, 11, 2, 1]
const LISTS0 = [
  { name: 'Across the meridian', place: 'Your lists', ids: [5, 1, 17, 3, 9, 20], note: 'An atlas of crossings, real and imagined.' }, { name: 'Want to read', place: 'Your lists', ids: [17, 15, 6, 26, 23] },
  { name: 'Stalled', place: 'Your lists', ids: [30, 23, 24, 8] }, { name: 'Lanterns', place: 'Your lists', ids: [15, 1, 16] },
  { name: 'Book club 2026', place: 'Grimmory', ids: [3, 5, 9, 1, 7, 12] }, { name: 'Short nights', place: 'Grimmory', ids: [16, 1, 15, 30] }, { name: 'Coastlines', place: 'Grimmory', ids: [4, 20, 3, 34, 13] },
  { name: 'Courier run', place: 'Kavita', ids: [25, 6, 26] }, { name: 'Space stories', place: 'Kavita', ids: [12, 25, 33] }
]
const LISTS = []
const START = { 5: 225, 3: 196, 20: 271, 4: 214, 17: 85 }
const PLACE = {}
const sample = books.map(b => ({ percent: b.percent, rating: b.rating }))
/** What is left to read, at the pace of the sample. */
function leftOf(i) {
  const [min, h = 0] = LEFT[i].match(/\d+/g).map(Number).reverse(), from = START[i] ?? Math.round(B(i).pages * sample[i - 1].percent / 100)
  const n = Math.max(1, Math.round((h * 60 + min) * (B(i).pages - pageOf(i)) / (B(i).pages - from)))
  return (n > 59 ? Math.floor(n / 60) + ' h ' : '') + n % 60 + ' min'
}
const State = {
  reset() {
    books.forEach((b, k) => Object.assign(b, sample[k]))
    for (const k of Object.keys(PLACE)) delete PLACE[k]
    Object.assign(PLACE, START)
    this.reading = [...READING]
    this.finished = [...FINISHED].reverse()
    this.today = new Set()
    this.device = new Set([3, 20, 9, 23, 6, 12, 25])
    LISTS.splice(0, LISTS.length, ...LISTS0.map(l => ({ ...l, ids: [...l.ids] })))
    this.size = 1
  },
  /** Newest first, as the app keeps them. */
  order() { const known = [...this.reading, ...this.finished]; return [...known, ...books.map(b => b.id).filter(i => !known.includes(i))] },
  put(i, percent) {
    B(i).percent = percent
    this.reading = this.reading.filter(x => x !== i)
    this.finished = this.finished.filter(x => x !== i)
    if (percent === 100) { delete PLACE[i]; this.finished.unshift(i); this.today.add(i) } else if (percent) this.reading.unshift(i)
  },
  /** A page was turned. An unread book is now being read, and so is a finished one that was opened again. */
  turned(i, page) {
    if (!this.reading.includes(i)) this.put(i, 1)
    PLACE[i] = page
  },
  finish(i) {
    if (B(i).percent === 100) { this.put(i, sample[i - 1].percent % 100); return false }
    this.put(i, 100)
    return true
  }
}

// ---- Order and filters -------------------------------------------------------------------------
const plain = t => t.toLowerCase().replace(/^(the|a|an) /, '')
const by = key => (a, b) => { const x = key(B(a)), y = key(B(b)); return typeof x === 'number' ? x - y : x.localeCompare(y) }
const SORTS = {
  Title: ids => ids.sort(by(b => plain(b.title))), Author: ids => ids.sort(by(b => b.author.split(' ').at(-1) + plain(b.title))),
  'Date added': ids => ids.sort((a, b) => b - a), Pages: ids => ids.sort((a, b) => B(b).pages - B(a).pages)
}
const progress = i => B(i).percent === 100 ? 'Finished' : B(i).percent ? 'In progress' : 'Not started'
const LENGTHS = ['Under 200', '200 to 400', 'Over 400']
const FACETS = {
  Status: i => [progress(i)], Genre: i => B(i).genres, Author: i => [B(i).author], Series: i => B(i).series ? [B(i).series] : [],
  Language: i => [B(i).language === 'ru' ? 'Russian' : 'English'], Pages: i => [LENGTHS[B(i).pages < 200 ? 0 : B(i).pages <= 400 ? 1 : 2]]
}

/** What one grid shows: which books, in what order, and which filters are on. */
class Shown {
  constructor(first, ids, deal) { Object.assign(this, { first, base: ids, deal, sort: first, on: {}, device: false }) }
  matches(i, but) { return (!this.device || State.device.has(i)) && Object.entries(this.on).every(([k, v]) => k === but || !v.length || FACETS[k](i).some(x => v.includes(x))) }
  /** The books, filtered and sorted. */
  ids() { const a = this.base().filter(i => this.matches(i)); return SORTS[this.sort] ? SORTS[this.sort](a) : a }
  get count() { return Object.values(this.on).flat().length + (this.device ? 1 : 0) }
  toggle(k, v) { const a = this.on[k] ??= [], at = a.indexOf(v); at < 0 ? a.push(v) : a.splice(at, 1) }
  clear() { this.on = {}; this.device = false }
  /** Every value of one kind that would still leave a book, with how many. */
  values(k) {
    const pool = this.base().filter(i => (!this.device || State.device.has(i)) && this.matches(i, k)), n = new Map()
    for (const i of pool) for (const v of FACETS[k](i)) n.set(v, (n.get(v) || 0) + 1)
    for (const v of this.on[k] || []) if (!n.has(v)) n.set(v, 0)
    return [...n].sort(([a], [b]) => k === 'Pages' ? LENGTHS.indexOf(a) - LENGTHS.indexOf(b) : k === 'Author' ? a.split(' ').at(-1).localeCompare(b.split(' ').at(-1)) : a.localeCompare(b))
  }
}

/**
 * The same books in a new order. A cover that was on the screen and still is travels to its new
 * place; the others appear where they belong.
 */
function dealt(host, tiles, change) {
  const view = box(host), inside = b => b.w && b.y + b.h > view.y && b.y < view.y + view.h
  const was = new Map(tiles.filter(t => t.getClientRects().length).map(t => [t, box(t)]))
  change()
  if (still) return void fade(host, .2, 1)
  const nest = $('.spread,.grid', host), base = box(nest)
  let k = 0
  for (const t of new Set([...was.keys(), ...tiles])) {
    const a = was.get(t), b = t.getClientRects().length ? box(t) : null, came = a && inside(a)
    if (!b || !inside(b)) {
      if (!came) continue
      const ghost = t.cloneNode(true)
      ghost.removeAttribute('data-act')
      const w = parseFloat(t.style.width) || a.w
      ghost.style.cssText = 'position:absolute;left:0;top:0;pointer-events:none;transform-origin:0 0;width:' + px(w) + ';transform:' + move(a.x - base.x, a.y - base.y, a.w / w)
      nest.prepend(ghost)
      fade(ghost, 1, 0, 150).then(() => ghost.remove())
      continue
    }
    if (came) {
      if (Math.hypot(a.x - b.x, a.y - b.y) > 1) t.animate([{ translate: px(a.x - b.x) + ' ' + px(a.y - b.y) }, { translate: '0px 0px' }], { duration: 480, easing: 'cubic-bezier(.24,.8,.24,1)' })
    } else t.animate([{ opacity: 0, translate: '0px 22px' }, { opacity: 1, translate: '0px 0px' }], { duration: 340, delay: 60 + 22 * Math.min(k++, 9), easing: 'cubic-bezier(.24,.8,.24,1)', fill: 'backwards' })
  }
}

/** A short line at the bottom, for what happened out of sight or is not part of this page. */
function hint(text) {
  $('.toast', device())?.remove()
  const n = el('<p class="toast" role="status">' + text + '</p>')
  device().append(n)
  fade(n, 0, 1, 140)
  after(2300, () => fade(n, 1, 0, 220).then(() => n.remove()))
}
