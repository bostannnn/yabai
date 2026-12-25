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

// ---- Lists -------------------------------------------------------------------------------------
const count = n => n === 1 ? '1 book' : n + ' books'
const listCard = l => '<button class="folder" data-act="list" data-n="' + LISTS.indexOf(l) + '" aria-label="' + l.name + ', ' + count(l.ids.length) + '">' + (l.ids.length ? field(l.ids[0]) : '<i class="art blank"></i>') + '<b>' + l.name + '</b><small>' + (l.ids.length ? count(l.ids.length) : 'Empty') + ' · ' + l.place + '</small><span class="fan">' + l.ids.slice(0, 3).map((i, n) => cover(i, '', 'style="--n:' + n + '"')).join('') + '</span></button>'

const Lists = {
  make() {
    this.node = el('<div class="page lists"><header class="top"><h1>Lists</h1>' + round('plus', 'New list', 'newlist', 'strong') + '</header><div class="roll" tabindex="-1"></div></div>')
    this.roller = new Roll($('.roll', this.node))
    if (!pad()) hideDock(this.roller)
    this.base = this.roller.follow.length
    this.fill()
    return this.node
  },
  fill() {
    const roll = this.roller.node
    this.roller.follow.length = this.base
    if (pad()) {
      roll.innerHTML = ['Your lists', 'Grimmory', 'Kavita'].map(p => '<section><h3>' + p + '</h3><div class="folders">' + LISTS.filter(l => l.place === p).map(listCard).join('') + '</div></section>').join('')
      return
    }
    roll.innerHTML = '<div class="folders">' + LISTS.map(listCard).join('') + '</div>'
    const cards = $$('.folder', roll)
    pile(this.roller, cards, 8, cards.map((_, k) => k * 112))
  }
}

// ---- A page with one list ----------------------------------------------------------------------
const listSay = i => '<h1>' + B(i).title + '</h1><p>' + B(i).author + '</p>' + (B(i).percent ? line(percentOf(i), 'thick') + '<div class="facts"><b>' + percentOf(i) + '%</b><span>Page ' + pageOf(i) + ' of ' + B(i).pages + '</span></div>' : '<div class="facts"><b>Not started</b><span>' + B(i).pages + ' pages</span></div>') + resume(i)

/** A folder comes out of the drawer and becomes the page. */
const fromFolder = card => ({
  box: () => box(card), covers: () => $$('.fan .cov', card), title: $('b', card), size: pad() ? 20 / 24 : 22 / 32,
  hide: yes => card.classList.toggle('gone', yes), here: () => card.isConnected
})
/** The pile at the back of the Library spreads out: its sheet leaves, a new one brings the grid. */
const fromPile = k => {
  const { fold } = Library, ids = String(SHELVES[k].ids())
  return {
    box: () => ({ x: 0, y: 0, w: screen().w, h: fold.edge }), covers: () => fold.reel.nodes.filter(n => n.style.visibility !== 'hidden').sort((a, b) => b.style.zIndex - a.style.zIndex), title: $('.seg [data-n="' + k + '"] b', fold.node), size: 13.5 / 32,
    hide: yes => { for (const n of fold.reel?.nodes || []) n.classList.toggle('gone', yes) }, here: () => String(SHELVES[k].ids()) === ids,
    /** Everything above the sheet that is leaving belongs to the new page. */
    window(p) {
      const o = ramp(p, 0, .6)
      fold.out = o
      fold.draw()
      return { x: 0, y: 0, w: screen().w, h: Math.min(screen().h, fold.edge + (screen().h - fold.edge + 40) * o) }
    }
  }
}

/** The covers of the pile go to their own places in the grid; on the tablet they become the new pile. */
class ListPage extends Layer {
  constructor(l, origin) {
    super(origin.window ? 'spread' : 'full', el('<section class="layer listpage" role="dialog" aria-label="' + l.name + '"><div class="face win"></div><div class="fly"></div></section>'))
    this.l = l
    this.origin = origin
    this.face = $('.win', this.node)
    this.fly = $('.fly', this.node)
    this.shown = new Shown(l.sort || 'List order', () => [...l.ids], () => this.deal())
    const tools = round('left', 'Back', 'back') + (pad() ? '<h1>' + l.name + '</h1>' : '') + '<span class="grow"></span>', head = '<h2>Books <small>' + l.ids.length + '</small></h2>', sort = pill(this.shown.sort, false)
    if (pad()) {
      this.fold = new Split({
        shelves: [{ ids: () => l.ids, say: listSay, tell: () => '<b>' + l.ids.length + '</b><small>books</small>' }], items: l.ids, tools, cover: { x: 130, y: 112, w: 236, h: 354 }, small: { x: 68, y: 96, w: 60, h: 90 },
        head: head + '<div class="right">' + round('wide', 'List pane', 'pane') + sort + '</div>'
      })
    } else {
      this.cards = new Map(l.ids.map(i => [i, el(tile(i))]))
      this.fold = new Fold({
        w: 390, h: 844, hero: this.next() ? 344 : 258, tools, shelves: [{ ids: () => [], tone: l.ids[0], say: () => this.say(), tell: () => '<b class="only">' + l.name + '</b>' }],
        front: '<header class="stick">' + head + sort + '</header><div class="grid"></div>'
      })
      $('.grid', this.fold.node).append(...this.cards.values())
    }
    this.face.append(this.fold.node)
  }
  /** The book of this list that is being read. A shelf of the Library doesn't need the shortcut. */
  next() { return this.l.shelf ? 0 : this.l.ids.find(i => State.reading.includes(i)) }
  say() {
    const { l } = this, now = this.next()
    return '<h1>' + l.name + '</h1><p>' + (l.note || l.place) + '</p><div class="facts"><b>' + count(l.ids.length) + '</b><span>' + l.ids.reduce((n, i) => n + B(i).pages, 0).toLocaleString('en') + ' pages</span></div>'
      + (now ? '<button class="resume" data-act="read" data-id="' + now + '">' + cover(now) + '<span><small>Continue · page ' + pageOf(now) + '</small><b>' + B(now).title + '</b></span>' + icon('arrow', 20) + '</button>' : '')
  }
  deal() {
    const ids = this.shown.ids(), { fold } = this
    $('.sortname', this.node).textContent = this.shown.sort
    dealt(fold.roll, [...(pad() ? fold.cards : this.cards).values()], () => {
      if (!pad()) return $('.grid', this.node).replaceChildren(...ids.map(i => this.cards.get(i)))
      fold.lay(ids)
      fold.deep = false
      fold.roller.y = 0
      fold.draw()
    })
  }
  mark(i) {
    const card = (pad() ? this.fold.cards : this.cards).get(i), at = this.l.ids.indexOf(i)
    if (card) card.innerHTML = inTile(i)
    if (pad() && at >= 0) this.fold.parts.words.children[0].children[at].innerHTML = listSay(i)
    if (!pad() && this.next() && $('.resume', this.node)) $('.say', this.fold.node).innerHTML = this.say()
  }
  ready() {
    const { origin, fold, l } = this, title = $(pad() ? '.tools h1' : '.say h1', fold.node)
    this.from = origin.box()
    this.flyers = origin.covers().map(c => {
      const target = $((pad() ? '.reel' : '.grid') + ' .cov[data-book="' + c.dataset.book + '"]', fold.node), node = el(cover(+c.dataset.book, 'big'))
      return { a: box(c), b: box(target), node, tile: target, from: c.style.getPropertyValue('--shade') || 0, to: target.style.getPropertyValue('--shade') || 0 }
    })
    for (const f of this.flyers) { f.node.style.width = px(f.b.w); f.node.style.height = px(f.b.h); this.fly.prepend(f.node) }
    this.name = { node: el('<h1 class="named">' + l.name + '</h1>'), a: box(origin.title), b: box(title) }
    this.fly.append(this.name.node)
    origin.hide(true)
  }
  going() {
    this.plain = this.fold.p > .2 || !this.origin.here()
    atRest(this, () => { this.from = this.origin.box() })
    this.origin.hide(true)
  }
  left() { this.origin.hide(false) }
  paint(p) {
    const { fold, face, from, origin } = this, { w, h } = screen(), flying = p !== 1, wide = !!origin.window
    const wait = 1 - ramp(p, wide ? .26 : .12, 1)
    if (pad()) { if (fold.reel) fold.reel.come = flying && !this.plain ? ramp(p, .4, .95) : 1; fold.out = wait } else fold.lift = wait * (h - fold.edge + 20)
    fold.draw()
    if (!from) return
    const b = wide ? origin.window(p) : mixBox(from, { x: 0, y: 0, w, h }, p)
    const cut = air => 'inset(' + [b.y - air, w - b.x - b.w - air, h - b.y - b.h, b.x - air].map(px).join(' ') + (wide ? '' : ' round ' + px(mix(26, 46, unit(p * 2)))) + ')'
    face.style.clipPath = flying ? cut(0) : ''
    face.style.opacity = wide ? ramp(p, 0, .16) : 1
    // Covers may rise over the folder's upper edge, but never hang out below it.
    this.fly.style.clipPath = flying && !wide ? cut(60) : ''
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
    n.node.style.transform = move(mix(n.a.x, n.b.x, q), mix(n.a.y, n.b.y, q), mix(origin.size, 1, q))
    if (wide) { n.node.style.opacity = ramp(p, .02, .12); origin.title.style.opacity = 1 - ramp(p, .02, .12) }
  }
  source() {
    if (pad()) return foldSource(this.fold, changed)
    const n = $('.resume .cov', this.node)
    return { box: () => box($('.resume .cov', this.node)), hide: yes => $('.resume .cov', this.node)?.classList.toggle('gone', yes), away: o => { this.fold.out = o; this.fold.draw() }, back: changed, focus: () => $('.resume', this.node)?.focus({ preventScroll: true }) }
  }
}
