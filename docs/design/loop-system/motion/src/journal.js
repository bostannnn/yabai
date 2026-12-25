// ---- Journal months are a deck -------------------------------------------------------------------
// Newer months lie on top. slide[m] says how far month m has been moved off to the right.
// Every month has its own spring, so quick taps never wait for the one before.
const Deck = {
  slide: range(12).map(m => new Spring(0, () => Deck.draw())), old: new Map(),

  /** Put the freshly drawn month into the deck. */
  mount() {
    const el0 = select('.journal'), story = $('.story', el0)
    if (!story || annual || !on('journal')) { this.old.clear(); return }
    const deck = el('<div class="deckY"></div>')
    story.before(deck)
    story.dataset.month = period
    deck.append(story, ...this.old.values())
    const h = $('.monthtitle h1', el0)
    h.innerHTML = '<span class="monthY" aria-hidden="true"></span><span class="srY">' + months[period] + '</span> <em>2026</em>'
    if (!this.stepping && ![...moving].some(s => this.slide.includes(s))) this.slide.forEach((s, m) => { s.x = s.goal = m > period ? 1 : 0 })
    this.draw()
  },
  step(d, finger) {
    const to = period + d
    if (annual || to < 0 || to > 11) return false
    const journal = select('.journal'), story = $('.deckY>.story:not(.oldY)', journal), top = Math.max(period, to)
    const focus = document.activeElement?.getAttribute?.('aria-label')
    this.old.delete(to)
    if (story) {
      story.classList.add('oldY')
      story.inert = true
      this.old.set(period, story)
    }
    Grow.skip()
    period = to
    annual = false
    this.stepping = true
    renderJournal(true)
    this.stepping = false
    if (/month$/.test(focus || '')) ($('.arrows [aria-label="' + focus + '"]:enabled', journal) || $('.arrows button:enabled', journal))?.focus({ preventScroll: true })
    if (!finger) this.slide[top].to(d < 0 ? 1 : 0, { spec: { z: .9, k: 300 }, done: () => this.tidy() })
    return top
  },
  tidy() {
    for (const [m, n] of this.old) {
      const hidden = m > period ? this.slide[m].x === 1 : this.slide.slice(m + 1, period + 1).some(s => s.x === 0)
      if (hidden) { n.remove(); this.old.delete(m) }
    }
    this.draw()
  },
  draw() {
    const journal = select('.journal'), deck = journal && $('.deckY', journal)
    if (!deck) return
    const width = journal.clientWidth, busy = this.old.size > 0
    deck.classList.toggle('busyY', busy)
    const middle = journal.scrollTop + journal.clientHeight / 2 - deck.offsetTop
    for (const n of deck.children) {
      const m = +n.dataset.month, x = this.slide[m].x
      // Under the nearest month that still covers it.
      const above = this.slide.slice(m + 1).reduce((a, s, k) => (m + 1 + k === period || this.old.has(m + 1 + k)) ? Math.max(a, 1 - s.x) : a, 0)
      n.style.zIndex = m + 1
      n.style.transformOrigin = '50% ' + px(middle)
      n.style.transform = busy ? 'translateX(' + px(Math.max(0, x) * (width + 30)) + ') scale(' + (1 - .06 * unit(above)).toFixed(4) + ')' : ''
      n.style.setProperty('--edge', ramp(x, 0, .12).toFixed(3))
      n.style.setProperty('--shade', (PANEL_DIM * unit(above)).toFixed(3))
    }
    this.title()
  },
  /** The month's name rolls by with the cards. */
  title() {
    const node = select('.monthY')
    if (!node) return
    const at = Math.max(0, Math.min(11, 11 - this.slide.reduce((a, s) => a + s.x, 0))), low = Math.floor(at), f = at - low
    if (node.dataset.at !== low + ':' + (f > 0)) {
      node.dataset.at = low + ':' + (f > 0)
      node.innerHTML = [low, ...(f ? [low + 1] : [])].map(m => '<span>' + months[m] + '</span>').join('')
      node.widths = [...node.children].map(n => n.offsetWidth)
    }
    const [a, b] = node.children
    node.style.width = px(mix(node.widths[0], node.widths[1] ?? 0, b ? f : 0) + 1)
    a.style.transform = 'translateY(' + px(f * 24) + ')'
    a.style.opacity = 1 - ramp(f, 0, .5)
    if (b) {
      b.style.transform = 'translateY(' + px((f - 1) * 24) + ')'
      b.style.opacity = ramp(f, .5, 1)
    }
  },
  /** Push the month away with a finger; it follows from the first pixel. */
  grab(journal) {
    journal.addEventListener('pointerdown', e => {
      if (annual || !moves('journal') || !e.target.closest('.deckY') || e.target.closest('.times6,.booklist,.wins,.endrail,.ratings6')) return
      const start = toDevice(e), width = dims[form][0] - (form ? 90 : 0)
      let live = false, dir = 0, top = 0, last = start.x, speed = 0, time = e.timeStamp, base = 0
      const go = m => {
        const at = toDevice(m), dx = at.x - start.x, dy = at.y - start.y
        if (!live) {
          if (Math.abs(dy) > 9 && Math.abs(dy) > Math.abs(dx)) return stop(m, true)
          if (Math.abs(dx) < 9) return
          dir = dx > 0 ? -1 : 1
          top = this.step(dir, true)
          if (top === false) return stop(m, true)
          live = true
          base = this.slide[top].x
          journal.setPointerCapture(m.pointerId)
        }
        speed = mix(speed, (at.x - last) / Math.max(1, m.timeStamp - time) * 1000, .5)
        last = at.x
        time = m.timeStamp
        this.slide[top].set(unit(base + (dx - Math.sign(-dir) * 9) / width))
      }
      const stop = (m, quietly) => {
        journal.removeEventListener('pointermove', go)
        journal.removeEventListener('pointerup', stop)
        journal.removeEventListener('pointercancel', stop)
        if (!live || quietly === true) return
        swallowClick()
        const moved = (last - start.x) / width * -dir, fast = speed * -dir
        const keep = fast > 480 || moved > .28 && fast > -200
        if (!keep) this.step(-dir, true)
        const goal = top > period ? 1 : 0
        this.slide[top].to(goal, { v: speed / width, spec: { z: .9, k: 300 }, done: () => this.tidy() })
      }
      journal.addEventListener('pointermove', go)
      journal.addEventListener('pointerup', stop)
      journal.addEventListener('pointercancel', stop)
    })
  },
  reset() {
    this.old.clear()
    this.slide.forEach((s, m) => { moving.delete(s); s.x = s.goal = m > period ? 1 : 0 })
  }
}

shift = function (d) {
  if (annual || period + d < 0 || period + d > 11) return
  if (moves('journal')) { Deck.step(d); return }
  if (!on('journal') || !Lab.reduce) { Grow.skip(); return jumpMonth(period + d) }
  // Reduce Motion: the same swap as a short fade.
  period += d
  renderJournal(true)
  Deck.slide.forEach((s, m) => { s.x = s.goal = m > period ? 1 : 0 })
  Deck.draw()
  select('.story').animate([{ opacity: 0 }, { opacity: 1 }], { duration: 150, easing: 'linear' })
}

// ---- Bars and curves grow once per visit --------------------------------------------------------
animateTotal = () => {}
const Grow = {
  watch: null, fresh: false,
  visit() { this.fresh = moves('journal') },
  skip() { this.fresh = false; this.watch?.disconnect() },
  run() {
    this.watch?.disconnect()
    if (!this.fresh || screenId !== 2) return
    const root = select('.journal')
    this.watch = new IntersectionObserver(list => {
      for (const x of list) if (x.isIntersecting) {
        this.watch.unobserve(x.target)
        this.block(x.target)
      }
    }, { root, threshold: .3 })
    for (const b of $$('.story .block', root)) {
      b.classList.add('heldY')
      this.watch.observe(b)
    }
  },
  block(b) {
    b.classList.remove('heldY')
    const ease = 'cubic-bezier(.2,.8,.2,1)'
    const up = (q, step) => $$(q, b).forEach((n, k) => n.animate([{ transform: 'scaleY(0)' }, { transform: 'none' }], { duration: 260, delay: k * step, easing: ease, fill: 'backwards' }))
    up('.hour6 i', 7)
    up('.pcol i', $$('.pcol', b).length > 12 ? 5 : 13)
    $('.curve', b)?.animate([{ clipPath: 'inset(-12px 100% -12px -12px)' }, { clipPath: 'inset(-12px -12px -12px -12px)' }], { duration: 420, easing: 'cubic-bezier(.3,.5,.3,1)', fill: 'backwards' })
    $$('.infoBook i i,.distribution i i,.facetBar i', b).forEach((n, k) => n.animate([{ transform: 'scaleX(0)' }, { transform: 'none' }], { duration: 300, delay: k * 20, easing: ease, fill: 'backwards' }))
    if (Lab.roll && Lab.view === 'journal') for (const n of $$('.bigNum [data-roll]', b)) rollNumber(n, +n.dataset.roll)
  }
}

/** Every digit rolls its last few steps, like a counter that is just coming to rest; the last digit settles last. */
function rollNumber(node, to) {
  const text = fmt(to)
  if (Lab.reduce) { node.textContent = text; return }
  const wheels = [...text].map(c => {
    if (!/\d/.test(c)) return '<span>' + c + '</span>'
    const list = range(4).map(n => (+c + 7 + n) % 10)
    return '<span class="wheelY"><span>' + c + '</span><span class="stripY" style="--n:' + (list.length - 1) + '">' + list.map(n => '<i>' + n + '</i>').join('') + '</span></span>'
  })
  node.innerHTML = '<span class="rollY">' + wheels.join('') + '</span>'
  node.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 120, fill: 'backwards' })
  const strips = $$('.stripY', node), n = strips.length
  let left = n
  strips.forEach((s, k) => {
    const a = s.animate([{ transform: 'translateY(0)' }, { transform: 'translateY(' + -(s.children.length - 1) / s.children.length * 100 + '%)' }], { duration: 300 + (n < 2 ? 0 : k / (n - 1)) * 140, easing: 'cubic-bezier(.2,.75,.2,1)', fill: 'both' })
    a.onfinish = () => { if (!--left && node.isConnected) node.textContent = text }
  })
  if (!n) node.textContent = text
}

const journalLoop = moreJournal
moreJournal = function (keep) {
  journalLoop(keep)
  if (ghosts) {
    D2().classList.toggle('deckOnY', on('journal') && !annual)
    Deck.mount()
    Grow.run()
  }
}
const homeLoop = home
home = function (k = 0) {
  if (k === 2 && screenId !== 2) Grow.visit()
  homeLoop(k)
  if (k === 2) {
    renderJournal(true)
    Deck.reset()
    Deck.draw()
  }
}
