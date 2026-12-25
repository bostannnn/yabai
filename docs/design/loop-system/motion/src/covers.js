// ---- The cover becomes the book ----------------------------------------------------------------
// p runs from 0 (in its place) to 1 (open and filling the screen). REST is the closed book held in
// the middle, where it waits when the page is not ready yet.
const REST = .42
const OPEN = { z: .92, k: 190 }, SHUT = { z: .9, k: 230 }
const reader = n => n.state.key === 'reader' || n.state.key === 'opening'
let lastSelect = Promise.resolve(), quiet = 0, readingFrom = null

const selectLoop = selectBook
selectBook = function (...a) {
  const flying = !!Flight.now || on('landed') && readingFrom?.back
  if (flying) { quiet++; hush(true) }
  lastSelect = selectLoop(...a).finally(() => {
    if (flying) hush(--quiet > 0)
    dress()
  })
  return lastSelect
}

const openLoop = openReader
openReader = function (i, l) {
  if (!on('cover') || offline || Lab.slow) return openLoop(i, l)
  begin(i, { l })
}
const beginLoop = begin
begin = function (i, opts) {
  readingFrom = { i, pct: pct(i), page: page(i) }
  beginLoop(i, opts)
}

const Flight = {
  now: null, pulling: false,

  /** A reader page or its waiting screen has just been drawn. */
  follow(node, tap) {
    const i = node.state.i
    if (!moves('cover')) {
      node.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 210, easing: 'linear' })
      return
    }
    if (this.now && this.now.i === i && !this.now.closing) {
      if (node.state.key === 'reader') this.fill(node)
    } else {
      const sheetUnder = flows().filter(f => f !== node).reverse().find(f => f.matches('.scrimY') && $('.bookTop', f))
      const lift = tap?.cover?.id === i ? findCover(tap.cover) : null
      const node0 = lift || sheetUnder && $('.bookTop .jacket', sheetUnder)
      const spot = lift ? tap.cover : sheetUnder && panels.get(sheetUnder.state)?.from?.cover || homeOf({ id: i })
      const start = node0 || findCover(spot)
      this.make(i, start ? restBox(start) : null, spot)
      if (node.state.key === 'reader') this.fill(node)
      else this.wait()
      this.now.p.x = 0
      this.lifted = start
    }
    this.sync()
    this.now.draw()
    const ready = node.state.key === 'reader'
    this.now.p.to(ready ? 1 : REST, { spec: OPEN, done: ready ? () => this.arrive() : null })
  },
  make(i, from, spot) {
    this.now?.root.remove()
    const { w, h } = screenBox(), ch = form ? 430 : 336
    const root = el('<div class="flightY"><i class="veilY"></i><div class="blockY"><div class="leavesY"><i></i></div><div class="boardY"><span class="faceY book"><img alt=""></span><span class="backY"></span></div></div><div class="waitingY"><span>Finding your page…</span><div class="waitY"></div></div></div>')
    $('img', root).src = B(i).cover
    ghosts.append(root)
    this.now = {
      i, spot, root, from: from || { x: w / 2 - 40, y: h / 2 - 60, w: 80, h: 120 }, lost: !from, closing: false,
      centre: { x: w / 2 - ch / 3, y: h / 2 - ch / 2 - (form ? 10 : 34), w: ch / 1.5, h: ch },
      final: { x: 0, y: 0, w, h }, mode: 'leaf', p: null, draw: () => this.draw()
    }
    this.now.p = new Spring(0, () => this.draw())
    this.now.p.span = 2.5
  },
  wait() { this.now.root.classList.add('slowY') },
  /** Take a copy of the real page. It grows and shrinks with the book. */
  fill(node) {
    const f = this.now, { w, h } = screenBox(), leaf = $('.leaf', node)
    f.mode = leaf?.matches('.spreadY') && leaf.matches('.epubY') ? 'spread' : leaf?.matches('.fixedY') ? 'plate' : 'leaf'
    f.root.classList.remove('slowY')
    f.root.dataset.mode = f.mode
    f.root.style.cssText = node.style.cssText.replace(/opacity:[^;]*;?/, '')
    f.final = f.mode === 'spread' ? { x: w / 2, y: 0, w: w / 2, h } : { x: 0, y: 0, w, h }
    const copy = x => {
      const c = node.cloneNode(true)
      c.style.opacity = ''
      c.removeAttribute('id')
      $$('.readerBar,.folioY', c).forEach(b => b.remove())
      const fit = el('<div class="fitY"></div>')
      fit.style.cssText = 'width:' + w + 'px;height:' + h + 'px;--from:' + -x + 'px'
      fit.append(c)
      return fit
    }
    $$('.fitY', f.root).forEach(n => n.remove())
    $('.leavesY', f.root).prepend(copy(f.final.x))
    if (f.mode === 'spread') $('.backY', f.root).append(copy(0))
  },
  draw() {
    const f = this.now
    if (!f) return
    const p = f.p.x, turnIt = Lab.open === 'turn' && f.mode !== 'plate'
    const b = arc(f.from, f.centre, f.final, REST, p), q = unit((p - REST) / (1 - REST))
    const block = $('.blockY', f.root), board = $('.boardY', f.root)
    block.style.cssText = 'transform:translate(' + px(b.x) + ',' + px(b.y) + ');width:' + px(b.w) + ';height:' + px(b.h) + ';--cast:' + (ramp(p, 0, .3) * (1 - ramp(p, .8, 1))).toFixed(3) + ';--round:' + px(6 * (1 - ramp(p, .6, 1)))
    const angle = turnIt ? f.mode === 'spread' ? 180 * ramp(q, 0, 1) : 100 * ramp(q, 0, .86) : 0
    board.style.transform = angle ? 'rotateY(' + -angle.toFixed(2) + 'deg)' : ''
    board.style.opacity = turnIt ? (f.mode === 'spread' || angle < 90 ? 1 : 0) : 1 - ramp(q, .12, .62)
    f.root.style.setProperty('--zoom', (b.w / f.final.w).toFixed(4))
    f.root.style.setProperty('--shadeP', turnIt ? (.5 * (1 - ramp(q, 0, .9))).toFixed(3) : 0)
    f.root.style.setProperty('--veil', (PANEL_DIM * ramp(p, 0, .6)).toFixed(3))
    f.root.style.setProperty('--words', (ramp(p, REST * .8, REST) * (1 - ramp(p, REST, REST + .08))).toFixed(3))
    f.root.style.setProperty('--full', f.mode === 'plate' ? ramp(q, .1, .8) : 0)
    f.root.style.opacity = f.lost && f.closing ? unit(p * 2.4) : 1
    drawBack()
  },
  /** The page has filled the screen. Hand over to the real one; its bars come in quietly. */
  arrive() {
    const f = this.now
    this.now = null
    this.pulling = false
    f.root.remove()
    this.release()
    for (const n of flows().filter(reader)) {
      n.style.opacity = ''
      for (const b of $$('.readerBar', n)) b.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 160, easing: 'ease-out' })
    }
    drawBack()
  },
  sync() {
    if (this.now) for (const n of flows().filter(reader)) n.style.opacity = 0
    this.hold()
  },
  hold() {
    this.release()
    if (!this.now) return
    const c = this.lifted?.isConnected && !this.now.closing ? this.lifted : findCover(this.now.spot)
    c?.classList.add('awayY')
  },
  release() {
    $$('.book.awayY,.jacket.awayY', D2()).forEach(n => {
      if (![...panels.values(), ...leavers].some(p => p.away === n)) n.classList.remove('awayY')
    })
  },
  close(old, state) {
    const changed = state.changed || state.finished
    if (readingFrom) readingFrom.back = changed
    if (!moves('cover')) {
      ghosts.append(old.node)
      old.node.animate([{ opacity: 1 }, { opacity: 0 }], { duration: 150, easing: 'linear', fill: 'forwards' }).onfinish = () => old.node.remove()
      lastSelect.then(() => {
        if (changed) Landed.wait()
        landed(state, changed, 160)
      })
      return
    }
    if (!this.now) {
      const spot = homeOf({ id: state.i })
      this.make(state.i, null, spot)
      this.now.p.x = 1
      ghosts.append(old.node)
      this.fill(old.node)
      old.node.remove()
    }
    const f = this.now
    f.closing = true
    this.pulling = false
    this.lifted = null
    this.draw()
    lastSelect.then(() => {
      if (this.now !== f) return
      const drop = state.finished && dropReady(state.i)
      const place = drop || homeOf(changed ? { host: 'card', id: f.i } : f.spot || { id: f.i }), target = place && findCover(place)
      f.spot = place
      f.lost = !target
      if (target) f.from = restBox(target)
      if (drop) f.from = { ...f.from, y: f.from.y - DROP }
      this.hold()
      if (changed && !drop) Landed.wait()
      f.p.to(0, { spec: SHUT, done: () => {
        this.now = null
        f.root.remove()
        this.release()
        drawBack()
        landed(state, changed)
      } })
    })
  },
  canPull() { return moves('cover') && top()?.key === 'reader' && (!this.now || this.pulling) },
  pull(q) {
    if (!this.pulling) {
      const node = flows().findLast(reader)
      this.make(node.state.i, null, homeOf({ id: node.state.i }))
      this.fill(node)
      const t = this.now.spot && findCover(this.now.spot)
      if (t) { this.now.from = restBox(t); this.now.lost = false }
      this.pulling = true
      this.sync()
    }
    this.now.p.set(1 - .4 * q)
  },
  letGo() { this.now.p.to(1, { spec: OPEN, done: () => this.arrive() }) }
}

// ---- The card shows what you just read ---------------------------------------------------------
const Landed = {
  parts() {
    const c = select('.hero .feature')
    return c && current === readingFrom?.i ? { bar: $('.track i', c), pct: $('.stats b', c), page: $('.pageNo', c) } : null
  },
  show(t) {
    const n = this.parts(), a = readingFrom
    if (!n) return
    const now = mix(a.pct, pct(a.i), t), at = Math.round(mix(a.page, page(a.i), t))
    n.bar.style.width = now + '%'
    n.pct.textContent = Math.round(now) + '%'
    n.page.textContent = 'Page ' + at + ' of ' + B(a.i).pages
  },
  wait() { if (moves('landed') && readingFrom && pct(readingFrom.i) > readingFrom.pct) this.show(0) },
  run() {
    if (!moves('landed') || !readingFrom || pct(readingFrom.i) <= readingFrom.pct) return
    this.show(0)
    new Spring(0, t => this.show(t), { z: 1, k: 130 }).to(1, { done: () => { readingFrom = null } })
  }
}
function landed(state, changed, wait = 0) {
  if (state.finished) dropFinished(state.i, wait)
  else if (changed) after(wait, () => Landed.run())
}

// ---- Covers stand on something, and light their page -------------------------------------------
/** Where a node sits in its sheet, whatever the sheet is doing right now. */
function spotIn(node, host) {
  let x = 0, y = 0
  for (let n = node; n && n !== host; n = n.offsetParent) { x += n.offsetLeft; y += n.offsetTop }
  return { x, y }
}
function dress() {
  const d = D2()
  d.classList.toggle('ledgesY', on('ledge'))
  d.classList.toggle('stillY', Lab.reduce)
  d.classList.toggle('litY', on('light'))
  if (on('ledge')) for (const host of $$('.grid,.shelf', d)) shelve(host)
  for (const f of flows()) {
    const s = $('.paperFlow', f), kind = f.state?.key
    $('.lampY', f)?.remove()
    if (!on('light') || kind !== 'detail' && kind !== 'list') continue
    const from = kind === 'detail' ? $('.bookTop .jacket', f) : $('.listHero .mosaic', f)
    if (!from) continue
    const ids = kind === 'detail' ? [f.state.i] : f.state.l.ids.slice(0, 4)
    const tones = ids.map(i => cache.get(i)?.source).filter(Boolean)
    if (!tones.length) continue
    const lamp = el('<i class="lampY"></i>'), at = spotIn(from, s), pad = kind === 'list' ? { x: 120, y: 60 } : { x: 0, y: 0 }
    lamp.style.cssText = '--lamp:' + tones[0] + ';--lamp2:' + (tones[1] || tones[0]) + ';--lx:' + px(at.x + from.offsetWidth / 2 + pad.x) + ';--ly:' + px(at.y + from.offsetHeight * .46 + pad.y) + ';--ls:' + px(from.offsetHeight * 3.1)
    s.prepend(lamp)
    const roll = $('.roll', f), fade = () => lamp.style.opacity = 1 - unit(roll.scrollTop / 260)
    roll?.addEventListener('scroll', fade, { passive: true })
    if (roll) fade()
  }
  Flight.hold()
  Over.layout()
}
/** One board per row of books, from edge to edge, also where the row is not full. */
function shelve(host) {
  const books = $$('.tile>.book', host).filter(b => b.offsetWidth)
  if (!books.length) return
  const tiles = books.map(b => b.parentNode), out = !form ? 20 : host.matches('.shelf') ? 0 : 12
  const base = tiles[0].offsetParent === host ? 0 : host.offsetLeft
  const right = Math.max(base + host.clientWidth - parseFloat(getComputedStyle(host).paddingRight), ...tiles.map(t => t.offsetLeft + t.offsetWidth))
  let row = null
  tiles.forEach((t, k) => {
    const b = books[k], starts = t.offsetTop !== row
    let board = $('.ledgeY', b)
    row = t.offsetTop
    const read = pct(coverId(b) || 1)
    if (!$('.readY', b) && read < 100) b.append(el('<i class="readY" style="--read:' + read / 100 + '"></i>'))
    if (!starts) { board?.remove(); return }
    if (!board) b.prepend(board = el('<i class="ledgeY"></i>'))
    board.style.left = px(-out)
    board.style.width = px(right - t.offsetLeft - b.offsetLeft + out * 2)
  })
}
/** Loop redraws the shelf by itself when you switch between In progress and Finished. */
const keepShelves = () => {
  const see = new MutationObserver(list => { if (on('ledge')) for (const host of new Set(list.map(m => m.target))) shelve(host) })
  for (const q of ['.grid', '.shelf']) see.observe(select(q), { childList: true })
}
const catalogLoop = catalogFull
catalogFull = function () {
  catalogLoop()
  dress()
}

/** Pressing a cover tips it back against the wall, away from the finger. */
function pressing(d) {
  d.addEventListener('pointerdown', e => {
    const b = e.target.closest('.grid .tile,.shelf .tile')
    const c = b && $('.book', b)
    if (!c || !moves('ledge')) return
    const r = c.getBoundingClientRect()
    c.style.setProperty('--tx', (unit((e.clientX - r.x) / r.width) * 2 - 1).toFixed(2))
    const s = c.press ??= new Spring(0, x => c.style.setProperty('--press', x.toFixed(3)), FAST)
    s.to(1, { spec: FAST })
    const up = () => {
      s.to(0, { spec: FAST })
      for (const n of ['pointerup', 'pointercancel', 'pointerleave']) d.removeEventListener(n, up)
    }
    for (const n of ['pointerup', 'pointercancel', 'pointerleave']) d.addEventListener(n, up)
  })
}
