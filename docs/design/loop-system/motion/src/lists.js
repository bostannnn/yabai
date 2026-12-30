// ---- Piles that slide over each other ------------------------------------------------------------
/**
 * Cards in a scrolling column. A card stops at the top, `step` units below the one before it, and
 * sinks back while the next cards come over it. `full` holds where each card lies in the column.
 */
function pile(roller, cards, step, full) {
  const high = cards.map(n => n.offsetHeight)
  const draw = s => {
    const at = cards.map((_, k) => Math.max(full[k] - s, k * step))
    let depth = 0, low = Infinity
    for (let k = cards.length - 1; k >= 0; k--) {
      const n = cards[k], next = at[k + 1]
      if (next !== undefined) depth += unit(1 - (next - at[k] - step) / (full[k + 1] - full[k] - step))
      const d = still ? 0 : Math.min(depth, 5), down = at[k] - (full[k] - s), size = 1 - .034 * d, over = at[k] + high[k] * size - low
      n.style.transform = down || d ? move(0, down, size) : ''
      // A tall card never hangs out below a shorter one that lies on it.
      n.style.clipPath = over > 0 && high[k] ? 'inset(-40px -40px ' + px(over / size) + ' -40px)' : ''
      low = Math.min(low, at[k] + high[k] * size - 28)
      n.style.setProperty('--dim', (still ? 0 : Math.min(.62, .2 * d)).toFixed(3))
      n.style.visibility = d > 4.6 ? 'hidden' : ''
      if (full[k] - s < roller.node.clientHeight * .82) n.classList.add('seenY')
    }
  }
  cards.forEach((n, k) => { n.style.zIndex = k })
  roller.follow.push(draw)
  draw(roller.now)
}

/** Each tablet pile has a clipped viewport and a stop of its own. Measure only after it is visible. */
function tabletPile(roller, cards, y) {
  const col = $('.col', roller.node), height = roller.node.clientHeight
  const full = cards.map(card => card.offsetTop), last = cards.at(-1)
  const bottom = full.at(-1) + last.offsetHeight + 24
  const stop = full.at(-1) - 8 * (cards.length - 1)
  col.style.height = px(bottom <= height ? height : Math.max(bottom, height + stop))
  roller.follow.length = 0
  roller.follow.push(at => roller.node.classList.toggle('scrolledY', at > 0))
  roller.y = y
  pile(roller, cards, 8, full)
  return full.map((top, index) => top - 8 * index)
}

// ---- Lists -------------------------------------------------------------------------------------
const count = (n, word = 'book') => n + ' ' + word + (n === 1 ? '' : 's')
/** A series isn't a book, so a list with one in it counts titles. */
const counted = ids => count(ids.length, ids.some(issuesOf) ? 'title' : 'book')
const listCard = l => '<button class="folder" data-act="list" data-n="' + LISTS.indexOf(l) + '" aria-label="' + l.name + ', ' + counted(l.ids) + '">' + (l.ids.length ? field(l.ids[0]) : '<i class="art blank"></i>') + '<b>' + l.name + '</b><small>' + (l.ids.length ? counted(l.ids) : 'Empty') + ' · ' + l.place + '</small><span class="fan">' + l.ids.slice(0, 3).map((i, n) => cover(i, '', 'style="--n:' + n + '"')).join('') + '</span></button>'

const Lists = {
  make() {
    this.node = el('<div class="page lists"><header class="top"><h1>Lists</h1>' + round('plus', 'New list', 'newlist', 'strong') + '</header><button class="findrow" data-act="searchlists">' + icon('search', 19) + 'Search lists and books</button><div class="roll" tabindex="-1"></div></div>')
    if (pad()) {
      const grid = $('.roll', this.node)
      grid.className = 'columns'
      this.columns = ['Your lists', 'Grimmory', 'Kavita'].map(place => {
        const section = el('<section class="roll" tabindex="0" aria-label="' + place + '"><div class="col"></div></section>')
        grid.append(section)
        return { place, roller: new Roll(section) }
      })
      this.roller = this.columns[0].roller
    } else {
      this.roller = new Roll($('.roll', this.node))
      hideDock(this.roller)
      this.base = this.roller.follow.length
    }
    this.fill()
    return this.node
  },
  fill() {
    this.stale = false
    if (pad()) {
      // Keep the existing viewports through a refresh or a trip into a book.
      if (!this.node.clientHeight) { this.stale = true; return }
      for (const column of this.columns) {
        const { place, roller, stops, items } = column
        const lists = LISTS.filter(l => l.place === place || l.auto && place === 'Your lists')
        const y = roller.now
        // Find the old leading folder by identity, even when a new one precedes it.
        const lead = stops?.findLastIndex(stop => stop <= y) ?? -1
        const index = lead < 0 ? -1 : lists.indexOf(items[lead])
        roller.halt()
        $('.col', roller.node).innerHTML = '<h3>' + place + '</h3>' + lists.map(listCard).join('')
        column.items = lists
        column.stops = tabletPile(roller, $$('.folder', roller.node), y)
        if (index >= 0) roller.y = column.stops[index] + y - stops[lead]
      }
      return
    }
    const roll = this.roller.node
    this.roller.follow.length = this.base
    roll.innerHTML = '<div class="folders">' + LISTS.map(listCard).join('') + '</div>'
    const cards = $$('.folder', roll)
    pile(this.roller, cards, 8, cards.map((_, k) => k * 112))
  }
}

// ---- A page with one list, one pile or one series ------------------------------------------------
const listSay = i => {
  const x = face(i), b = B(x), s = B(b.parent)
  const whole = issuesOf(i) && B(i).percent === 100
  return '<h1>' + (s || b).title + '</h1><p>' + (whole ? count(s.issues.length, issueWord(s)) : s ? issueName(x) + ' of ' + s.issues.length : b.author) + '</p>' + (whole || !s && (!b.percent || b.percent === 100) ? '' : s ? parted(x) : line(percentOf(x), 'thick')) + facts(x) + resume(x)
}

/** A folder comes out of the drawer and becomes the page. */
const fromFolder = card => ({
  box: () => box(card), covers: () => $$('.fan .cov', card), title: $('b', card), size: pad() ? 20 / 24 : 22 / 32, folder: true,
  hide: yes => card.classList.toggle('gone', yes), here: () => card.isConnected
})
/** A series lies in the grid as a small stack. The stack opens, and its issues go to their places. */
const fromStack = card => ({
  box: () => box($('.heap', card) || $('.cov', card)), covers: () => $$('.cov', card).reverse(), title: $('b', card), size: parseFloat(getComputedStyle($('b', card)).fontSize) / (pad() ? 24 : 32), stack: true,
  hide: yes => { for (const n of $$('.cov', card)) n.classList.toggle('gone', yes) }, here: () => card.isConnected && card.getClientRects().length > 0
})
/** The pile at the back of the Library spreads out: its sheet leaves, a new one brings the grid. */
const fromPile = () => {
  const { fold, source } = Library, ids = String(SOURCES[source].ids())
  return {
    box: () => ({ x: 0, y: 0, w: screen().w, h: fold.edge }), covers: () => fold.reel.nodes.filter(n => n.style.visibility !== 'hidden').sort((a, b) => b.style.zIndex - a.style.zIndex),
    hide: yes => { for (const n of fold.reel?.nodes || []) n.classList.toggle('gone', yes) }, here: () => String(SOURCES[source].ids()) === ids,
    /** Everything above the sheet that is leaving belongs to the new page. */
    window(p) {
      const o = ramp(p, 0, .6)
      fold.out = o
      fold.draw()
      return { x: 0, y: 0, w: screen().w, h: Math.min(screen().h, fold.edge + (screen().h - fold.edge + 40) * o) }
    }
  }
}
/** A series as a page: what is left comes first. */
const seriesPage = id => ({
  name: B(id).title, note: B(id).author, series: id, ids: unreadFirst(id), sort: 'Unread first',
  sorts: { [rightToLeft(issuesOf(id)[0]) ? 'Volume number' : 'Issue number']: ids => ids.sort((a, b) => B(a).part - B(b).part) }
})

/** The covers of the pile go to their own places in the grid; on the tablet they become the new pile. */
class ListPage extends Layer {
  constructor(l, origin) {
    super(origin.window || pad() ? 'spread' : 'full', el('<section class="layer listpage' + (l.series ? ' seriesY' : '') + '" role="dialog" aria-label="' + l.name + '"><div class="face win"></div><div class="fly"></div></section>'))
    this.l = l
    this.origin = origin
    this.face = $('.win', this.node)
    this.fly = $('.fly', this.node)
    this.inside = l.series ? inIssue : inTile
    this.shown = new Shown(l.sort || 'List order', () => l.series ? unreadFirst(l.series) : [...l.ids], () => this.deal(), l.sorts)
    const word = l.series ? issueWord(B(l.series), 2) : l.ids.some(issuesOf) ? 'titles' : 'books', load = l.series ? '<button class="round" data-act="loadall"></button>' : ''
    const tools = round('left', 'Back', 'back') + (l.series && !pad() ? '<h1>' + l.name + '</h1>' : '') + '<span class="grow"></span>' + (pad() ? '' : load), head = '<h2>' + word[0].toUpperCase() + word.slice(1) + ' <small>' + l.ids.length + '</small></h2>', sort = pill(this.shown.sort, false)
    if (pad()) {
      this.fold = new Split({
        shelves: [{ ids: () => l.ids, say: listSay, tell: i => l.series ? '<b>' + issueName(i).split(' ')[1] + '</b><small>of ' + l.ids.length + '</small>' : '<b>' + l.ids.length + '</b><small>' + word + '</small>' }], items: l.ids, tools, cover: { x: 130, y: 112, w: 236, h: 354 }, small: { x: 68, y: 96, w: 60, h: 90 },
        head: round('left', 'Back', 'back') + '<h2>' + l.name + '</h2><div class="right">' + sort + load + '</div>', inside: this.inside, ...l.series ? { cols: [5, 8], foot: 58 } : {}
      })
    } else {
      this.cards = new Map(l.ids.map(i => [i, el(tile(i, this.inside))]))
      this.fold = new Fold({
        w: 390, h: 844, hero: this.next() ? 344 : 258, tools, shelves: [{ ids: () => [], tone: l.ids[0], say: () => this.say(), tell: () => '<b class="only">' + l.name + '</b>' }],
        front: '<header class="stick">' + head + sort + '</header><div class="grid' + (l.series ? ' three' : '') + '"></div>'
      })
      $('.grid', this.fold.node).append(...this.cards.values())
    }
    this.face.append(this.fold.node)
    // On a tablet a list's page is the sheet alone, and so is a series on every size: no pile behind it.
    if (pad() || l.series) this.fold.alone(true, true)
    const next = !pad() && l.series && this.next()
    if (next) this.face.append(el('<button class="readpill" data-act="read" data-id="' + next + '">' + cover(next) + '<b>' + (B(next).percent ? 'Continue ' : 'Read ') + issueName(next) + '</b>' + icon('arrow', 20) + '</button>'))
    this.loads()
  }
  get tiles() { return pad() ? this.fold.cards : this.cards }
  /** The book of this list that is being read, or the issue that comes next. The pile doesn't need the shortcut. */
  next() {
    const { l } = this
    if (l.shelf) return 0
    if (l.series) return B(face(l.series)).percent === 100 ? 0 : face(l.series)
    return l.ids.map(face).find(i => State.reading.includes(i))
  }
  say() {
    const { l } = this, now = this.next(), all = l.series ? issuesOf(l.series) : l.ids, read = all.filter(i => B(i).percent === 100).length, pages = l.ids.reduce((n, i) => n + B(i).pages, 0).toLocaleString('en') + ' pages'
    return '<h1>' + l.name + '</h1><p>' + (l.note || l.place) + '</p><div class="facts"><b>' + (l.series ? count(all.length, issueWord(B(l.series))) : counted(l.ids)) + '</b><span>' + (l.series ? read === all.length ? 'all read' : read ? read + ' read' : 'none read yet' : pages) + '</span></div>'
      + (now ? '<button class="resume" data-act="read" data-id="' + now + '">' + cover(now) + '<span><small>' + (B(now).percent ? 'Continue · page ' + pageOf(now) : l.series && read ? 'Up next' : 'Start') + '</small><b>' + (l.series ? issueName(now) : B(now).title) + '</b></span>' + icon('arrow', 20) + '</button>' : '')
  }
  deal() {
    const ids = this.shown.ids(), { fold } = this
    $('.sortname', this.node).textContent = this.shown.sort
    dealt(fold.roll, [...this.tiles.values()], () => {
      if (!pad()) return $('.grid', this.node).replaceChildren(...ids.map(i => this.cards.get(i)))
      fold.lay(ids)
      fold.deep = false
      fold.roller.y = 0
      fold.draw()
    })
  }
  /** One button brings every issue that is left to this device, or takes all of them away again. */
  loads() {
    const b = $('[data-act=loadall]', this.node)
    if (!b) return
    const all = this.wanted().every(i => State.device.has(i))
    b.innerHTML = icon(all ? 'check' : 'down')
    b.setAttribute('aria-label', all ? 'Remove from this device' : 'Download what is left')
    b.setAttribute('aria-pressed', all)
  }
  wanted() { const ids = issuesOf(this.l.series), left = ids.filter(i => B(i).percent < 100); return left.length ? left : ids }
  loadAll() {
    const ids = this.wanted(), all = ids.every(i => State.device.has(i)), size = ids.reduce((n, i) => n + +megabytes(i), 0).toFixed(0), word = issueWord(B(this.l.series))
    for (const i of ids) all ? State.device.delete(i) : State.device.add(i)
    this.shown.ids().forEach((i, k) => { const t = this.tiles.get(i); t.style.setProperty('--k', Math.min(k, 12)); t.innerHTML = this.inside(i) })
    this.loads()
    Library.mark(ids[0])
    hint(count(ids.length, word) + (all ? ' removed from this device' : ' on this device · ' + size + ' MB'))
  }
  mark(i) {
    const { l, fold } = this, e = l.series ? i : l.ids.includes(i) ? i : entry(i), card = this.tiles.get(e)
    if (card) card.innerHTML = this.inside(e)
    this.loads()
    if (pad()) {
      l.ids.forEach((x, k) => { if (l.series || x === e) fold.parts.words.children[0].children[k].innerHTML = listSay(x) })
      if (l.series && B(i).percent === 100 && this.next()) fold.reel.show(this.next())
    } else $('.say', fold.node).innerHTML = this.say()
    if (l.series && this.shown.sort === 'Unread first' && String(this.shown.ids()) !== String(this.dealtY ?? l.ids)) { this.dealtY = this.shown.ids(); this.deal() }
  }
  ready() {
    const { origin, fold, l } = this, title = $(pad() ? 'header h2' : l.series ? '.tools h1' : '.say h1', fold.node)
    this.from = origin.box()
    this.flyers = origin.covers().map(c => {
      const target = $((pad() ? '.spread' : '.grid') + ' .cov[data-book="' + c.dataset.book + '"]', fold.node)
      return target && { a: box(c), b: box(target), node: el(cover(+c.dataset.book, 'big')), tile: target, from: c.style.getPropertyValue('--shade') || 0, to: target.style.getPropertyValue('--shade') || 0 }
    }).filter(Boolean)
    for (const f of this.flyers) { f.node.style.width = px(f.b.w); f.node.style.height = px(f.b.h); this.fly.prepend(f.node) }
    const b = box(title)
    // The pile has no name on the screen, so the page brings its own; a folder and a stack hand theirs over.
    this.name = { node: el('<h1 class="named">' + l.name + '</h1>'), a: origin.title ? box(origin.title) : { ...b, y: b.y + 26 }, b }
    this.fly.append(this.name.node)
    origin.hide(true)
  }
  going() {
    this.plain = this.fold.p > .2 || !this.origin.here()
    if (!this.plain) atRest(this, () => { this.from = this.origin.box(); if (this.origin.stack) this.back() })
    this.origin.hide(true)
  }
  /** After reading, another issue may lie on top of the stack. The title waits behind the covers. */
  back() {
    const now = this.origin.covers()
    this.flyers.forEach((f, k) => { if (now[k]) f.a = box(now[k]) })
    this.name.a = box(this.origin.title)
  }
  left() { this.origin.hide(false); if (this.origin.folder && Lists.stale) Lists.fill() }
  paint(p) {
    const { fold, face, from, origin } = this, { w, h } = screen(), flying = p !== 1, wide = !!origin.window
    const wait = 1 - ramp(p, wide ? .26 : .12, 1)
    if (pad()) { if (fold.reel) fold.reel.come = flying && !this.plain ? ramp(p, .4, .95) : 1; fold.out = wait } else fold.lift = wait * (h - fold.edge + 20)
    fold.draw()
    if (!from) return
    const b = wide ? origin.window(p) : mixBox(from, { x: 0, y: 0, w, h }, p)
    const cut = air => 'inset(' + [b.y - air, w - b.x - b.w - air, h - b.y - b.h, b.x - air].map(px).join(' ') + (wide ? '' : ' round ' + px(mix(origin.stack ? 3 : 26, 46, unit(p * 2)))) + ')'
    face.style.clipPath = flying ? cut(0) : ''
    face.style.opacity = wide ? ramp(p, 0, .16) : origin.stack ? ramp(p, 0, .1) : 1
    // Covers may rise over the folder's upper edge, but never hang out below it.
    this.fly.style.clipPath = flying && origin.folder ? cut(60) : ''
    face.style.transform = this.behind || ''
    this.fly.style.visibility = flying ? '' : 'hidden'
    this.fly.style.opacity = this.plain ? ramp(1 - p, .5, .9) : 1
    fold.node.classList.toggle('waitsY', flying && !this.plain)
    fold.node.style.setProperty('--come', ramp(p, .45, .92).toFixed(3))
    this.flyers.forEach((f, k) => {
      f.tile.classList.toggle('gone', flying && !this.plain)
      const q = ramp(p, .02 + k * .03, .87 + k * .03), at = mixBox(f.a, f.b, q)
      at.y -= Math.sin(q * Math.PI) * (30 - k * 6)
      f.node.style.transform = move(at.x, at.y, at.w / f.b.w)
      f.node.style.setProperty('--shade', mix(+f.from, +f.to, q).toFixed(3))
    })
    const n = this.name, q = ramp(p, 0, .85)
    n.node.style.transform = move(mix(n.a.x, n.b.x, q), mix(n.a.y, n.b.y, q), mix(origin.title ? origin.size : 1, 1, q))
    n.node.style.opacity = wide ? ramp(p, .3, .7) : origin.stack ? ramp(p, .3, .62) : 1
  }
  source() {
    if (pad()) return foldSource(this.fold, changed)
    const mark = () => $('.readpill .cov', this.node) || $('.resume .cov', this.node)
    return { box: () => box(mark() || $('.back', this.node)), hide: yes => mark()?.classList.toggle('gone', yes), away: o => { this.fold.out = o; this.fold.draw() }, back: changed, focus: () => $('.resume', this.node)?.focus({ preventScroll: true }) }
  }
}
