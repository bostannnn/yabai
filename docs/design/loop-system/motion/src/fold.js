// ---- The covers at the back --------------------------------------------------------------------
const SWIPE = { z: .86, k: 170 }, FOLD = { z: 1, k: 190 }
const wrap = (d, n) => ((d + n / 2) % n + n) % n - n / 2

/**
 * The books you are reading, as covers that lie on each other. A swipe slides the front one out
 * to the side; once it is clear of its neighbour it tucks in behind it.
 */
class Reel {
  constructor(host, ids, at, mini) {
    Object.assign(this, { ids, at, mini, fold: 0, out: 0, side: 0 })
    this.nodes = ids.map(i => el(cover(i, 'big', 'role="button" tabindex="-1" aria-label="' + B(i).title + '" data-act="reel" data-id="' + i + '"')))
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
  settle() { this.id = this.ids[this.index]; warm(face(this.id)) }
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
    const n = this.ids.length, p = this.fold, o = this.out, away = this.side * (this.up ? this.at.y + this.at.h : this.at.x + this.at.w) * 1.25, [sx, sy] = this.up ? [0, away] : [away, 0]
    this.nodes.forEach((node, k) => {
      const d = n > 1 ? wrap(k - this.c.x, n) : 0, a = Math.abs(d), b = this.pose(d)
      let show = b.show * (this.come ?? 1) * (1 - ramp(Math.abs(this.side), .55, 1))
      const tuck = still ? (p < .5 ? 0 : 1) : ramp(p, 0, .5)
      if (a >= .5) {
        b.x -= b.off * tuck - Math.sign(d) * o * this.at.w * 1.1
        show *= (1 - (still ? tuck : ramp(p, .12, .42))) * (1 - ramp(o, .2, .85))
      }
      const at = a < .5 ? this.folded(b, p) : b
      node.style.transform = move(at.x + sx, at.y + sy, at.w / this.at.w)
      node.style.zIndex = 100 - Math.round(a * 10)
      node.style.opacity = show * (still && a < .5 ? unit(Math.abs(p - .5) * 4) : 1)
      node.style.visibility = show ? '' : 'hidden'
      node.style.setProperty('--shade', b.shade.toFixed(3))
      node.style.setProperty('--cast', a < .5 ? mix(1, .35, p).toFixed(3) : .6)
      node.classList.toggle('front', a < .5)
      node.tabIndex = a < .5 && p < .5 ? 0 : -1
    })
    this.words?.(this.c.x, n)
  }
}

/**
 * The back layer: a shelf of covers with their colours and words, or one shelf per library. Changing
 * the library pushes one pile out and brings the other in from the opposite side: sideways on the
 * phone, up and down on the tablet, where the libraries stand below each other in the rail.
 */
class Back {
  constructor(host, shelves, at, mini) {
    Object.assign(this, { host, shelves, at, mini, on: 0, fold: 0, out: 0, up: host instanceof Split })
    this.x = new Spring(0, () => this.draw(), { z: 1, k: 150 })
    this.fill()
  }
  get reel() { return this.reels[this.on] }
  /** Builds the covers again, after a book has changed its shelf. */
  fill() {
    const { fields, reel, words, mini } = this.host.parts, front = this.reels?.map(r => r?.id)
    for (const n of [fields, reel, words, mini]) n.innerHTML = this.shelves.map(() => '<div class="set"></div>').join('')
    this.reels = this.shelves.map((s, k) => {
      const [F, R, W, M] = [fields, reel, words, mini].map(n => n.children[k]), ids = s.ids()
      const each = ids.length ? ids : [0]
      F.innerHTML = each.map(i => field(i || s.tone || 5)).join('')
      W.innerHTML = each.map((i, index) => '<div class="say">' + (i || s.tone ? s.say(i, index, ids.length) : '<div class="bare">' + s.none + '</div>') + '</div>').join('')
      M.innerHTML = each.map(i => '<div class="tell">' + (i || s.tone ? s.tell(i) : '') + '</div>').join('')
      if (!ids.length) return null
      const r = new Reel(R, ids, this.at, this.mini)
      r.up = this.up
      r.words = (c, n) => ids.forEach((_, j) => {
        const d = n > 1 ? wrap(j - c, n) : 0, a = Math.abs(d)
        // The nearer colour lies below, the next one comes in over it.
        F.children[j].style.opacity = a < .5 ? 1 : a < 1 ? (1 - a) * 2 : 0
        F.children[j].style.zIndex = a < .5 ? 0 : 1
        F.children[j].style.visibility = a < 1 ? '' : 'hidden'
        for (const [n0, far] of [[W.children[j], 130], [M.children[j], 40]]) {
          n0.style.opacity = 1 - ramp(a, .08, .55)
          n0.style.visibility = a < .55 ? '' : 'hidden'
          n0.style.transform = still ? '' : 'translateX(' + px(d * far) + ')'
        }
      })
      if (ids.includes(front?.[k])) r.show(front[k])
      return r
    })
    this.draw()
  }
  turnTo(k, quick) {
    if (k === this.on) return
    this.on = k
    if (quick) { this.x.x = this.x.goal = k; moving.delete(this.x); return this.draw() }
    if (still) { this.x.x = this.x.goal = k; moving.delete(this.x); this.draw(); return void fade(this.host.parts.reel, 0, 1) }
    this.x.to(k)
  }
  draw(p = this.fold, o = this.out) {
    this.fold = p
    this.out = o
    const { fields, reel, words, mini } = this.host.parts, x = unit(this.x.x)
    this.shelves.forEach((_, k) => {
      const d = k - this.x.x, a = Math.abs(d), near = 1 - ramp(a, .1, .62)
      fields.children[k].style.opacity = k ? x : 1
      fields.children[k].style.visibility = a < 1 ? '' : 'hidden'
      for (const n of [words, mini]) {
        n.children[k].style.opacity = near
        n.children[k].style.visibility = near ? '' : 'hidden'
        n.children[k].style.transform = d ? 'translate' + (this.up ? 'Y(' : 'X(') + px(d * 220) + ')' : ''
      }
      const r = this.reels[k]
      reel.children[k].style.visibility = a < 1 ? '' : 'hidden'
      reel.children[k].inert = a > .5
      if (r && a < 1) Object.assign(r, { fold: p, out: o, side: d }).draw()
    })
  }
  /** The finger on the back moves the pile that is shown. */
  swipes(node, step) {
    let from = 0
    swipe(node, {
      can: e => this.reel?.ids.length > 1 && this.fold < .3 && !this.out && !e.target.closest('button'),
      begin: () => { from = this.reel.c.x },
      move: d => this.reel.c.set(from - d / step),
      end: (d, v) => {
        const reel = this.reel, c = reel.c.x, goal = Math.abs(v) > 250 ? (v < 0 ? Math.floor(from + .01) + Math.max(1, Math.ceil(c - from - .4)) : Math.ceil(from - .01) - Math.max(1, Math.ceil(from - c - .4))) : Math.round(c)
        reel.c.to(goal, { v: Math.max(-9, Math.min(9, -v / step)), spec: SWIPE })
        reel.settle()
      }
    })
  }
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
    this.node = el('<div class="fold" style="width:' + w + 'px;height:' + h + 'px"><div class="tools">' + (this.tools || '') + '</div><div class="roll" tabindex="-1"><div class="back" style="height:' + h + 'px"><div class="fields"></div><div class="reel"></div><div class="words"></div><div class="mini"></div></div><div class="front" style="margin-top:' + (hero - h) + 'px;min-height:' + (h - this.bar) + 'px">' + this.front + '</div></div><i class="lip"></i></div>')
    this.roll = $('.roll', this.node)
    this.parts = Object.fromEntries(['front', 'lip', 'reel', 'words', 'mini', 'fields', 'tools'].map(k => [k, $('.' + k, this.node)]))
    this.node.style.setProperty('--bar', this.bar + 'px')
    this.range = hero - this.bar
    this.back = new Back(this, this.shelves, this.cover, this.small)
    this.roller = new Roll(this.roll, { ends: (y, v) => y < 1 || y > this.range - 1 ? null : (Math.abs(v) > 120 ? v > 0 : y > this.range * .42) ? this.range : 0 })
    this.roller.follow.push(() => this.draw())
    this.back.swipes($('.back', this.node), (this.cover?.w || 1) * .8)
    this.roller.tell()
  }
  get reel() { return this.back.reel }
  /** The sheet alone, for a filter, a search or a series: the list covers the header up to 12 below the status bar. */
  alone(yes, quick) {
    this.open ??= { hero: this.hero, bar: this.bar }
    this.al ??= new Spring(0, () => this.size(), FOLD)
    if (this.isAlone === !!yes) return
    this.isAlone = !!yes
    if (quick || still) { moving.delete(this.al); this.al.x = this.al.goal = +yes; this.size() } else this.al.to(+yes)
  }
  size() {
    const a = unit(this.al.x), { hero, bar } = this.open
    this.bar = mix(bar, 62, a)
    this.hero = mix(hero, 63, a)
    this.range = this.hero - this.bar
    this.node.style.setProperty('--bar', px(this.bar))
    this.parts.front.style.marginTop = px(this.hero - this.h)
    this.parts.front.style.minHeight = px(this.h - this.bar)
    this.node.classList.toggle('aloneY', a > .5)
    this.roller.tell(true)
    this.draw()
  }
  get p() { return unit(this.roller.now / this.range) }
  /** The sheet's upper edge. */
  get edge() { return Math.max(this.bar, this.hero - this.roller.now) }
  draw() {
    const { front, lip, words, mini, tools } = this.parts, top = this.roller.now, p = this.p, o = this.out, e = this.edge
    const away = (this.h - e + 40) * o + this.lift, cut = Math.max(0, top - this.range)
    front.style.transform = away ? 'translateY(' + px(away) + ')' : ''
    front.style.clipPath = 'inset(' + px(cut) + ' 0 -60px 0 round 28px 28px 0 0)'
    lip.style.transform = 'translateY(' + px(e + away) + ')'
    lip.style.setProperty('--deep', mix(.55, 1, p).toFixed(3))
    const q = this.preview ? 0 : still ? (p < .5 ? 0 : 1) : p, near = (1 - ramp(q, .03, .34)) * (1 - ramp(o, 0, .55))
    words.style.transform = 'translateY(' + px(still ? 0 : -q * this.range * .42 - o * 30) + ')'
    words.style.opacity = near
    const inn = ramp(q, .62, .96) * (1 - ramp(o, 0, .4))
    mini.style.opacity = inn
    mini.style.visibility = inn ? '' : 'hidden'
    mini.style.transform = still ? '' : 'translateY(' + px((1 - ramp(q, .55, 1)) * 16) + ')'
    tools.style.setProperty('--name', this.reel ? 1 - ramp(q, .2, .5) : 1)
    tools.style.opacity = 1 - ramp(o, 0, .5)
    tools.style.transform = o ? 'translateY(' + px(-50 * o) + ')' : ''
    tools.classList.toggle('foldedY', q > .5)
    const al = unit(this.al?.x || 0) * (1 - (this.preview || 0))
    if (al) {
      // The sheet alone: no books and no small bar, and the library's name stays, on the sheet.
      words.style.opacity = near * (1 - al)
      mini.style.opacity = inn * (1 - al)
      tools.style.setProperty('--name', mix(+tools.style.getPropertyValue('--name'), 1, al))
      if (al > .5) tools.classList.remove('foldedY')
    }
    this.parts.reel.style.opacity = 1 - al
    if (this.preview) tools.style.transform = 'translateY(' + px(away) + ')'
    this.back.draw(this.preview ? 0 : p, o)
    this.drawn?.(p, o, e + away)
  }
}

/**
 * Landscape tablet. The same two layers, side by side: the sheet slides left over the pane, which
 * folds into a narrow strip. The books move to their new places instead of jumping there.
 */
const PANE = { open: 488, strip: 196 }, WIDE = { z: 1, k: 110 }
class Split {
  constructor(o) {
    Object.assign(this, { out: 0, cols: [4, 6], inside: inTile, foot: 72 }, o)
    this.node = el('<div class="fold wide"><div class="back"><div class="fields"></div><div class="reel"></div><div class="words"></div><div class="mini"></div></div><div class="tools">' + (this.tools || '') + '</div><div class="front" style="width:' + (1280 - RAIL) + 'px"><i class="grip"></i><header>' + this.head + '</header><div class="roll" tabindex="-1"><div class="spread"></div></div></div></div>')
    this.roll = $('.roll', this.node)
    this.parts = Object.fromEntries(['front', 'reel', 'words', 'mini', 'fields', 'tools'].map(k => [k, $('.' + k, this.node)]))
    this.q = new Spring(0, () => this.draw(), FOLD)
    this.a = new Spring(0, () => this.draw(), FOLD)
    this.cards = new Map()
    this.back = new Back(this, this.shelves, this.cover, this.small)
    this.roller = new Roll(this.roll)
    this.lay(this.items)
    this.back.swipes($('.back', this.node), (this.cover?.w || 1) * .8)
    let from = 0
    swipe(this.parts.front, {
      can: () => !still && !this.a.goal && !this.returnable,
      begin: () => { from = this.q.x; this.look() },
      move: d => { const q = from - d / (PANE.open - PANE.strip); this.q.set(q < 0 ? q * .16 : q > 1 ? 1 + (q - 1) * .16 : q) },
      end: (d, v) => this.go(Math.abs(v) > 350 ? (v < 0 ? 1 : 0) : this.q.x > .5 ? 1 : 0, Math.max(-9, Math.min(9, -v / (PANE.open - PANE.strip))))
    })
    this.draw()
  }
  get reel() { return this.back.reel }
  /** Gives every book its place: fewer columns beside the open pane, more beside the strip. */
  lay(items) {
    const host = $('.spread', this.node)
    this.items = items
    // Beside the open pane, beside the strip, and the sheet alone, which goes on to the rail.
    this.places = [[this.cols[0], PANE.open], [this.cols[1], PANE.strip], [this.cols[1], RAIL]].map(([cols, edge]) => {
      const wide = 1280 - edge - 60, w = (wide - (cols - 1) * 20) / cols, high = w * 1.5 + this.foot
      return { w, at: items.map((_, i) => ({ x: 30 + i % cols * (w + 20), y: Math.floor(i / cols) * high })), high: Math.ceil(items.length / cols) * high + 24 }
    })
    for (const i of items) if (!this.cards.has(i)) { const t = el(tile(i, this.inside)); t.style.width = px(this.places[0].w); this.cards.set(i, t) }
    this.tiles = items.map(i => this.cards.get(i))
    for (const [i, t] of this.cards) if (!items.includes(i)) t.remove()
    host.append(...this.tiles)
    this.half = undefined
  }
  go(goal, v) {
    if (!moving.has(this.q)) this.look()
    this.q.to(goal, { v, spec: WIDE })
    if (still) { moving.delete(this.q); this.q.x = goal; this.draw(); fade(this.node, .3, 1) }
  }
  /** Far down the page no row stays: the first visible one is not the first of the grid. */
  look() { this.deep = this.roller.now > 40 && this.items.length > this.cols[1]; this.top = this.roller.now }
  toggle() { this.go(this.q.goal ? 0 : 1) }
  /** The sheet alone, for a filter, a search, a series or a list: it covers the books and goes on to the rail. */
  alone(yes, quick) {
    if (!!this.a.goal === !!yes) return
    if (quick || still) { moving.delete(this.a); this.a.x = this.a.goal = +yes; this.draw() } else this.a.to(+yes, { spec: WIDE })
  }
  get p() { return unit(this.q.x) }
  get edge() { return mix(mix(PANE.open, PANE.strip, this.q.x), RAIL, this.a.x) - RAIL * (this.full?.x || 0) }
  draw() {
    const { front, words, mini, tools } = this.parts, q = this.q.x, p = unit(q), o = this.out, x = this.edge
    front.style.transform = 'translateX(' + px(x + (1280 - x + 60) * o) + ')'
    front.style.setProperty('--right', px(RAIL - x))
    const [a, b, c] = this.places, half = +(q > .5), al = unit(this.a.x)
    this.node.classList.toggle('aloneY', al > .5)
    if (this.half !== half) {
      // Half way nothing is visible: turn to the same book in the other grid.
      const [now, then] = half ? [a, b] : [b, a], was = this.cols[1 - half], i = Math.round(this.roller.now / (now.at[was]?.y || 1)) * was
      $('.spread', this.node).style.height = px(then.high)
      if (this.half !== undefined && this.deep) this.roller.y = then.at[Math.min(i, this.items.length - 1)].y
      this.half = half
    }
    this.tiles.forEach((t, i) => {
      const m = a.at[i], n = b.at[i], s = mix(a.w, b.w, q) / a.w
      if (i < this.cols[0] && !this.deep) { t.style.transform = move(mix(m.x, n.x, q), mix(m.y, n.y, q), s); t.style.opacity = 1; return }
      // The other rows are dealt again: they leave here and arrive there, never crossing each other.
      const late = q > .5, inn = late ? ramp(p, .5, .84 + i % this.cols[1] * .025) : 0
      t.style.transform = late ? move(n.x + 40 * (1 - inn), n.y, b.w / a.w) : move(m.x, m.y, s)
      t.style.opacity = late ? .1 + .9 * inn : 1 - .9 * ramp(p, .06, .5)
    })
    if (al) {
      const from = half ? b : a
      $('.spread', this.node).style.height = px(Math.max(from.high, c.high))
      this.tiles.forEach((t, i) => {
        const m = from.at[i], n = c.at[i]
        t.style.transform = move(mix(m.x, n.x, al), mix(m.y, n.y, al), mix(from.w, c.w, al) / a.w)
        t.style.opacity = 1
      })
    } else if (this.wasAlone) $('.spread', this.node).style.height = px((half ? b : a).high)
    this.wasAlone = !!al
    this.parts.reel.style.opacity = 1 - al
    const near = (1 - ramp(p, .03, .45)) * (1 - ramp(o, 0, .5)) * (1 - al)
    words.style.transform = 'translateX(' + px(-p * 90 - o * 40) + ')'
    words.style.opacity = near
    words.style.visibility = near ? '' : 'hidden'
    const inn = ramp(p, .6, .96) * (1 - ramp(o, 0, .4)) * (1 - al)
    mini.style.opacity = inn
    mini.style.visibility = inn ? '' : 'hidden'
    tools.style.opacity = (1 - ramp(p, .05, .5)) * (1 - ramp(o, 0, .5)) * (1 - al)
    tools.style.visibility = +tools.style.opacity ? '' : 'hidden'
    this.back.draw(p, o)
    this.drawn?.(p, o, x)
  }
}

/** Lets a book leave from the front cover of a two-layer page and come back to it. */
const foldSource = (fold, back) => ({
  box: () => fold.reel.front(), hide: yes => { for (const n of fold.reel.nodes) n.classList.toggle('gone', yes && n.classList.contains('front')) },
  away: o => { fold.out = o; fold.draw() }, focus: () => fold.reel?.nodes.find(n => n.classList.contains('front'))?.focus({ preventScroll: true }), back
})
