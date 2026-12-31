// ---- Library -----------------------------------------------------------------------------------
const resume = (i, start = 'Start reading') => '<button class="go" data-act="front" tabindex="-1">' + icon('book', 20) + '<span>' + (B(i).percent === 100 ? 'Read again' : B(i).percent ? 'Continue' : start) + '</span>' + icon('arrow', 20) + '</button>'
/** How far you are in a book, and with an issue also how many wait behind it. */
function facts(i, next = 'Up next') {
  const b = B(i)
  if (b.percent === 100) return (b.rating ? stars(b.rating) : '') + '<div class="facts one"><span>' + when(i) + '</span></div>'
  const waiting = b.parent ? issuesOf(b.parent).filter(x => x !== i && B(x).percent < 100).length : 0
  const third = LEFT[i] ? leftOf(i) + ' left' : waiting ? waiting + ' more after it' : b.parent ? 'the last one' : ''
  return '<div class="facts"><b>' + (b.percent ? percentOf(i) + '%' : b.parent ? next : 'Not started') + '</b><span>' + (b.percent ? 'Page ' + pageOf(i) + ' of ' + b.pages : b.pages + ' pages') + '</span>' + (third ? '<span>' + third + '</span>' : '') + '</div>'
}
const say = (i, index, count) => {
  const position = count > 1 ? '<div class="pilePosition">' + (index + 1) + ' of ' + count + '</div>' : ''
  const b = B(i), s = B(b.parent)
  const read = s && b.part ? 'Read ' + issueName(i).toLowerCase() : 'Read'
  return '<h1>' + (s || b).title + '</h1><p>' + (s ? issueName(i) + ' of ' + s.issues.length : b.author) + '</p>' + (s ? parted(i) : line(percentOf(i), 'thick')) + facts(i, 'Next in series') + (pad() ? resume(i, read) : '') + position
}
const tell = i => pad() ? '<b>' + (B(i).percent ? percentOf(i) + '%' : '#' + B(i).part) + '</b>' + line(percentOf(i)) : '<b>' + B(i).title + '</b>' + line(percentOf(i))
const when = i => State.today.has(i) ? 'Finished today' : FINISHED.includes(i) ? 'Finished in ' + MONTHS[FINISHED.indexOf(i)] : 'Finished'
const SOURCES = ['Grimmory', 'Kavita'].map((name, k) => ({ name, ids: () => State.pile(k).filter(i => VIEWS[Library.each[k].library](entry(i))), say, tell, none: '<h1>Nothing in progress</h1><p>Open anything below to start</p>' }))
const pill = (first, filter = true) => '<div class="pill">' + (filter ? '<button data-act="search" aria-label="Search">' + icon('search', 17) + (pad() ? 'Search' : '') + '</button><i></i><button data-act="filter" aria-label="Filter"><u>' + icon('filter', 17) + '</u>' + (pad() ? 'Filter' : '') + '</button><i></i>' : '') + '<button data-act="sort" aria-label="Order">' + icon('sort', 17) + '<span class="sortname">' + first + '</span></button></div>'

const Library = {
  source: 0,
  make() {
    this.each = SOURCES.map((_, k) => new Shown('Last read', () => State.order(k), () => this.deal()))
    this.each.forEach((list, k) => {
      list.shortcuts = k ? ['In progress', 'Not started'] : ['In progress', 'On hold', 'Dropped', 'Not started']
    })
    this.cards = new Map()
    const node = this.node = el('<div class="page library"></div>'), ids = this.shown.ids()
    const spread = '<button class="pileY" data-act="seeall">' + icon('pile', 20, 1.9) + '<b></b></button>'
    if (pad()) {
      this.fold = new Split({
        shelves: SOURCES, cover: { x: 174, y: 112, w: 236, h: 354 }, small: { x: 113, y: 96, w: 60, h: 90 }, items: ids, tools: '<span class="grow"></span>' + spread,
        head: '<h2></h2><div class="right">' + round('wide', 'Reading pane', 'pane') + pill('Last read') + round('down', 'Downloads', 'downloads') + round('more', 'More', 'more') + '</div>'
      })
    } else {
      this.fold = new Fold({
        w: 390, h: 844, hero: 480, shelves: SOURCES, cover: { x: 124, y: 112, w: 142, h: 213 }, small: { x: 20, y: 49, w: 34, h: 51 },
        tools: '<button class="source" data-act="source"><span></span>' + icon('chevron', 16, 2.4) + '</button><span class="grow"></span>' + spread + round('down', 'Downloads', 'downloads') + round('more', 'More', 'more'),
        front: '<header class="stick"><h2></h2>' + pill('Last read') + '</header><div class="grid"></div>'
      })
      $('.grid', this.fold.node).append(...ids.map(i => this.card(i)))
      hideDock(this.fold.roller)
    }
    this.installReturn()
    this.fold.drawn = (p, o, edge) => {
      const full = this.fold.full?.x || 0
      Chrome.away(Math.max(o, full))
      if (pad()) {
        this.fold.parts.front.style.width = px(1280 - RAIL * (1 - full))
        this.fold.parts.front.style.setProperty('--right', px(RAIL * (1 - full) - edge))
        this.fold.node.classList.toggle('whole', full > .5)
      }
      this.handle.style.transform = pad() ? 'translateX(' + px(edge) + ')' : 'translateY(' + px(edge) + ')'
    }
    this.fold.draw()
    if (this.source) { this.fold.back.turnTo(this.source, true); if (this.fold.reel) warm(this.fold.reel.id) }
    this.fold.back.draw()
    node.append(this.fold.node)
    this.head()
    node.addEventListener('keydown', e => {
      const way = { ArrowRight: 1, ArrowLeft: -1 }[e.key]
      if (!way || !e.target.closest('.reel,.back')) return
      this.fold.reel?.turn(way)
      if (e.target.closest('.reel')) this.fold.reel.nodes[this.fold.reel.index].focus({ preventScroll: true })
    })
    return node
  },
  get shown() { return this.each[this.source] },
  /** The tile of a book, made when it is first needed. */
  card(i) { if (!this.cards.has(i)) this.cards.set(i, el(tile(i))); return this.cards.get(i) },
  get tiles() { return pad() ? this.fold.cards : this.cards },
  /** The heading says what the grid shows and is the way to change it. */
  head() {
    const { shown, source } = this, n = shown.ids().length, all = shown.base().length, on = shown.extra, reading = SOURCES[source].ids().length
    $('h2', this.node).innerHTML = '<button class="viewY" data-act="view" aria-haspopup="dialog">' + shown.view + ' <small>' + (on ? n + ' of ' + all : all) + '</small>' + icon('chevron', 16, 2.6) + '</button>'
    const b = $('[data-act=filter]', this.node), p = $('.pileY', this.node), name = $('.source span', this.node)
    $('u', b).innerHTML = on ? '<em>' + on + '</em>' : icon('filter', 17)
    b.setAttribute('aria-label', on ? 'Filter, ' + on + ' on' : 'Filter')
    $('.sortname', this.node).textContent = shown.sort
    if (name) { name.textContent = SOURCES[source].name; name.parentNode.setAttribute('aria-label', SOURCES[source].name + ', change the library') }
    $('b', p).textContent = pad() ? reading + ' in progress' : reading
    p.setAttribute('aria-label', reading + ' in progress, show in this library')
    p.hidden = reading < 2
    if (pad()) p.setAttribute('aria-pressed', shown.view === 'In progress')
    if (shown.search) {
      const field = el('<button class="viewY" data-act="endsearch"></button>')
      field.textContent = shown.search.query + ' ×'
      $('h2', this.node).replaceChildren(field)
    }
    const narrowed = !!shown.search || !!on || shown.view !== shown.library
    const fold = this.fold
    if (String(fold.reel?.ids || []) !== String(SOURCES[source].ids())) fold.back.fill()
    fold.returnable = narrowed && !!reading
    if (fold.full && !fold.returnable && fold.full.goal) fold.full.set(0)
    this.handle.hidden = !fold.returnable
    this.handle.firstChild.textContent = shown.library
    fold.node.classList.toggle('canReturn', fold.returnable)
    $('.back', fold.node).inert = narrowed
    fold.alone(narrowed || pad() && !reading)
  },
  installReturn() {
    const fold = this.fold, wide = pad()
    const grip = this.handle = el('<button class="returnGrip" hidden aria-label="All titles"><span></span></button>')
    fold.node.append(grip)
    const length = wide ? PANE.open - RAIL : fold.hero - 62
    const full = fold.full = new Spring(0, () => fold.draw(), WIDE)
    const navigation = goal => still ? full.set(goal) : full.to(goal)
    if (wide) grip.onclick = () => navigation(1 - full.goal)
    let fromFull, resizing, strip
    const preview = new Spring(0, p => {
      if (wide) fold.a.set(1 - p)
      else { fold.preview = p; fold.lift = length * p; fold.draw() }
    }, wide ? WIDE : FOLD)
    const release = commit => {
      grip.classList.remove('ready')
      if (!commit || !fold.returnable) {
        const reset = () => { if (wide && fold.returnable) fold.q.set(strip) }
        if (still) { preview.set(0); reset() } else preview.to(0, { done: reset })
        return
      }
      const list = this.shown, y = fold.roller.y, previousStrip = strip
      const saved = { scope: list.scope, on: list.on, search: list.search, beforePile: list.beforePile }
      const message = list.search ? 'Search cleared' : list.extra ? 'Filters cleared' : list.view + ' closed'
      if (!wide) {
        fold.lift = fold.preview = 0
        fold.roller.y = 0
        fold.al.set(1 - preview.x)
      }
      moving.delete(preview)
      preview.x = preview.goal = 0
      list.scope = list.library
      list.search = list.beforePile = null
      list.clear()
      this.deal()
      fold.roller.y = 0
      hint(message, () => {
        if (this.shown !== list || Chrome.tab !== 0) return
        Object.assign(list, saved)
        this.deal()
        if (wide) { fold.a.set(1); fold.q.set(previousStrip) } else fold.al.set(1)
        fold.roller.y = y
      })
    }
    const start = () => {
      fold.roller.halt()
      fromFull = full.goal
      resizing = !!fromFull
      if (wide) { strip = fold.q.goal; fold.q.set(0) }
    }
    drag(grip, {
      axis: wide ? 'x' : 'y',
      can: () => fold.returnable && !moving.has(full) && !moving.has(preview) && !moving.has(wide ? fold.a : fold.al),
      begin: start,
      move: d => {
        if (wide && (fromFull || d < 0)) resizing = true
        if (resizing) full.set(unit(fromFull - d / RAIL))
        preview.set(resizing ? 0 : unit(d / length))
        grip.classList.toggle('ready', preview.x >= .5)
      },
      end: (d, v, cancelled) => {
        if (resizing) {
          fold.q.set(strip)
          navigation(cancelled ? fromFull : +(Math.abs(v) > 250 ? v < 0 : full.x > .5))
        } else release(!cancelled && preview.x >= .5)
      }
    })
    grip.onkeydown = e => {
      if (e.key === (wide ? 'ArrowRight' : 'ArrowDown') || e.key === 'Enter') {
        e.preventDefault()
        if (full.goal) return navigation(0)
        start()
        release(true)
      }
    }
  },
  deal() {
    const { fold, shown } = this, ids = shown.ids(), on = shown.extra
    const none = '<div class="nothing"><b>' + (on ? 'Nothing matches these filters' : { 'In progress': 'Nothing in progress', 'On hold': 'Nothing on hold', Dropped: 'Nothing dropped', 'Not started': 'You have started everything', 'On this device': 'Nothing on this device yet' }[shown.view] || 'Nothing here yet') + '</b><button class="go plain" data-act="' + (on ? 'clear">Clear filters' : 'viewed" data-v="All titles">Show all titles') + '</button></div>'
    dealt(fold.roll, [...this.tiles.values()], () => {
      $('.nothing', this.node)?.remove()
      if (pad()) {
        fold.lay(ids)
        fold.deep = false
        fold.roller.y = 0
        fold.draw()
        if (!ids.length) $('.spread', this.node).append(el(none))
      } else {
        const listed = fold.roller.now >= fold.range - 1
        $('.grid', this.node).replaceChildren(...ids.length ? ids.map(i => this.card(i)) : [el(none)])
        if (listed) fold.roller.y = fold.range
      }
      this.head()
    })
  },
  /** Another view of the same library. On the phone the list comes up: it is what you asked for. */
  view(name) {
    if (name === this.shown.view && !this.shown.search) return
    this.shown.search = this.shown.beforePile = null
    this.shown.view = name
    this.deal()
    if (!pad() && name !== this.shown.library) this.fold.roller.y = 1
  },
  /** Another library: its pile pushes the old one out, and the grid is dealt again. */
  to(k, quick) {
    if (k === this.source) return
    this.source = k
    this.fold.back.turnTo(k, quick)
    if (this.fold.reel) warm(this.fold.reel.id)
    Chrome.mark()
    if (!quick) return this.deal()
    pad() ? this.fold.lay(this.shown.ids()) : $('.grid', this.node).replaceChildren(...this.shown.ids().map(i => this.card(i)))
    this.fold.roller.y = 0
    this.fold.draw()
    this.head()
  },
  home() { return foldSource(this.fold, changed) },
  /** After reading, the line grows from the old place to the new one. A finished issue makes room for the next. */
  refresh(i) {
    const { back, parts } = this.fold, k = +onKavita(i), was = back.reels[k]?.ids || [], ids = SOURCES[k].ids(), at = ids.indexOf(i)
    const lines = n => n < 0 ? [] : [parts.words, parts.mini].map(p => fillOf(p.children[k].children[n])).filter(Boolean), old = was.includes(i) ? lines(was.indexOf(i))[0]?.style.width : 0
    if (String(was) !== String(ids)) {
      back.fill()
      const next = ids.includes(i) ? i : face(entry(i))
      if (ids.includes(next)) back.reels[k].show(next)
      if (k === this.source) this.deal()
    } else if (at >= 0) {
      parts.words.children[k].children[at].innerHTML = say(i, at, ids.length)
      parts.mini.children[k].children[at].innerHTML = tell(i)
    }
    this.mark(i)
    const now = lines(at), to = now[0]?.style.width
    if (!still && old && to && old !== to) for (const n of now) n.animate([{ width: old }, { width: to }], { duration: 900, easing: 'cubic-bezier(.3,0,.2,1)' })
  },
  /** The tile of one book, or of its series, says how far it is and whether it is on this device. */
  mark(i) {
    const card = this.tiles.get(entry(i))
    if (card) card.innerHTML = inTile(entry(i))
    this.head()
  }
}

// ---- Dock, rail and the three pages ------------------------------------------------------------
const TABS = [['library', 'Library'], ['lists', 'Lists'], ['journal', 'Journal']]
const TAB = { z: 1, k: 150 }
const Chrome = {
  tab: 0, pages: [],
  make() {
    const one = (k, name, act, n, from) => '<button data-act="' + act + '" data-n="' + n + '"' + (from === undefined ? '' : ' data-from="' + from + '"') + ' aria-label="' + name + '">' + icon(k) + '<span>' + name + '</span></button>'
    const tabs = TABS.map(([k, name], n) => one(k, name, 'tab', n)), last = one('settings', 'Settings', 'later', '')
    const items = pad() ? one('library', 'Grimmory', 'tab', 0, 0) + one('comics', 'Kavita', 'tab', 0, 1) + one('folder', 'Local', 'later', '') + one('plus', 'Add', 'later', '') + '<i></i><u></u>' + tabs[1] + tabs[2] + last : tabs.join('') + last
    this.bar = el(pad() ? '<nav class="rail">' + items + '</nav>' : '<nav class="dock"><div>' + items + '</div></nav>')
    this.down = new Spring(0, () => this.place(), { z: 1, k: 420 })
    this.gone = 0
    this.pages = [Library.make(), Lists.make(), Journal.make()]
    $('.pages').append(...this.pages)
    $('.root').append(this.bar)
    this.pages.forEach((p, n) => { p.hidden = n !== this.tab })
    if (this.tab === 1 && Lists.stale) Lists.fill()
    this.mark()
  },
  mark() {
    if (!this.bar) return
    this.pages.forEach((p, n) => { p.inert = n !== this.tab })
    $$('[data-act=tab]', this.bar).forEach(b => +b.dataset.n === this.tab && (b.dataset.from ?? Library.source) == Library.source ? b.setAttribute('aria-current', 'page') : b.removeAttribute('aria-current'))
    device().dataset.tab = TABS[this.tab][0]
  },
  place() {
    const y = Math.max(this.down.x, this.gone)
    this.bar.style.transform = pad() ? 'translateX(' + px(-RAIL * this.gone) + ')' : 'translateY(' + px(110 * y) + ')'
  },
  away(o) { if (this.gone !== o) { this.gone = o; this.place() } },
  /** What scrolls on the page that is open. */
  roller() { return [Library.fold, Lists, Journal.now][this.tab].roller },
  /** The new page slides over the old one, from the side its button is on. */
  go(n) {
    if (n === this.tab) return void this.roller().to(0)
    if (this.slide) { moving.delete(this.slide); this.slide.done?.() }
    const a = this.pages[this.tab], b = this.pages[n], way = n > this.tab ? 1 : -1, axis = pad() ? 'Y' : 'X', size = pad() ? 800 : 390
    this.tab = n
    this.mark()
    this.down.to(0)
    b.hidden = false
    if (n === 1 && Lists.stale) Lists.fill()
    if (n === 2) Journal.seen()
    if (still) { a.hidden = true; return void fade(b, 0, 1) }
    b.classList.add('overY')
    // On a tablet the book's colour stays: the old sheet fades and the new one comes in 28 from the end.
    this.slide = new Spring(0, pad() ? t => {
      if (n) { b.style.opacity = unit(t * 1.4); b.style.transform = 'translateX(' + px((1 - t) * 28) + ')' }
      if (a !== this.pages[0]) a.style.opacity = 1 - unit(t * 1.6)
    } : t => {
      b.style.transform = 'translate' + axis + '(' + px((1 - t) * size * way) + ')'
      a.style.transform = 'translate' + axis + '(' + px(-t * size * .26 * way) + ')'
      a.style.setProperty('--dim', (unit(t) * .45).toFixed(3))
    }, TAB)
    this.slide.draw(0)
    this.slide.to(1, { done: () => {
      this.slide = null
      a.hidden = true
      b.classList.remove('overY')
      for (const p of [a, b]) { p.style.transform = p.style.opacity = ''; p.style.removeProperty('--dim') }
    } })
  }
}
/** Loop's rule for the phone dock: down hides it, up or the start of the page brings it back. */
function hideDock(roller) {
  let last = 0
  roller.follow.push(y => {
    const d = y - last
    if (Math.abs(d) < 5) return
    last = y
    const goal = d > 0 && y > 60 ? 1 : 0
    if (Chrome.down.goal !== goal && !still) Chrome.down.to(goal)
  })
}
