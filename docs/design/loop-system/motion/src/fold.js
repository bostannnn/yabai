// ---- The covers at the back --------------------------------------------------------------------
const SWIPE = { z: .86, k: 170 }, FOLD = { z: 1, k: 190 }
const wrap = (d, n) => ((d + n / 2) % n + n) % n - n / 2

/**
 * The books you are reading, as covers that lie on each other. A swipe slides the front one out
 * to the side; once it is clear of its neighbour it tucks in behind it.
 */
class Reel {
  constructor(host, ids, at, mini, changed) {
    Object.assign(this, { ids, at, mini, changed, fold: 0, out: 0 })
    this.nodes = ids.map(i => el(cover(i, 'big', 'role="button" tabindex="-1" data-act="reel" data-id="' + i + '"')))
    for (const n of this.nodes) { n.style.width = px(at.w); n.style.height = px(at.h); host.append(n) }
    this.c = new Spring(0, () => this.draw(), SWIPE)
    this.id = ids[0]
  }
  get index() { return ((Math.round(this.c.goal) % this.ids.length) + this.ids.length) % this.ids.length }
  show(i) { this.c.x = this.c.goal = this.ids.indexOf(i); this.id = i; this.draw() }
  turn(by, v) {
    if (this.ids.length < 2) return
    this.c.to(Math.round(this.c.goal) + by, { v, spec: SWIPE })
    if (still) { this.c.x = this.c.goal; moving.delete(this.c); this.draw(); for (const n of this.nodes) fade(n, .2, n.style.opacity || 1) }
    this.settle()
  }
  settle() {
    const i = this.ids[this.index]
    if (i !== this.id) { this.id = i; this.changed?.(i) }
  }
  pose(d) {
    const a = Math.abs(d), s = Math.sign(d), { x, y, w, h } = this.at
    const one = Math.min(a, 1), two = unit(a - 1), three = unit(a - 2)
    const off = a < .5 ? a * 2 * w * .53 : mix(w * .53, w * .6, (one - .5) * 2) + two * w * .22 + three * w * .1
    const size = 1 - .2 * one - .13 * two - .1 * three
    return { x: x + w * (1 - size) / 2 + s * off, y: y + h * (1 - size) / 2, w: w * size, h: h * size, off: s * off, shade: .3 * one + .22 * two, show: 1 - ramp(a, 2.2, 3) }
  }
  /** The front cover on its way into the bar: it gets small first and moves after that. */
  folded(b, p) {
    if (still) return p < .5 ? b : this.mini
    const lead = ramp(p, 0, 1), rise = ramp(p, .1, 1)
    return { x: mix(b.x, this.mini.x, rise), y: mix(b.y, this.mini.y, rise), w: mix(b.w, this.mini.w, lead), h: mix(b.h, this.mini.h, lead) }
  }
  front() { return this.folded(this.pose(0), this.fold) }
  draw() {
    const n = this.ids.length, p = this.fold, o = this.out
    this.nodes.forEach((node, k) => {
      const d = n > 1 ? wrap(k - this.c.x, n) : 0, a = Math.abs(d), b = this.pose(d)
      let show = b.show * (this.come ?? 1)
      const tuck = still ? (p < .5 ? 0 : 1) : ramp(p, 0, .5)
      if (a >= .5) {
        b.x -= b.off * tuck - Math.sign(d) * o * this.at.w * 1.1
        show *= (1 - (still ? tuck : ramp(p, .12, .42))) * (1 - ramp(o, .2, .85))
      }
      const at = a < .5 ? this.folded(b, p) : b
      node.style.transform = move(at.x, at.y, at.w / this.at.w)
      node.style.zIndex = 100 - Math.round(a * 10)
      node.style.opacity = show * (still && a < .5 ? unit(Math.abs(p - .5) * 4) : 1)
      node.style.visibility = show ? '' : 'hidden'
      node.style.setProperty('--shade', b.shade.toFixed(3))
      node.style.setProperty('--cast', a < .5 ? mix(1, .35, p).toFixed(3) : .6)
      node.classList.toggle('front', a < .5)
    })
    this.words?.(this.c.x, n)
  }
}

/** Mouse users can pull a page like a finger does, and it glides on. */
function glide(roll) {
  let run
  const halt = () => { moving.delete(run) }
  roll.addEventListener('wheel', halt, { passive: true })
  roll.addEventListener('pointerdown', halt)
  let from = 0
  drag(roll, {
    axis: 'y', can: e => e.pointerType === 'mouse' && !roll.dataset.held,
    begin: () => { from = roll.scrollTop },
    move: d => { roll.scrollTop = from - d },
    end: (d, v) => {
      let speed = -v
      run = { step(ms) { roll.scrollTop += speed * ms / 1000; speed *= Math.exp(-ms / 300); if (Math.abs(speed) < 12) moving.delete(run) } }
      if (Math.abs(speed) > 60) moving.add(run)
    }
  })
}
/** Scrolls by itself, for the taps on the bar and the half-open states. */
function rollTo(roll, y, done) {
  if (still) { roll.scrollTop = y; done?.(); return }
  const s = new Spring(roll.scrollTop, v => { roll.scrollTop = v }, FOLD)
  s.size = 300
  roll.rolling = s
  const halt = () => { moving.delete(s); roll.rolling = null }
  for (const n of ['wheel', 'pointerdown', 'touchstart']) roll.addEventListener(n, halt, { once: true, passive: true })
  s.to(y, { done: () => { roll.rolling = null; done?.() } })
}

// ---- Two layers, one over the other --------------------------------------------------------------
/**
 * Phone, and the tablet's side panel. Back: the colour, the cover and the words. Front: a sheet that
 * slides up over them while they fold into the bar. `out` slides the sheet away when a book opens.
 */
class Fold {
  constructor(o) {
    Object.assign(this, { bar: 106, out: 0, lift: 0 }, o)
    const { w, h, hero } = this
    this.node = el('<div class="fold" style="width:' + w + 'px;height:' + h + 'px"><div class="roll" tabindex="-1"><div class="back" style="height:' + h + 'px"><div class="fields"></div><div class="reel"></div><div class="words"></div><div class="mini"></div></div><div class="front" style="margin-top:' + (hero - h) + 'px;min-height:' + (h - this.bar) + 'px">' + this.front + '</div></div><i class="lip"></i><div class="tools">' + (this.tools || '') + '</div></div>')
    this.roll = $('.roll', this.node)
    this.parts = Object.fromEntries(['front', 'lip', 'words', 'mini', 'fields', 'tools'].map(k => [k, $('.' + k, this.node)]))
    this.node.style.setProperty('--bar', this.bar + 'px')
    this.range = hero - this.bar
    this.reel = this.ids ? new Reel($('.reel', this.node), this.ids, this.cover, this.small, this.changed) : null
    fillBack(this, this.reel ? this.ids : [this.tone])
    this.roll.addEventListener('scroll', () => { this.draw(); this.rest() }, { passive: true })
    glide(this.roll)
    if (this.reel && this.ids.length > 1) swipes($('.back', this.node), this.reel, this.cover.w * .8)
    this.draw()
  }
  /** Never stop half way: go on to the nearer end. */
  rest() {
    cancel(this.idle)
    this.idle = after(140, () => {
      const y = this.roll.scrollTop
      if (y < 2 || y > this.range - 2 || this.roll.rolling || this.roll.dataset.held || !this.node.isConnected) return
      rollTo(this.roll, y > this.range * .42 ? this.range : 0)
    })
  }
  get p() { return unit(this.roll.scrollTop / this.range) }
  /** The sheet's upper edge. */
  get edge() { return Math.max(this.bar, this.hero - this.roll.scrollTop) }
  draw() {
    const { front, lip, words, mini, tools } = this.parts, top = this.roll.scrollTop, p = this.p, o = this.out, e = this.edge
    const away = (this.h - e + 40) * o + this.lift, cut = Math.max(0, top - this.range)
    front.style.transform = away ? 'translateY(' + px(away) + ')' : ''
    front.style.clipPath = 'inset(' + px(cut) + ' 0 -60px 0 round 28px 28px 0 0)'
    lip.style.transform = 'translateY(' + px(e + away) + ')'
    lip.style.setProperty('--deep', mix(.55, 1, p).toFixed(3))
    const q = still ? (p < .5 ? 0 : 1) : p
    words.style.transform = 'translateY(' + px(still ? 0 : -q * this.range * .42 - o * 30) + ')'
    words.style.opacity = (1 - ramp(q, .03, .34)) * (1 - ramp(o, 0, .55))
    const inn = ramp(q, .62, .96) * (1 - ramp(o, 0, .4))
    mini.style.opacity = inn
    mini.style.visibility = inn ? '' : 'hidden'
    mini.style.transform = still ? '' : 'translateY(' + px((1 - ramp(q, .55, 1)) * 16) + ')'
    tools.style.setProperty('--name', 1 - ramp(q, .2, .5))
    tools.style.opacity = 1 - ramp(o, 0, .5)
    tools.style.transform = o ? 'translateY(' + px(-50 * o) + ')' : ''
    tools.classList.toggle('foldedY', q > .5)
    if (this.reel) { this.reel.fold = p; this.reel.out = o; this.reel.draw() }
    this.drawn?.(p, o, e + away)
  }
}

/** The colour and the words of every book the back can show. Both follow the covers. */
function fillBack(host, ids) {
  const { fields, words, mini } = host.parts
  fields.innerHTML = ids.map(field).join('')
  words.innerHTML = ids.map(i => '<div class="say">' + host.say(i) + '</div>').join('')
  mini.innerHTML = ids.map(i => '<div class="tell">' + host.tell(i) + '</div>').join('')
  if (!host.reel) return
  const F = [...fields.children], W = [...words.children], M = [...mini.children]
  host.reel.words = (c, n) => ids.forEach((_, k) => {
    const d = n > 1 ? wrap(k - c, n) : 0, a = Math.abs(d)
    // The nearer colour lies below, the next one comes in over it.
    F[k].style.opacity = a < .5 ? 1 : a < 1 ? (1 - a) * 2 : 0
    F[k].style.zIndex = a < .5 ? 0 : 1
    F[k].style.visibility = a < 1 ? '' : 'hidden'
    for (const [n0, far] of [[W[k], 130], [M[k], 40]]) {
      n0.style.opacity = 1 - ramp(a, .08, .55)
      n0.style.visibility = a < .55 ? '' : 'hidden'
      n0.style.transform = still ? '' : 'translateX(' + px(d * far) + ')'
    }
  })
  host.reel.draw()
}
function swipes(node, reel, step) {
  let from = 0
  drag(node, {
    can: e => reel.fold < .3 && !reel.out && !e.target.closest('.front:not(.cov),button'),
    begin: () => { from = reel.c.x },
    move: d => reel.c.set(from - d / step),
    end: (d, v) => {
      const c = reel.c.x, goal = Math.abs(v) > 250 ? (v < 0 ? Math.floor(from + .01) + Math.max(1, Math.ceil(c - from - .4)) : Math.ceil(from - .01) - Math.max(1, Math.ceil(from - c - .4))) : Math.round(c)
      reel.c.goal = goal
      reel.c.to(goal, { v: -v / step, spec: SWIPE })
      reel.settle()
    }
  })
}

/**
 * Landscape tablet. The same two layers, side by side: the sheet slides left over the pane, which
 * folds into a narrow strip. The books move to their new places instead of jumping there.
 */
const PANE = { open: 496, strip: 196 }, WIDE = { z: 1, k: 110 }
class Split {
  constructor(o) {
    Object.assign(this, { out: 0 }, o)
    this.node = el('<div class="fold wide"><div class="back"><div class="fields"></div><div class="reel"></div><div class="words"></div><div class="mini"></div></div><div class="tools">' + (this.tools || '') + '</div><div class="front" style="width:' + (1280 - PANE.strip) + 'px"><i class="grip" role="separator" aria-label="Move the Library"></i><header>' + this.head + '</header><div class="roll" tabindex="-1"><div class="spread">' + this.items.map(tile).join('') + '</div></div></div></div>')
    this.roll = $('.roll', this.node)
    this.parts = Object.fromEntries(['front', 'words', 'mini', 'fields', 'tools'].map(k => [k, $('.' + k, this.node)]))
    this.tiles = $$('.spread .tile', this.node)
    this.reel = this.ids ? new Reel($('.reel', this.node), this.ids, this.cover, this.small, this.changed) : null
    fillBack(this, this.reel ? this.ids : [this.tone])
    this.q = new Spring(0, () => this.draw(), FOLD)
    this.places = [4, 6].map((cols, k) => {
      const wide = 1280 - (k ? PANE.strip : PANE.open) - 60, w = (wide - (cols - 1) * 20) / cols, high = w * 1.5 + 72
      return { w, at: this.items.map((_, i) => ({ x: 30 + i % cols * (w + 20), y: Math.floor(i / cols) * high })), high: Math.ceil(this.items.length / cols) * high }
    })
    $('.spread', this.node).style.height = px(this.places[0].high + 40)
    for (const t of this.tiles) t.style.width = px(this.places[0].w)
    glide(this.roll)
    if (this.reel && this.ids.length > 1) swipes($('.back', this.node), this.reel, this.cover.w * .8)
    let from = 0
    drag(this.parts.front, {
      can: (e, d) => !still || d === undefined,
      begin: () => { from = this.q.x; this.look() },
      move: d => { const q = from - d / (PANE.open - PANE.strip); this.q.set(q < 0 ? q * .16 : q > 1 ? 1 + (q - 1) * .16 : q) },
      end: (d, v) => this.go(Math.abs(v) > 350 ? (v < 0 ? 1 : 0) : this.q.x > .5 ? 1 : 0, -v / (PANE.open - PANE.strip))
    })
    this.draw()
  }
  go(goal, v) {
    if (!moving.has(this.q)) this.look()
    this.q.to(goal, { v, spec: WIDE })
    if (still) { moving.delete(this.q); this.q.x = goal; this.draw(); fade(this.node, .3, 1) }
  }
  /** Far down the page no row stays: the first visible one is not the first of the grid. */
  look() { this.deep = this.roll.scrollTop > 40 && this.items.length > 6 }
  toggle() { this.go(this.q.goal ? 0 : 1) }
  get p() { return unit(this.q.x) }
  get edge() { return mix(PANE.open, PANE.strip, this.q.x) }
  draw() {
    const { front, words, mini, tools } = this.parts, q = this.q.x, p = unit(q), o = this.out, x = this.edge
    front.style.transform = 'translateX(' + px(x + (1280 - x + 60) * o) + ')'
    front.style.setProperty('--right', px(PANE.strip - x))
    const [a, b] = this.places, half = +(q > .5)
    if (this.half !== undefined && this.half !== half && this.deep) {
      // Half way nothing is visible: turn to the same book in the other grid.
      const [now, then] = half ? [a, b] : [b, a], was = half ? 4 : 6, i = Math.round(this.roll.scrollTop / (now.at[was].y || 1)) * was
      this.roll.scrollTop = then.at[Math.min(i, this.items.length - 1)].y
    }
    this.half = half
    this.tiles.forEach((t, i) => {
      const m = a.at[i], n = b.at[i], s = mix(a.w, b.w, q) / a.w
      if (i < 4 && !this.deep) { t.style.transform = move(mix(m.x, n.x, q), mix(m.y, n.y, q), s); t.style.opacity = 1; return }
      // The other rows are dealt again: they leave here and arrive there, never crossing each other.
      const late = q > .5, inn = late ? ramp(p, .5, .84 + i % 6 * .025) : 0
      t.style.transform = late ? move(n.x + 40 * (1 - inn), n.y, b.w / a.w) : move(m.x, m.y, s)
      t.style.opacity = late ? .1 + .9 * inn : 1 - .9 * ramp(p, .06, .5)
    })
    words.style.transform = 'translateX(' + px(-p * 90 - o * 40) + ')'
    words.style.opacity = (1 - ramp(p, .03, .45)) * (1 - ramp(o, 0, .5))
    words.style.visibility = +words.style.opacity ? '' : 'hidden'
    const inn = ramp(p, .6, .96) * (1 - ramp(o, 0, .4))
    mini.style.opacity = inn
    mini.style.visibility = inn ? '' : 'hidden'
    tools.style.opacity = (1 - ramp(p, .05, .5)) * (1 - ramp(o, 0, .5))
    tools.style.visibility = +tools.style.opacity ? '' : 'hidden'
    if (this.reel) { this.reel.fold = p; this.reel.out = o; this.reel.draw() }
    this.drawn?.(p, o, x)
  }
}

/** Lets a book leave from the front cover of a two-layer page and come back to it. */
const foldSource = (fold, back) => ({
  box: () => fold.reel.front(), hide: yes => { for (const n of $$('.reel .cov', fold.node)) n.classList.toggle('gone', yes && n.classList.contains('front')) },
  away: o => { fold.out = o; fold.draw() }, focus: () => $('.reel .front', fold.node)?.focus({ preventScroll: true }), back
})
