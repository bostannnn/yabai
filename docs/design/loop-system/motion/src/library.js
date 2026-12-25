// ---- Library -----------------------------------------------------------------------------------
const resume = i => '<button class="go" data-act="front" tabindex="-1">' + icon('book', 20) + '<span>' + (B(i).percent === 100 ? 'Read again' : B(i).percent ? 'Continue' : 'Start reading') + '</span>' + icon('arrow', 20) + '</button>'
const say = i => '<h1>' + B(i).title + '</h1><p>' + B(i).author + '</p>' + line(percentOf(i), 'thick') + '<div class="facts"><b>' + percentOf(i) + '%</b><span>Page ' + pageOf(i) + ' of ' + B(i).pages + '</span>' + (LEFT[i] ? '<span>' + leftOf(i) + ' left</span>' : '') + '</div>' + (pad() ? resume(i) : '')
const tell = i => pad() ? '<b>' + percentOf(i) + '%</b>' + line(percentOf(i)) : '<b>' + B(i).title + '</b>' + line(percentOf(i))
const when = i => State.today.has(i) ? 'Finished today' : 'Finished in ' + MONTHS[FINISHED.indexOf(i)]
const sayDone = i => '<h1>' + B(i).title + '</h1><p>' + B(i).author + '</p>' + (B(i).rating ? stars(B(i).rating) : '') + '<div class="facts one"><span>' + when(i) + '</span></div>' + (pad() ? resume(i) : '')
const tellDone = i => pad() ? icon('check', 24, 2.6) : '<b>' + B(i).title + '</b><small>' + when(i) + '</small>'
const SHELVES = [
  { name: 'In progress', ids: () => State.reading, say, tell, none: '<h1>Nothing in progress</h1><p>Open any book below to start</p>' },
  { name: 'Finished', ids: () => State.finished, say: sayDone, tell: tellDone, none: '<h1>Nothing finished yet</h1><p>Your finished books will lie here</p>' }
]
const switcher = () => '<div class="choose"><div class="seg" role="group" aria-label="Shelf"><i></i>' + SHELVES.map((s, k) => '<button data-act="shelf" data-n="' + k + '" aria-pressed="' + !k + '"><b>' + s.name + '</b> <small>' + s.ids().length + '</small></button>').join('') + '</div><button class="all" data-act="seeall">See all</button></div>'
const pill = (first, filter = true) => '<div class="pill">' + (filter ? '<button data-act="filter" aria-label="Filter"><u>' + icon('filter', 17) + '</u>Filter</button><i></i>' : '') + '<button data-act="sort">' + icon('sort', 17) + '<span class="sortname">' + first + '</span></button></div>'

const Library = {
  make() {
    this.scope = null
    this.shown = new Shown('Last read', () => this.scope === null ? State.order() : SHELVES[this.scope].ids(), () => this.deal())
    const node = this.node = el('<div class="page library"></div>'), ids = this.shown.ids()
    const tools = '<button class="source" data-act="source">Grimmory ' + icon('chevron', 16, 2.4) + '</button>'
    if (pad()) {
      this.fold = new Split({
        shelves: SHELVES, cover: { x: 174, y: 146, w: 236, h: 354 }, small: { x: 113, y: 96, w: 60, h: 90 }, items: ids, tools, choose: switcher(),
        head: '<h2></h2><div class="right">' + round('wide', 'Reading pane', 'pane') + round('search', 'Search', 'search') + pill('Last read') + round('down', 'Downloads', 'downloads') + round('more', 'More', 'more') + '</div>'
      })
    } else {
      this.cards = new Map(books.map(b => [b.id, el(tile(b.id))]))
      this.fold = new Fold({
        w: 390, h: 844, hero: 510, shelves: SHELVES, cover: { x: 119, y: 158, w: 152, h: 228 }, small: { x: 20, y: 49, w: 34, h: 51 }, choose: switcher(),
        tools: tools + '<span class="grow"></span>' + round('down', 'Downloads', 'downloads') + round('more', 'More', 'more'),
        front: '<header class="stick"><h2></h2>' + pill('Last read') + '</header><div class="grid"></div>'
      })
      $('.grid', this.fold.node).append(...ids.map(i => this.cards.get(i)))
      hideDock(this.fold.roller)
    }
    this.fold.drawn = (p, o) => Chrome.away(o)
    this.fold.back.moved = x => this.fold.node.style.setProperty('--seg', x.toFixed(4))
    this.fold.back.draw()
    node.append(this.fold.node)
    this.head()
    node.addEventListener('keydown', e => {
      const way = { ArrowRight: 1, ArrowLeft: -1 }[e.key]
      if (!way || !e.target.closest('.reel,.back') || e.target.closest('.choose')) return
      this.fold.reel?.turn(way)
      if (e.target.closest('.reel')) this.fold.reel.nodes[this.fold.reel.index].focus({ preventScroll: true })
    })
    return node
  },
  /** The title says what the grid shows, the buttons say what is on. */
  head() {
    const n = this.shown.ids().length, all = this.shown.base().length, on = this.shown.count, name = this.scope === null ? 'All titles' : SHELVES[this.scope].name
    $('h2', this.node).innerHTML = (this.scope === null ? '' : round('left', 'All titles', 'allbooks')) + (on ? n + (n === 1 ? ' book' : ' books') + ' <small>of ' + all + '</small>' : name + ' <small>' + all + '</small>')
    const b = $('[data-act=filter]', this.node)
    $('u', b).innerHTML = on ? '<em>' + on + '</em>' : icon('filter', 17)
    b.setAttribute('aria-label', on ? 'Filter, ' + on + ' on' : 'Filter')
    $('.sortname', this.node).textContent = this.shown.sort
    $('.all', this.node).hidden = !SHELVES[this.fold.back.on].ids().length
    $$('.seg small', this.node).forEach((s, k) => { s.textContent = SHELVES[k].ids().length })
  },
  deal() {
    const ids = this.shown.ids(), { fold } = this, none = '<div class="nothing"><b>No books match</b><button class="go plain" data-act="clear">Clear filters</button></div>'
    dealt(fold.roll, pad() ? [...fold.cards.values()] : [...this.cards.values()], () => {
      $('.nothing', this.node)?.remove()
      if (pad()) {
        fold.lay(ids)
        fold.deep = false
        fold.roller.y = 0
        fold.draw()
        if (!ids.length) $('.spread', this.node).append(el(none))
      } else {
        const listed = fold.roller.now >= fold.range - 1
        $('.grid', this.node).replaceChildren(...ids.length ? ids.map(i => this.cards.get(i)) : [el(none)])
        if (listed) fold.roller.y = fold.range
      }
      this.head()
    })
  },
  shelf(k) {
    this.fold.back.turnTo(k)
    $$('.seg button', this.node).forEach((b, n) => b.setAttribute('aria-pressed', n === k))
    this.scope === null ? this.head() : this.only(k)
  },
  /** Tablet: the sheet keeps only the books of one shelf. Back brings all of them again. */
  only(k) {
    const { shown } = this
    this.scope = k
    shown.clear()
    shown.sort = shown.first = k === 1 ? 'Date finished' : 'Last read'
    $('.all', this.node).setAttribute('aria-pressed', k !== null)
    this.deal()
  },
  source() { return foldSource(this.fold, changed) },
  /** After reading, the line grows from the old place to the new one. */
  refresh(i) {
    const { back, parts } = this.fold, k = State.reading.indexOf(i), old = back.reels[0] ? back.reels[0].ids.indexOf(i) : -1, done = !!back.reels[1]?.ids.includes(i)
    const lines = n => n < 0 ? [] : [parts.words, parts.mini].map(p => $('.line i', p.children[0].children[n])), was = lines(old)[0]?.style.width
    if ((old < 0) !== (k < 0) || done !== State.finished.includes(i)) {
      back.fill()
      const shelf = back.reels[k < 0 ? 1 : 0]
      if (shelf?.ids.includes(i)) shelf.show(i)
      this.deal()
    } else if (k >= 0) {
      parts.words.children[0].children[k].innerHTML = say(i)
      parts.mini.children[0].children[k].innerHTML = tell(i)
    }
    this.mark(i)
    const now = lines(k), to = now[0]?.style.width
    if (!still && was && to && was !== to) for (const n of now) n.animate([{ width: was }, { width: to }], { duration: 900, easing: 'cubic-bezier(.3,0,.2,1)' })
  },
  /** The tile of one book says how far it is and whether it is on this device. */
  mark(i) {
    const card = (pad() ? this.fold.cards : this.cards).get(i)
    if (card) card.innerHTML = inTile(i)
    this.head()
  }
}

// ---- Dock, rail and the three pages ------------------------------------------------------------
const TABS = [['library', 'Library'], ['lists', 'Lists'], ['journal', 'Journal']]
const TAB = { z: 1, k: 150 }
const Chrome = {
  tab: 0, pages: [],
  make() {
    const one = (k, name, act, n) => '<button data-act="' + act + '" data-n="' + n + '" aria-label="' + name + '">' + icon(k) + '<span>' + name + '</span></button>'
    const tabs = TABS.map(([k, name], n) => one(k, pad() && !n ? 'Grimmory' : name, 'tab', n)), last = one('settings', 'Settings', 'later', '')
    const items = pad() ? tabs[0] + one('folder', 'Local', 'later', '') + one('plus', 'Add', 'later', '') + '<i></i><u></u>' + tabs[1] + tabs[2] + last : tabs.join('') + last
    this.bar = el(pad() ? '<nav class="rail">' + items + '</nav>' : '<nav class="dock"><div>' + items + '</div><button class="find" data-act="search" aria-label="Search">' + icon('search', 24) + '</button></nav>')
    this.down = new Spring(0, () => this.place(), { z: 1, k: 420 })
    this.gone = 0
    this.pages = [Library.make(), Lists.make(), Journal.make()]
    $('.pages').append(...this.pages)
    $('.root').append(this.bar)
    this.pages.forEach((p, n) => { p.hidden = n !== this.tab })
    this.mark()
  },
  mark() {
    $$('[data-act=tab]', this.bar).forEach((b, n) => n === this.tab ? b.setAttribute('aria-current', 'page') : b.removeAttribute('aria-current'))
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
    if (n === 2) Journal.seen()
    if (still) { a.hidden = true; return void fade(b, 0, 1) }
    b.classList.add('overY')
    this.slide = new Spring(0, t => {
      b.style.transform = 'translate' + axis + '(' + px((1 - t) * size * way) + ')'
      a.style.transform = 'translate' + axis + '(' + px(-t * size * .26 * way) + ')'
      a.style.setProperty('--dim', (unit(t) * .45).toFixed(3))
    }, TAB)
    this.slide.draw(0)
    this.slide.to(1, { done: () => {
      this.slide = null
      a.hidden = true
      b.classList.remove('overY')
      for (const p of [a, b]) { p.style.transform = ''; p.style.removeProperty('--dim') }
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
