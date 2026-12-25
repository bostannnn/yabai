// ---- Library -----------------------------------------------------------------------------------
const ORDER = [...READING, ...books.map(b => b.id).filter(i => !READING.includes(i))]
const resume = i => '<button class="go" data-act="front" tabindex="-1">' + icon('book', 20) + '<span>' + (B(i).percent === 100 ? 'Read again' : B(i).percent ? 'Continue' : 'Start reading') + '</span>' + icon('arrow', 20) + '</button>'
const say = i => '<h1>' + B(i).title + '</h1><p>' + B(i).author + '</p>' + line(percentOf(i), 'thick') + '<div class="facts"><b>' + percentOf(i) + '%</b><span>Page ' + pageOf(i) + ' of ' + B(i).pages + '</span><span>' + (LEFT[i] || '') + ' left</span></div>' + (pad() ? resume(i) : '')
const tell = i => pad() ? '<b>' + percentOf(i) + '%</b>' + line(percentOf(i)) : '<b>' + B(i).title + '</b>' + line(percentOf(i))
const pill = '<div class="pill"><button data-act="filter">' + icon('filter', 17) + 'Filter</button><i></i><button data-act="sort">' + icon('sort', 17) + '<span class="sortname">Last read</span></button></div>'

const Library = {
  make() {
    const node = el('<div class="page library"></div>')
    const tools = '<button class="source" data-act="none">Grimmory ' + icon('chevron', 16, 2.4) + '</button>'
    if (pad()) {
      this.fold = new Split({
        ids: READING, cover: { x: 179, y: 112, w: 226, h: 339 }, small: { x: 113, y: 96, w: 60, h: 90 }, say, tell, items: ORDER, tools,
        head: '<h2>All titles <small>' + ORDER.length + '</small></h2><div class="right">' + round('wide', 'Reading pane', 'pane') + round('search', 'Search', 'none') + pill + round('more', 'More', 'more') + '</div>'
      })
    } else {
      this.fold = new Fold({
        w: 390, h: 844, hero: 494, ids: READING, cover: { x: 112, y: 112, w: 166, h: 249 }, small: { x: 20, y: 49, w: 34, h: 51 }, say, tell,
        tools: tools + '<span class="grow"></span>' + round('down', 'Downloads', 'none') + round('more', 'More', 'more'),
        front: '<header class="stick"><h2>All titles <small>' + ORDER.length + '</small></h2>' + pill + '</header><div class="grid">' + ORDER.map(tile).join('') + '</div>'
      })
      hideDock(this.fold.roll)
    }
    this.fold.drawn = (p, o) => Chrome.away(o)
    node.append(this.fold.node)
    node.addEventListener('keydown', e => {
      const way = { ArrowRight: 1, ArrowLeft: -1 }[e.key]
      if (way && e.target.closest('.reel,.back')) this.fold.reel.turn(way)
    })
    return node
  },
  show(i) { const k = READING.indexOf(i); if (k >= 0) this.fold.reel.show(i) },
  source() { return foldSource(this.fold, i => this.refresh(i)) },
  /** After reading, the line grows from the old place to the new one. */
  refresh(i) {
    const k = READING.indexOf(i)
    if (k < 0) return
    for (const part of ['words', 'mini']) {
      const n = this.fold.parts[part].children[k], was = $('.line i', n)?.style.width
      n.firstElementChild && (n.innerHTML = (part === 'words' ? say : tell)(i))
      const bar = $('.line i', n)
      if (still || !was || was === bar.style.width) continue
      bar.animate([{ width: was }, { width: bar.style.width }], { duration: 900, easing: 'cubic-bezier(.3,0,.2,1)' })
    }
    for (const t of $$('.tile[data-id="' + i + '"]', device())) { $('em', t).textContent = percentOf(i) + '%'; $('.line i', t).style.width = percentOf(i) + '%' }
  }
}

// ---- Dock, rail and the three pages ------------------------------------------------------------
const TABS = [['library', 'Library'], ['lists', 'Lists'], ['journal', 'Journal']]
const TAB = { z: 1, k: 150 }
const Chrome = {
  tab: 0, pages: [],
  make() {
    const one = (k, name, act, n) => '<button data-act="' + act + '" data-n="' + n + '" aria-label="' + name + '">' + icon(k) + '<span>' + name + '</span></button>'
    const tabs = TABS.map(([k, name], n) => one(k, pad() && !n ? 'Grimmory' : name, 'tab', n)), last = one('settings', 'Settings', 'none', '')
    const items = pad() ? tabs[0] + one('folder', 'Local', 'none', '') + one('plus', 'Add', 'none', '') + '<i></i><u></u>' + tabs[1] + tabs[2] + last : tabs.join('') + last
    this.bar = el(pad() ? '<nav class="rail">' + items + '</nav>' : '<nav class="dock"><div>' + items + '</div><button class="find" data-act="none" aria-label="Search">' + icon('search', 24) + '</button></nav>')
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
  /** The new page slides over the old one, from the side its button is on. */
  go(n) {
    if (n === this.tab) return void $('.roll', this.pages[n])?.scrollTo({ top: 0, behavior: still ? 'auto' : 'smooth' })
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
function hideDock(roll) {
  let last = 0
  roll.addEventListener('scroll', () => {
    const y = roll.scrollTop, d = y - last
    if (Math.abs(d) < 5) return
    last = y
    const goal = d > 0 && y > 60 ? 1 : 0
    if (Chrome.down.goal !== goal && !still) Chrome.down.to(goal)
  }, { passive: true })
}
