// ---- Piles that slide over each other ------------------------------------------------------------
/**
 * Cards in a scrolling column. The browser holds each card at the top (sticky); here the ones below
 * sink back as the next cards come over them.
 */
function pile(roll, cards, step, full) {
  const draw = () => {
    const s = roll.scrollTop
    let y = null, depth = 0
    const at = cards.map((n, k) => { const p = Math.max(full[k] - s, k * step); return p })
    for (let k = cards.length - 1; k >= 0; k--) {
      const n = cards[k], next = at[k + 1]
      if (next !== undefined) depth += unit(1 - (next - at[k] - step) / (full[k + 1] - full[k] - step))
      const d = still ? 0 : Math.min(depth, 5)
      n.style.transform = d ? 'scale(' + (1 - .034 * d).toFixed(4) + ')' : ''
      n.style.setProperty('--dim', (still ? 0 : Math.min(.62, .2 * d)).toFixed(3))
      n.style.visibility = d > 4.6 ? 'hidden' : ''
      if (full[k] - s < roll.clientHeight * .82) n.classList.add('seenY')
    }
  }
  cards.forEach((n, k) => { n.style.top = px(k * step); n.style.zIndex = k })
  roll.addEventListener('scroll', draw, { passive: true })
  draw()
  return draw
}

// ---- Lists -------------------------------------------------------------------------------------
const LISTS = [
  { name: 'Across the meridian', place: 'Your lists', ids: [5, 1, 17, 3, 9, 20], note: 'An atlas of crossings, real and imagined.' }, { name: 'Want to read', place: 'Your lists', ids: [17, 15, 6, 26, 23] },
  { name: 'Stalled', place: 'Your lists', ids: [30, 23, 24, 8] }, { name: 'Lanterns', place: 'Your lists', ids: [15, 1, 16] },
  { name: 'Book club 2026', place: 'Grimmory', ids: [3, 5, 9, 1, 7, 12] }, { name: 'Short nights', place: 'Grimmory', ids: [16, 1, 15, 30] }, { name: 'Coastlines', place: 'Grimmory', ids: [4, 20, 3, 34, 13] },
  { name: 'Courier run', place: 'Kavita', ids: [25, 6, 26] }, { name: 'Space stories', place: 'Kavita', ids: [12, 25, 33] }
]
const listCard = (l, k) => '<button class="folder" data-act="list" data-n="' + LISTS.indexOf(l) + '" aria-label="' + l.name + ', ' + l.ids.length + ' books">' + field(l.ids[0]) + '<b>' + l.name + '</b><small>' + l.ids.length + ' books · ' + l.place + '</small><span class="fan">' + l.ids.slice(0, 3).map((i, n) => cover(i, '', 'style="--n:' + n + '"')).join('') + '</span></button>'

const Lists = {
  make() {
    const node = el('<div class="page lists"><header class="top"><h1>Lists</h1>' + round('plus', 'New list', 'newlist', 'strong') + '</header><div class="roll" tabindex="-1"></div></div>')
    const roll = $('.roll', node)
    if (pad()) {
      roll.innerHTML = ['Your lists', 'Grimmory', 'Kavita'].map(p => '<section><h3>' + p + '</h3><div class="folders">' + LISTS.filter(l => l.place === p).map(listCard).join('') + '</div></section>').join('')
    } else {
      roll.innerHTML = '<div class="folders">' + LISTS.map(listCard).join('') + '</div>'
      const cards = $$('.folder', roll)
      pile(roll, cards, 8, cards.map((_, k) => 6 + k * 112))
      glide(roll)
      hideDock(roll)
    }
    return node
  }
}

/** The folder comes out of the pile and becomes the page; its covers go to their places in the grid. */
const listSay = i => '<h1>' + B(i).title + '</h1><p>' + B(i).author + '</p>' + (B(i).percent ? line(percentOf(i), 'thick') + '<div class="facts"><b>' + percentOf(i) + '%</b><span>Page ' + pageOf(i) + ' of ' + B(i).pages + '</span></div>' : '<div class="facts"><b>Not started</b><span>' + B(i).pages + ' pages</span></div>') + resume(i)

class ListPage extends Layer {
  constructor(l, card) {
    super('full', el('<section class="layer listpage" role="dialog" aria-label="' + l.name + '"><div class="face win"></div><div class="fly"></div></section>'))
    this.l = l
    this.card = card
    this.face = $('.win', this.node)
    this.fly = $('.fly', this.node)
    const now = l.ids.find(i => READING.includes(i)), first = l.ids[0], pages = l.ids.reduce((n, i) => n + B(i).pages, 0)
    const common = {
      ids: null, tone: first, tell: () => pad() ? '<b>' + l.ids.length + '</b><small>books</small>' : '<b class="only">' + l.name + '</b>',
      say: () => '<h1>' + l.name + '</h1><p>' + (l.note || l.place) + '</p><div class="facts"><b>' + l.ids.length + ' books</b><span>' + pages.toLocaleString('en') + ' pages</span></div>' + (now ? '<button class="resume" data-act="read" data-id="' + now + '">' + cover(now) + '<span><small>Continue · page ' + pageOf(now) + '</small><b>' + B(now).title + '</b></span>' + icon('arrow', 20) + '</button>' : ''),
      tools: round('left', 'Back', 'back') + (pad() ? '<h1>' + l.name + '</h1>' : '') + '<span class="grow"></span>' + (pad() ? '' : round('more', 'More', 'more'))
    }
    this.fold = pad()
      ? new Split({ ...common, items: l.ids, ids: l.ids, cover: { x: 135, y: 112, w: 226, h: 339 }, small: { x: 68, y: 96, w: 60, h: 90 }, say: listSay, tell: i => '<b>' + l.ids.length + '</b><small>books</small>', head: '<h2>Books <small>' + l.ids.length + '</small></h2><div class="right">' + round('wide', 'List pane', 'pane') + pill + round('more', 'More', 'more') + '</div>' })
      : new Fold({ ...common, w: 390, h: 844, hero: now ? 344 : 258, front: '<header class="stick"><h2>Books <small>' + l.ids.length + '</small></h2>' + pill + '</header><div class="grid">' + l.ids.map(tile).join('') + '</div>' })
    this.face.append(this.fold.node)
  }
  ready() {
    const covers = $$('.fan .cov', this.card), tiles = $$(pad() ? '.reel .cov' : '.tile .cov', this.fold.node).slice(0, covers.length)
    this.from = box(this.card)
    this.title = $(pad() ? '.tools h1' : '.say h1', this.fold.node)
    const t0 = box($('b', this.card)), t1 = box(this.title)
    this.flyers = covers.map((c, k) => ({ a: box(c), b: box(tiles[k]), node: el(cover(this.l.ids[k], 'big')), tile: tiles[k] }))
    for (const f of this.flyers) { f.node.style.width = px(f.b.w); f.node.style.height = px(f.b.h); f.node.style.setProperty('--shade', f.tile.style.getPropertyValue('--shade') || 0); this.fly.prepend(f.node) }
    this.name = { node: el('<h1 class="named">' + this.l.name + '</h1>'), a: t0, b: t1 }
    this.fly.append(this.name.node)
    this.card.classList.add('gone')
  }
  going() {
    this.plain = this.fold.p > .2 || !this.card.isConnected
    this.from = box(this.card)
  }
  left() { this.card.classList.remove('gone') }
  paint(p) {
    const { fold, face, from } = this, { w, h } = screen(), flying = p !== 1
    const wait = 1 - ramp(p, .12, 1)
    if (pad()) { fold.reel.come = flying && !this.plain ? ramp(p, .4, .95) : 1; fold.out = wait; fold.draw() } else { fold.lift = wait * (h - fold.edge + 20); fold.draw() }
    if (!from) return
    const b = mixBox(from, { x: 0, y: 0, w, h }, p)
    const cut = air => 'inset(' + [b.y - air, w - b.x - b.w - air, h - b.y - b.h, b.x - air].map(px).join(' ') + ' round ' + px(mix(26, 46, unit(p * 2))) + ')'
    face.style.clipPath = flying ? cut(0) : ''
    // Covers may rise over the folder's upper edge, but never hang out below it.
    this.fly.style.clipPath = flying ? cut(60) : ''
    face.style.transform = this.behind || ''
    this.fly.style.visibility = flying ? '' : 'hidden'
    this.fly.style.opacity = this.plain ? ramp(1 - p, .5, .9) : 1
    fold.node.classList.toggle('waitsY', flying && !this.plain)
    fold.node.style.setProperty('--come', ramp(p, .45, .92).toFixed(3))
    this.flyers.forEach((f, k) => {
      f.tile.classList.toggle('gone', flying && !this.plain)
      const q = ramp(p, .02 + k * .05, .86 + k * .05), at = mixBox(f.a, f.b, q)
      at.y -= Math.sin(q * Math.PI) * (30 - k * 8)
      f.node.style.transform = move(at.x, at.y, at.w / f.b.w)
    })
    const n = this.name, q = ramp(p, 0, .85)
    n.node.style.transform = move(mix(n.a.x, n.b.x, q), mix(n.a.y, n.b.y, q), mix(pad() ? 20 / 24 : 22 / 32, 1, q))
  }
  source() {
    if (pad()) return foldSource(this.fold, i => Library.refresh(i))
    const n = $('.resume .cov', this.node)
    return { box: () => box(n), hide: yes => n.classList.toggle('gone', yes), away: o => { this.fold.out = o; this.fold.draw() }, back: i => Library.refresh(i), focus: () => $('.resume', this.node).focus({ preventScroll: true }) }
  }
}
