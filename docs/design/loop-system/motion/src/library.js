// ---- The Library slides over the reading card ----------------------------------------------------
// Phone: tied to the scroll. The sheet covers the card, and the card's own cover, title and line
// gather in a bar at the top. Landscape: the grid is a sheet that slides over the reading pane.
const BAR = 112, CORNER = 28
const PANE = { shown: 480, over: 90 }

const Over = {
  parts: null, slide: null, back: null,

  setup() {
    const wrap = el('<div class="over"></div>')
    select('.shelfwrap').before(wrap)
    wrap.append(...['.shelfwrap', '.titlebar', '.context', '.grid'].map(select))
    this.back = el('<div class="sheetback" aria-hidden="true"><i class="gripY"></i></div>')
    select('.scroller').append(this.back)
    this.chip = el('<button class="chipY" hidden></button>')
    this.chip.onclick = () => openReader(current)
    select('.scroller').append(this.chip)
    this.q = new Spring(focused ? 1 : 0, () => this.drawSlide())
    select('.scroller').addEventListener('scroll', () => this.scroll(), { passive: true })
    this.grab(this.back)
  },

  layout() {
    if (!this.back) return
    const d = D2(), usable = on('over') && screenId === 0 && !d.classList.contains('resultsOnly') && !d.classList.contains('noHero') && !dock
    const phone = usable && form === 0 && !focused && !searchOpen && !term
    if (d.classList.contains('overY') !== phone) this.clearCard()
    d.classList.toggle('overY', phone)
    this.parts = phone ? this.measureCard() : null
    if (phone) this.scroll()
    const wide = usable && form === 2
    d.classList.toggle('sheetY6', wide)
    if (!this.slide) this.q.x = this.q.goal = focused ? 1 : 0
    this.chip.hidden = !(wide && (focused || this.slide))
    if (wide) {
      this.fillChip()
      this.drawSlide()
    } else for (const n of [select('.titlebar h3'), select('.context'), select('.grid')]) n.style.transform = ''
  },

  // -- Phone --
  clearCard() {
    const hero = select('.hero')
    hero.style.clipPath = ''
    $('.edgeY', hero)?.remove()
    for (const n of $$('.heroCover,.name,.track,.meta,.author,.pageNo,.stats,.more', hero)) n.style.transform = n.style.opacity = n.style.visibility = ''
    const pill = select('.mast .pill')
    pill.style.opacity = pill.style.visibility = ''
  },
  measureCard() {
    this.clearCard()
    const hero = select('.hero'), h = restBox(hero), rel = n => { const b = restBox(n); return { ...b, x: b.x - h.x, y: b.y - h.y } }
    const parts = { hero, H: h.h - CORNER, cover: $('.heroCover', hero), name: $('.name', hero), track: $('.track', hero) }
    hero.append(el('<i class="edgeY"></i>'))
    return { ...parts, edge: $('.edgeY', hero), c0: rel(parts.cover), n0: rel(parts.name), t0: rel(parts.track), quiet: $$('.meta,.author,.pageNo,.stats,.more', hero), pill: select('.mast .pill') }
  },
  scroll() {
    const k = this.parts
    if (!k) return
    const top = select('.scroller').scrollTop, range = k.H - BAR, p = unit(top / range), e = Math.max(BAR, k.H - top)
    k.hero.style.clipPath = "path('M0 0H" + dims[0][0] + 'V' + (e + CORNER) + 'A28 28 0 0 0 ' + (dims[0][0] - 28) + ' ' + e + 'H28A28 28 0 0 0 0 ' + (e + CORNER) + "Z')"
    k.edge.style.transform = 'translateY(' + px(e) + ')'
    // The card folds: title on the left, its line below, the jacket on the right, as on the card itself.
    const c1 = { x: 178, y: 48, w: 35, h: 53 }, s = Math.min(.43, 36 / k.n0.h), n1 = { x: 20, y: 48, s }, t1 = { x: 20, y: 93, w: 142 }
    // The jacket gets small before it rises, so it never passes under the toolbar.
    const still = Lab.reduce, q = still ? (p < .5 ? 0 : 1) : ramp(p, 0, 1), show = still ? Math.abs(p - .5) * 2 : 1
    const lead = still ? q : ramp(p, 0, .65), rise = still ? q : ramp(p, .2, 1)
    const cs = mix(1, c1.w / k.c0.w, lead), ts = mix(1, t1.w / k.t0.w, q)
    k.cover.style.transform = 'translate(' + px((c1.x - k.c0.x) * lead) + ',' + px((c1.y - k.c0.y) * rise) + ') scale(' + cs.toFixed(4) + ')'
    k.name.style.transform = 'translate(' + px((n1.x - k.n0.x) * q) + ',' + px((n1.y - k.n0.y) * q) + ') scale(' + mix(1, s, q).toFixed(4) + ')'
    k.track.style.transform = 'translate(' + px((t1.x - k.t0.x) * q) + ',' + px((t1.y - k.t0.y) * q) + ') scale(' + ts.toFixed(4) + ',' + mix(1, .6, q).toFixed(3) + ')'
    for (const n of [k.cover, k.name, k.track]) n.style.opacity = show
    const soft = 1 - ramp(p, .03, .3)
    for (const n of k.quiet) { n.style.opacity = soft; n.style.visibility = soft ? '' : 'hidden' }
    k.pill.style.opacity = soft
    k.pill.style.visibility = soft ? '' : 'hidden'
  },

  // -- Landscape --
  fillChip() {
    const b = B(current), key = current + ':' + pct(current)
    if (this.chip.dataset.key === key) return
    this.chip.dataset.key = key
    this.chip.setAttribute('aria-label', 'Resume ' + b.title)
    this.chip.innerHTML = '<span class="book">' + art(current) + '</span><span class="chipText"><b>' + b.title + '</b><i><i style="width:' + pct(current) + '%"></i></i></span><small>' + pct(current) + '%</small>'
  },
  tiles: host => $$('.tile', host).map(n => ({ n, b: restBox(n) })),
  /** From here on the wide grid is laid out, and a copy of the narrow one lies over it. */
  start() {
    if (this.slide) return
    const d = D2(), sc = select('.scroller'), was = focused, at = anchor6(), kept = hush(true)
    for (const n of [select('.titlebar h3'), select('.context'), select('.grid')]) n.style.transform = ''
    if (was) { focused = false; setGeometry(); restore6(at) }
    const y = sc.scrollTop, view = restBox(sc), narrow = this.tiles(select('.grid')).map(t => t.b)
    const ghost = el('<div class="gridGhost" aria-hidden="true"></div>'), copy = select('.grid').cloneNode(true)
    const top = restBox(select('.grid')).y - view.y
    ghost.append(copy)
    const cover = restBox($('.heroCover', select('.hero')))
    d.style.setProperty('--colsA', getComputedStyle(d).getPropertyValue('--cols'))
    focused = true
    setGeometry()
    if (was || y) restore6(at)
    else sc.scrollTop = 0
    hush(kept)
    ghost.style.cssText = 'left:' + px(view.x) + ';top:' + px(view.y) + ';width:' + px(view.w) + ';height:' + px(view.h)
    copy.style.cssText = 'transform:translateY(' + px(top) + ');width:' + px(view.w)
    sc.append(ghost)
    d.classList.add('slidingY')
    this.chip.hidden = false
    this.fillChip()
    this.slide = { ghost, copy, y, narrow, cover }
    this.match()
    this.fly = el('<span class="book flyY"></span>')
    this.fly.innerHTML = art(current)
    ghosts.append(this.fly)
    this.q.x = was ? 1 : 0
    this.drawSlide()
  },
  /** Books that keep their row and column simply ride along. The rest cross over. */
  match() {
    const s = this.slide, wide = this.tiles(select('.grid')), old = $$('.tile', s.copy)
    s.pairs = wide.map(({ n, b }, i) => {
      const a = s.narrow[i], stays = a && Math.abs(a.y - b.y) < 4 && Math.abs(a.x - 504 - (b.x - 114)) < 8
      return { n, old: old[i], stays }
    })
  },
  go(goal, v) {
    this.start()
    this.q.to(goal, { v, spec: { z: .92, k: 260 }, done: () => this.finish() })
    const real = focused
    focused = goal === 1
    updatePane6()
    focused = real
  },
  finish() {
    const s = this.slide, d = D2(), shown = this.q.x === 0
    if (!s) return
    this.slide = null
    s.ghost.remove()
    this.fly.remove()
    for (const { n } of s.pairs) n.style.opacity = ''
    for (const q of ['.hero', '.shelfwrap', '.sideTitle']) select(q).style.cssText = ''
    d.classList.remove('slidingY')
    if (shown) {
      const kept = hush(true)
      focused = false
      setGeometry()
      fit(2)
      select('.scroller').scrollTop = s.y
      hush(kept)
    }
    this.layout()
  },
  drawSlide() {
    const d = D2(), q = this.q.x, s = this.slide
    if (!d.classList.contains('sheetY6')) return
    const x = mix(PANE.shown, PANE.over, q), shift = x - (s || focused ? PANE.over : PANE.shown)
    this.back.style.transform = 'translateX(' + px(x) + ')'
    for (const n of [select('.titlebar h3'), select('.context'), select('.grid')]) n.style.transform = shift ? 'translateX(' + px(shift) + ')' : ''
    this.chip.style.setProperty('--in', s ? ramp(q, .55, .95).toFixed(3) : 1)
    if (!s) return
    s.ghost.style.transform = 'translateX(' + px(x - PANE.shown) + ')'
    const inn = ramp(q, .25, .8), out = 1 - ramp(q, .1, .55)
    for (const t of s.pairs) {
      t.n.style.opacity = t.stays ? 1 : inn
      if (t.old) t.old.style.opacity = t.stays ? 0 : out
    }
    for (const n of ['.hero', '.shelfwrap', '.sideTitle']) {
      const e = select(n)
      e.style.transformOrigin = n === '.hero' ? '50% 120%' : n === '.shelfwrap' ? '50% 20%' : '50% 500%'
      e.style.transform = 'scale(' + (1 - .06 * unit(q)).toFixed(4) + ')'
      e.style.opacity = 1 - .5 * unit(q)
    }
    const to = restBox($('.book', this.chip)), from = s.cover, b = mixBox(from, to, q)
    b.y -= Math.sin(unit(q) * Math.PI) * 26
    this.fly.style.cssText = 'left:0;top:0;width:' + px(from.w) + ';height:' + px(from.h) + ';transform:translate(' + px(b.x) + ',' + px(b.y) + ') scale(' + (b.w / from.w).toFixed(4) + ')'
  },
  /** The strip between the two halves can be dragged. */
  grab(strip) {
    strip.addEventListener('pointerdown', e => {
      if (!moves('over') || form !== 2) return
      const x0 = toDevice(e).x
      this.start()
      const q0 = this.q.x, width = PANE.shown - PANE.over
      let last = x0, speed = 0, time = e.timeStamp, live = false
      strip.setPointerCapture(e.pointerId)
      const go = m => {
        const x = toDevice(m).x
        live ||= Math.abs(x - x0) > 3
        speed = mix(speed, (x - last) / Math.max(1, m.timeStamp - time) * 1000, .5)
        last = x
        time = m.timeStamp
        const q = q0 - (x - x0) / width
        this.q.set(q < 0 ? q * .2 : q > 1 ? 1 + (q - 1) * .2 : q)
      }
      const stop = () => {
        strip.removeEventListener('pointermove', go)
        strip.removeEventListener('pointerup', stop)
        strip.removeEventListener('pointercancel', stop)
        const goal = !live ? (q0 > .5 ? 0 : 1) : Math.abs(speed) > 420 ? (speed < 0 ? 1 : 0) : this.q.x > .5 ? 1 : 0
        this.go(goal, -speed / width)
      }
      strip.addEventListener('pointermove', go)
      strip.addEventListener('pointerup', stop)
      strip.addEventListener('pointercancel', stop)
    })
  },
  reset() {
    if (!this.slide) return
    moving.delete(this.q)
    this.q.x = Math.round(this.q.goal)
    this.finish()
  }
}

const toggleLoop = toggle6
toggle6 = function () {
  if (form === 2 && moves('over') && !dock) return Over.go(Over.slide ? 1 - Over.q.goal : focused ? 0 : 1)
  const kept = hush(Lab.today || Lab.reduce || undefined)
  toggleLoop()
  hush(kept)
  if (Lab.reduce) select('.scroller').animate([{ opacity: 0 }, { opacity: 1 }], { duration: 150, easing: 'linear' })
  dress()
}
