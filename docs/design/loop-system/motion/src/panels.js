// ---- Sheets and pages --------------------------------------------------------------------------
// Loop rebuilds its sheets on every change. A Panel outlives the nodes: it knows how far the sheet
// has come, where it came from, and keeps drawing the old node while the sheet leaves.
const panels = new Map()
const isModal = n => n.matches('.scrimY')

class Panel {
  constructor(node, from) {
    this.state = node.state
    this.modal = isModal(node)
    this.p = new Spring(0, () => this.draw())
    this.lean = new Spring(0, () => this.draw())
    this.pull = new Spring(0, () => this.draw())
    this.pull.span = 400
    this.from = from
    this.kind = this.pickKind(node, from)
    this.bind(node)
  }
  pickKind(node, from) {
    if (node.matches('.immersive')) return 'none'
    if (!this.modal) return node.dataset.view === 'list' && from?.pile && moves('fan') ? 'fan' : 'page'
    if (Lab.reduce) return 'fade'
    const detail = node.dataset.view === 'detail'
    // The phone apps already zoom from the cover today.
    if (detail && from?.cover) return moves('cover') || form === 0 ? 'zoom' : 'aside'
    if (moves('panels') && from && !node.matches('.dialog')) return 'button'
    if (node.matches('.dialog')) return 'fade'
    return form === 0 ? 'rise' : 'aside'
  }
  bind(node) {
    this.node = node
    this.sheet = $('.paperFlow', node) || node
    if (this.kind === 'none') return
    this.measure()
    if (this.kind === 'zoom' || this.kind === 'button') {
      this.cast = el('<i class="castY"></i>')
      node.prepend(this.cast)
    }
    if (this.modal) {
      node.style.backdropFilter = 'none'
      if (!this.leaving) this.dragging()
    }
    if (this.kind === 'fan') this.deal = new Deal(node, this.from.pile.box)
    if (this.p.goal === 1 && this.p.x === 1 && !this.lean.x) this.rest()
    else this.draw()
  }
  measure() {
    const n = this.sheet, was = n.style.cssText
    n.style.transform = n.style.clipPath = n.style.opacity = 'none'
    n.style.opacity = ''
    this.at = restBox(n)
    const jacket = this.kind === 'zoom' && $('.bookTop .jacket', n)
    this.jacket = jacket ? restBox(jacket) : null
    n.style.cssText = was
  }
  presence() { return unit(this.p.x) * (1 - unit(this.pull.x / this.at.h) * .7) }
  enter() {
    const spec = this.kind === 'aside' || this.kind === 'fade' ? EFFECTS : this.kind === 'rise' ? { z: 1, k: 420 } : this.kind === 'fan' ? FAN : SPATIAL
    this.p.to(1, { spec, done: () => this.rest() })
  }
  leave(node, scroll) {
    this.leaving = true
    // CSS that depends on neighbours stops matching once the node moves, so freeze it first.
    node.style.padding = node.dataset.pad || ''
    ;(this.modal ? ghosts : underlay).append(node)
    node.inert = true
    const roll = $('.roll', node)
    if (roll) roll.scrollTop = scroll || 0
    this.node = node
    this.sheet = $('.paperFlow', node) || node
    this.measure()
    if (this.kind === 'zoom') {
      const place = homeOf(this.from.cover), target = place && findCover(place)
      if (target) this.from = { ...this.from, cover: { ...place, box: restBox(target) } }
      if (!target || !this.jacket || this.jacket.y + this.jacket.h < this.at.y + 60) this.kind = form === 0 ? 'rise' : 'aside'
    } else if (this.kind === 'button') {
      const b = findButton(this.from.button)
      if (b) this.from = { ...this.from, box: restBox(b) }
      else this.kind = form === 0 ? 'rise' : 'aside'
    } else if (this.kind === 'fan') {
      const pile = $$('.mosaic', flowOf(this.from.pile.host) || document.createElement('i'))[this.from.pile.index]
      if (pile && !(scroll > 40)) this.deal = new Deal(node, restBox(pile))
      else this.kind = 'page'
    }
    this.hold()
    const spec = this.kind === 'aside' || this.kind === 'fade' || this.kind === 'page' ? EFFECTS : this.kind === 'rise' ? { z: 1, k: 420 } : this.kind === 'fan' ? FAN : SPATIAL
    if (this.pull.x) this.pull.to(0, { spec: SPATIAL })
    this.p.to(0, { spec, done: () => this.gone() })
  }
  /** The thing it came from is away while the panel is out. */
  hold() {
    this.release()
    if (this.kind === 'zoom' && moves('cover')) this.away = findCover(this.from.cover)
    if (this.kind === 'button') this.away = findButton(this.from.button)
    if (this.kind === 'fan') this.away = $$('.mosaic', flowOf(this.from.pile.host) || document.createElement('i'))[this.from.pile.index]
    this.away?.classList.add('awayY')
  }
  release() {
    this.away?.classList.remove('awayY')
    this.away = null
  }
  gone() {
    this.release()
    this.node.remove()
    if (panels.get(this.state) === this) panels.delete(this.state)
    leavers.delete(this)
    if (this.kind === 'fan') showUnder(null)
    drawBack()
  }
  rest() {
    if (this.leaving) return
    this.cast?.remove()
    this.node.classList.remove('comingY')
    if (this.kind === 'fan') {
      this.deal?.clear()
      showUnder(null)
    }
    this.draw()
  }
  draw() {
    const p = this.p.x, n = this.node, s = this.sheet, k = this.kind
    if (this.modal) {
      const nested = this.nested()
      n.style.background = 'rgb(0 0 0/' + (nested ? 0 : PANEL_DIM * this.presence()).toFixed(3) + ')'
    }
    const settled = p === 1 && !this.pull.x
    n.classList.toggle('comingY', !settled)
    if (k === 'zoom') this.drawZoom(p)
    else if (k === 'button') this.drawButton(p)
    else if (k === 'rise') s.style.transform = settled ? '' : 'translateY(' + px((1 - p) * this.at.h + this.pull.x) + ')'
    else if (k === 'aside') {
      s.style.opacity = unit(p)
      s.style.transform = settled ? '' : 'translateX(' + px((1 - p) * 12 + this.pull.x) + ')'
    } else if (k === 'fade') s.style.opacity = unit(p)
    else if (k === 'page') {
      n.style.opacity = unit(p)
      s.style.transform = settled || Lab.reduce ? '' : 'translate' + (form ? 'X' : 'Y') + '(' + px((1 - p) * 12) + ')'
    } else if (k === 'fan') this.deal?.draw(p)
    this.drawLean(settled)
    if (this.modal) drawBack()
  }
  nested() { return trail.length ? trail.slice(0, trail.indexOf(this.state) < 0 ? trail.length : trail.indexOf(this.state)).some(s => flowOf(s)?.matches('.scrimY')) : false }
  /** A sheet under another sheet steps back too, and only its own surface gets darker. */
  drawLean(settled) {
    const q = this.lean.x, s = this.sheet
    if (!this.modal) return
    s.style.setProperty('--shade', (PANEL_DIM * unit(q)).toFixed(3))
    if (!settled || !moves('panels')) return
    if (!q) s.style.transform = ''
    else s.style.transform = form === 0
      ? 'translateY(' + px(-15 * q) + ') scale(' + (1 - .055 * q).toFixed(4) + ')'
      : 'translateX(' + px(-34 * q) + ') scale(' + (1 - .04 * q).toFixed(4) + ')'
  }
  window(w, scale, tx, ty, round) {
    const s = this.sheet, a = this.at
    s.style.transformOrigin = '0 0'
    s.style.transform = 'translate(' + px(tx) + ',' + px(ty) + ') scale(' + scale.toFixed(4) + ')'
    const l = (w.x - a.x - tx) / scale, t = (w.y - a.y - ty) / scale
    s.style.clipPath = 'inset(' + [t, a.w - l - w.w / scale, a.h - t - w.h / scale, l].map(v => px(v)).join(' ') + ' round ' + px(round / scale) + ')'
    const c = this.cast
    if (c) {
      c.style.cssText = 'transform:translate(' + px(w.x) + ',' + px(w.y) + ');width:' + px(w.w) + ';height:' + px(w.h) + ';border-radius:' + px(round) + ';opacity:' + unit(this.p.x * 1.5).toFixed(3)
    }
  }
  open() {
    const s = this.sheet
    s.style.transform = s.style.clipPath = s.style.transformOrigin = ''
    s.style.removeProperty('--in')
    if (this.cast?.isConnected) this.cast.remove()
  }
  /** The cover leads. The page around it opens as a window that grows from the cover's edges. */
  drawZoom(p) {
    if (p === 1 && !this.pull.x) return this.open()
    if (this.cast && !this.cast.isConnected) this.node.prepend(this.cast)
    const a = this.at, o = this.from.cover.box, j = this.jacket || a
    const w = mixBox(o, a, p), scale = mix(o.w / j.w, 1, p), c = mid(mixBox(o, j, p)), jc = mid(j)
    const drop = this.pull.x, small = 1 - .1 * unit(drop / a.h)
    w.y += drop
    const s = scale * small
    const tx = c.x - (jc.x - a.x) * s - a.x, ty = c.y + drop - (jc.y - a.y) * s - a.y
    const round = mix(6, form ? 29 : 34, unit(p * 1.4))
    this.sheet.style.setProperty('--in', ramp(p, .35, .9).toFixed(3))
    this.window(w, s, tx, ty, round)
  }
  /** The button becomes the panel: same surface, wider and wider. */
  drawButton(p) {
    if (p === 1 && !this.pull.x) return this.open()
    if (this.cast && !this.cast.isConnected) this.node.prepend(this.cast)
    const a = this.at, o = this.from.box, w = mixBox(o, a, p), drop = this.pull.x
    w.y += drop
    const s = mix(.9, 1, unit(p)), tx = w.x + w.w / 2 - a.w * s / 2 - a.x, ty = w.y - a.y
    const round = mix(Math.min(this.from.round, o.h / 2), form ? 29 : 34, unit(p * 1.3))
    this.sheet.style.setProperty('--in', (this.swap ? ramp(p, .5, .95) : ramp(p, .3, .85)).toFixed(3))
    this.window(w, s, tx, ty, round)
  }
  /** Pull the sheet down by its top, or by its content once that is at the start. */
  dragging() {
    const s = this.sheet
    if (!ownPull()) return
    s.addEventListener('pointerdown', e => {
      const start = toDevice(e), roll = $('.roll', s), head = start.y < this.at.y + 72
      if (e.target.closest('input,textarea,select') || !head && (e.pointerType === 'mouse' || roll?.scrollTop > 0)) return
      let live = false, last = start.y, speed = 0, time = e.timeStamp
      const go = m => {
        const at = toDevice(m), dy = at.y - start.y
        if (!live && dy < 7) return
        if (!live) {
          live = true
          s.setPointerCapture(m.pointerId)
        }
        speed = mix(speed, (at.y - last) / Math.max(1, m.timeStamp - time) * 1000, .5)
        last = at.y
        time = m.timeStamp
        this.pull.set(Math.max(0, dy - 7))
      }
      const stop = () => {
        s.removeEventListener('pointermove', go)
        s.removeEventListener('pointerup', stop)
        s.removeEventListener('pointercancel', stop)
        if (!live) return
        swallowClick()
        if (this.pull.x > this.at.h * .22 || speed > 650) {
          this.pull.v = speed
          leaveTop()
        } else this.pull.to(0, { v: speed, spec: SPATIAL })
      }
      s.addEventListener('pointermove', go)
      s.addEventListener('pointerup', stop)
      s.addEventListener('pointercancel', stop)
    })
  }
}

/** Loop's own pull on the sheet's head stays for Today and Reduce Motion. */
const ownPull = () => form === 0 && !Lab.today && !Lab.reduce
let swallow = 0
const swallowClick = () => { swallow = performance.now() }
const leavers = new Set()
function leaveTop() {
  if (top()?.key === 'reader') exitReader()
  else if (top()?.key === 'detail') detailClose()
  else pop()
}
/** The page under a list is normally removed by Loop's CSS. The fan needs to see it. */
function showUnder(node) {
  $$('.underY', D2()).forEach(n => n !== node && (n.classList.remove('underY'), n.style.removeProperty('display')))
  if (!node) return
  node.classList.add('underY')
  node.style.setProperty('display', 'flex', 'important')
}

const paintLoop = paint
paint = function () {
  if (!select('#flows') || !ghosts) return paintLoop()
  const before = flows().map(node => ({ node, state: node.state, y: $('.roll', node)?.scrollTop }))
  for (const b of before) {
    const c = getComputedStyle(b.node)
    b.node.dataset.pad = c.padding
  }
  const kept = hush(true)
  paintLoop()
  hush(kept)
  reconcile(before, flows())
}

function reconcile(before, nodes) {
  const now = new Set(nodes.map(n => n.state)), was = new Map(before.map(b => [b.state, b]))
  const out = before.filter(b => !now.has(b.state)), into = nodes.filter(n => !was.has(n.state))
  const reading = s => s.key === 'reader' || s.key === 'opening'
  const readerGone = out.filter(b => reading(b.state)), readerNew = into.filter(n => reading(n.state))
  const throughReader = readerGone.length && !nodes.some(n => reading(n.state))

  for (const n of nodes) if (was.has(n.state)) panels.get(n.state)?.bind(n)
  for (const b of out) {
    const p = panels.get(b.state)
    panels.delete(b.state)
    if (!p || p.kind === 'none') continue
    // Closing the reader also closes what was open under it. Nobody saw that, so it just goes.
    if (throughReader && !b.state.overReader && before.indexOf(b) < before.findIndex(x => reading(x.state))) { p.release(); continue }
    p.replaced = out.length === 1 && into.length === 1 && p.modal && isModal(into[0])
    leavers.add(p)
    if (p.replaced && moves('panels')) handOver(p, b, into[0])
    else p.leave(b.node, b.y)
  }
  for (const n of into) {
    if (panels.has(n.state)) continue
    const tap = freshTap(), same = [...leavers].find(l => l.leaving && l.state.key === n.state.key && l.state.i === n.state.i && l.kind !== 'page')
    const p = new Panel(n, tap)
    panels.set(n.state, p)
    if (p.kind === 'none') continue
    if (same) {
      // Tapped again before it was back: go on from where it is.
      p.p.x = same.p.x
      p.p.v = same.p.v
      same.gone()
    }
    if (p.kind === 'fan') showUnder(flowOf(p.from.pile.host))
    p.hold()
    p.draw()
    p.enter()
  }
  lean()
  if (readerNew.length) Flight.follow(readerNew[0], freshTap())
  else if (readerGone.length && !nodes.some(n => reading(n.state))) Flight.close(readerGone.at(-1), readerGone.at(-1).state)
  else Flight.sync()
  dress()
  restoreFocus(out)
}
/** One panel turns into the next: the new one grows out of the old one's edges. */
function handOver(p, b, next) {
  const q = new Panel(next, p.from && { ...p.from })
  if (q.kind !== 'button') return p.leave(b.node, b.y)
  panels.set(next.state, q)
  const home = p.from.box
  q.from = { ...q.from, box: p.at, round: form ? 29 : 34 }
  q.p.x = 0
  q.swap = true
  p.kind = 'fade'
  p.sheet.style.transform = p.sheet.style.clipPath = ''
  p.leave(b.node, b.y)
  p.p.spec = { z: 1, k: 3600 }
  const dim = q.presence.bind(q)
  q.presence = () => 1
  q.hold()
  q.draw()
  q.p.to(1, { spec: SPATIAL, done: () => { q.from = { ...q.from, box: home, round: p.from.round }; q.presence = dim; q.swap = false; q.rest() } })
}
function lean() {
  const modals = trail.map(s => panels.get(s)).filter(p => p?.modal)
  modals.forEach((p, i) => {
    const goal = i < modals.length - 1 ? 1 : 0
    if (p.lean.goal !== goal) p.lean.to(goal, { spec: SPATIAL })
  })
}
/** Loop drops the focus when a sheet closes. Give it back to the button that opened the sheet. */
function restoreFocus(out) {
  const a = document.activeElement
  if (!out.length || a && a !== document.body && a.isConnected) return
  const from = [...leavers].at(-1)?.from
  findButton(from?.button)?.focus({ preventScroll: true })
}

// ---- Back gesture ------------------------------------------------------------------------------
// From the left edge, as Android's predictive Back: the page follows the finger before it leaves.
function edgeBack(d) {
  d.addEventListener('pointerdown', e => {
    const start = toDevice(e)
    if (start.x > 26 || !trail.length || Lab.today || Lab.reduce) return
    let live = false, last = start.x, speed = 0, time = e.timeStamp
    const target = () => Flight.canPull() ? Flight : panels.get(top())
    const go = m => {
      const at = toDevice(m), dx = at.x - start.x
      if (!live && (dx < 8 || !target()?.p && !Flight.canPull())) return
      if (!live) {
        live = true
        d.setPointerCapture(m.pointerId)
      }
      speed = mix(speed, (at.x - last) / Math.max(1, m.timeStamp - time) * 1000, .5)
      last = at.x
      time = m.timeStamp
      const q = unit((dx - 8) / 260)
      if (Flight.canPull()) Flight.pull(q)
      else panels.get(top())?.p.set(1 - .3 * q)
    }
    const stop = () => {
      d.removeEventListener('pointermove', go)
      d.removeEventListener('pointerup', stop)
      d.removeEventListener('pointercancel', stop)
      if (!live) return
      swallowClick()
      if (last - start.x > 110 || speed > 600) leaveTop()
      else if (Flight.pulling) Flight.letGo()
      else {
        const p = panels.get(top())
        p?.p.to(1, { spec: SPATIAL, done: () => p.rest() })
      }
    }
    d.addEventListener('pointermove', go)
    d.addEventListener('pointerup', stop)
    d.addEventListener('pointercancel', stop)
  })
}
