// ---- What the buttons change -------------------------------------------------------------------
// The prototype's own small library: what is being read, finished, downloaded and listed. Every
// build of the page starts from the same sample again.
const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December']
/** One finished book per month, January first. */
const FINISHED = [31, 29, 19, 27, 21, 18, 15, 14, 13, 11, 2, 1]
const LISTS0 = [
  { name: 'Across the meridian', place: 'Your lists', ids: [5, 1, 17, 3, 9, 20], note: 'An atlas of crossings, real and imagined.' }, { name: 'Want to read', place: 'Your lists', ids: [17, 15, 6, 26, 23] },
  { name: 'Stalled', place: 'Your lists', ids: [30, 23, 24, 8] }, { name: 'Lanterns', place: 'Your lists', ids: [15, 1, 16] },
  { name: 'Book club 2026', place: 'Grimmory', ids: [3, 5, 9, 1, 31, 19] }, { name: 'Short nights', place: 'Grimmory', ids: [16, 1, 15, 30] }, { name: 'Coastlines', place: 'Grimmory', ids: [4, 20, 3, 34, 13] },
  { name: 'Courier run', place: 'Kavita', ids: [25, 6, 26] }, { name: 'Space stories', place: 'Kavita', ids: [101, 107, 103, 12] }
]
/** The one list nobody has to keep: a finished book lands in it by itself. */
const DONE = { name: 'Finished', place: 'Fills itself', note: 'Every book you finish lands here', sort: 'Date finished', auto: true, get ids() { return State.done() } }
const LISTS = []
const START = { 5: 225, 3: 196, 20: 271, 4: 214, 17: 85 }
const PLACE = {}
const sample = new Map()
/** What is left to read, at the pace of the sample. */
function leftOf(i) {
  const [min, h = 0] = LEFT[i].match(/\d+/g).map(Number).reverse(), from = START[i] ?? Math.round(B(i).pages * sample.get(i).percent / 100)
  const n = Math.max(1, Math.round((h * 60 + min) * (B(i).pages - pageOf(i)) / (B(i).pages - from)))
  return (n > 59 ? Math.floor(n / 60) + ' h ' : '') + n % 60 + ' min'
}
const State = {
  reset() {
    if (!sample.size) for (const b of books) if (!b.issues) sample.set(b.id, { percent: b.percent, rating: b.rating })
    for (const [i, was] of sample) Object.assign(B(i), was, { aside: null })
    for (const k of Object.keys(PLACE)) delete PLACE[k]
    Object.assign(PLACE, START)
    /** Everything that was opened, the last one first. */
    const comics = SERIES.map(s => s.ids.filter(i => B(i).percent).reverse())
    this.recent = [...READING, ...comics.map(ids => ids[0]).filter(Boolean), ...[...FINISHED].reverse(), ...comics.flatMap(ids => ids.slice(1))]
    this.today = new Set()
    this.device = new Set([3, 20, 9, 23, 6, 12, 25, 10112, 10113, 10202])
    LISTS.splice(0, LISTS.length, ...LISTS0.map(l => ({ ...l, ids: [...l.ids] })))
    // Give each tablet drawer enough folders to try a fling. Keep the phone sample intact.
    if (pad()) LISTS.push(
      { name: 'After dark', place: 'Grimmory', ids: [17, 26, 4] },
      { name: 'By the sea', place: 'Grimmory', ids: [29, 19, 30, 8] },
      { name: 'Night patrol', place: 'Kavita', ids: [103, 101, 12] },
      { name: 'First issues', place: 'Kavita', ids: [107, 12, 103] },
      { name: 'Deep space', place: 'Kavita', ids: [6, 25, 101] })
    LISTS.push(DONE)
    this.size = 1
  },
  get reading() { return this.recent.filter(i => progress(i) === 'In progress') },
  get finished() { return this.recent.filter(i => progress(i) === 'Finished') },
  /** The place of a book or a series among the last ones opened. */
  ranks() { const all = new Map(); this.recent.forEach((i, k) => { if (!all.has(entry(i))) all.set(entry(i), k) }); return i => all.get(i) ?? 1e5 },
  /** One library, as the app keeps it: what is being read, what is finished, the rest. */
  order(kavita) {
    const rank = this.ranks(), part = i => B(i).percent === 100 ? 1 : B(i).percent ? 0 : 2
    return books.filter(b => !b.parent && onKavita(b.id) === !!kavita).map(b => b.id).sort((a, b) => part(a) - part(b) || rank(a) - rank(b) || (kavita ? b - a : a - b))
  },
  /** The books you are reading in one library. A series lies there with the issue that comes next. */
  pile(kavita) { return this.order(kavita).filter(i => progress(i) === 'In progress').map(face) },
  done() { const rank = this.ranks(); return books.filter(b => !b.parent && progress(b.id) === 'Finished').map(b => b.id).sort((a, b) => rank(a) - rank(b)) },
  has(i) { return issuesOf(i) ? issuesOf(i).some(x => this.device.has(x)) : this.device.has(i) },
  put(i, percent) {
    delete B(i).aside
    B(i).percent = percent
    this.recent = this.recent.filter(x => x !== i)
    if (percent) this.recent.unshift(i)
    if (!percent || percent === 100) delete PLACE[i]
    if (percent === 100) this.today.add(i)
  },
  /** A page was turned. An unread book is now being read, and so is a finished one that was opened again. */
  turned(i, page) {
    if (!B(i).percent || B(i).percent === 100) this.put(i, 1)
    delete B(i).aside
    PLACE[i] = page
  },

}

// ---- Order and filters -------------------------------------------------------------------------
const plain = t => t.toLowerCase().replace(/^(the|a|an) /, '')
const by = key => (a, b) => { const x = key(B(a)), y = key(B(b)); return typeof x === 'number' ? x - y : x.localeCompare(y) }
const SORTS = {
  Title: ids => ids.sort(by(b => plain(b.title))), Author: ids => ids.sort(by(b => b.author.split(' ').at(-1) + plain(b.title))),
  'Date added': ids => ids.sort((a, b) => b - a), Pages: ids => ids.sort((a, b) => B(b).pages - B(a).pages)
}
const progress = i => B(i).aside || (B(i).percent === 100 ? 'Finished' : B(i).percent ? 'In progress' : 'Not started')
const LENGTHS = ['Under 200', '200 to 400', 'Over 400']
const FACETS = {
  'Reading status': i => [progress(i)], Genre: i => B(i).genres, Author: i => [B(i).author], Series: i => B(i).series ? [B(i).series] : [],
  Language: i => [B(i).language === 'ru' ? 'Russian' : 'English'], Pages: i => [LENGTHS[B(i).pages < 200 ? 0 : B(i).pages <= 400 ? 1 : 2]]
}

/** What the heading of a library can show. Finished books are in Lists. The last three are Kavita's own libraries. */
const VIEWS = {
  'All titles': () => true, 'In progress': i => progress(i) === 'In progress',
  'On hold': i => progress(i) === 'On hold', Dropped: i => progress(i) === 'Dropped',
  'Not started': i => progress(i) === 'Not started', 'On this device': i => State.has(i),
  Books: i => !drawn(i), Comics: i => drawn(i) && B(i).kind !== 'Manga', Manga: i => B(i).kind === 'Manga'
}

/** What one grid shows: which books, in what order, and which filters are on. */
class Shown {
  constructor(first, all, deal, sorts = SORTS) { Object.assign(this, { first, all, deal, sorts, sort: first, on: {}, scope: 'All titles' }) }
  get library() { return ['Books', 'Comics', 'Manga'].includes(this.scope) ? this.scope : 'All titles' }
  get status() {
    const picks = this.on['Reading status'] || []
    return this.shortcuts && picks.length === 1 && this.shortcuts.includes(picks[0]) ? picks[0] : null
  }
  get view() { return this.status || this.scope }
  set view(name) {
    if (this.status) delete this.on['Reading status']
    if (this.shortcuts.includes(name)) {
      this.on['Reading status'] = [name]
      this.scope = this.library
    } else this.scope = name
  }
  get extra() { return this.count - (this.status ? 1 : 0) }
  /** Everything in the view that is chosen, before the filters. */
  base() { return this.all().filter(VIEWS[this.view]) }
  matches(i, but) { return Object.entries(this.on).every(([k, v]) => k === but || !v.length || FACETS[k](i).some(x => v.includes(x))) }
  /** The books, filtered and sorted. */
  ids() { const a = this.search ? [...this.search.ids] : this.all().filter(VIEWS[this.scope]).filter(i => this.matches(i)); return this.sorts[this.sort] ? this.sorts[this.sort](a) : a }
  get count() { return Object.values(this.on).flat().length }
  toggle(k, v) { const a = this.on[k] ??= [], at = a.indexOf(v); at < 0 ? a.push(v) : a.splice(at, 1) }
  clear() { this.on = {} }
  /** Every value of one kind that would still leave a book, with how many. */
  values(k) {
    const pool = this.all().filter(VIEWS[this.scope]).filter(i => this.matches(i, k)), n = new Map()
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
function hint(text, undo) {
  $('.toast', device())?.remove()
  const n = el('<p class="toast" role="status">' + text + '</p>')
  if (undo) {
    const action = el('<button>Undo</button>')
    action.onclick = () => { n.remove(); undo() }
    n.append(action)
  }
  device().append(n)
  fade(n, 0, 1, 140)
  after(undo ? 6000 : 2300, () => fade(n, 1, 0, 220).then(() => n.remove()))
}
