// ---- A book opens ------------------------------------------------------------------------------
// One film, three beats that run into each other. It can be turned round or held at any moment.
//   lift  the sheet slides away, the book rises from its place and comes towards you
//   open  the cover swings round its spine, the title page and two leaves follow
//   read  the right-hand page grows until it is the screen
const TEMPO = { ms: 1600, back: .7 }
const BEAT = { lift: [0, .38], open: [.2, .62], leaf: k => [.33 + .06 * k, .7 + .06 * k], read: [.56, 1] }
const sway = (p, from, to) => .5 - Math.cos(Math.PI * unit((p - from) / (to - from))) / 2

const chapterAt = (page, i) => Math.min(9, Math.floor(page / B(i).pages * 10))
const printed = (n, i, part = 0) => '<article class="print' + (part ? ' leftY' : '') + '"><div class="run"><small>Chapter ' + (n + 1) + '</small><h2>' + chapters[n] + '</h2>' + prose[n].map(t => '<p>' + t + '</p>').join('') + '</div><footer>' + (pad() ? '' : 'Page ' + Reading.page + ' of ' + B(i).pages) + '</footer></article>'
const titlePage = i => '<article class="print title"><h1>' + B(i).title + '</h1><p>' + B(i).author + '</p></article>'

/** One page of a comic, or two on the tablet. After the last page lies the next issue. */
const panel = (i, n) => { const src = comicPage(i, n); return src ? '<img class="panel" alt="Page ' + n + '" decoding="sync" draggable="false" src="' + src + '">' : '<i class="panel"></i>' }
const panels = (i, n) => {
  if (n <= B(i).pages) return '<div class="pg panels">' + panel(i, n) + (pad() ? panel(i, n + 1) : '') + '</div>'
  const s = B(B(i).parent), next = s && s.issues[s.issues.indexOf(i) + 1]
  return '<div class="pg panels endY"><div><small>' + (s ? issueName(i) + ' finished' : 'Finished') + '</small>' + (next ? cover(next) + '<h2>' + issueName(next) + '</h2><p>' + s.title + ' · ' + B(next).pages + ' pages</p><button class="go" data-act="nextissue">' + icon('book', 20) + '<span>Read ' + issueName(next).toLowerCase() + '</span>' + icon('arrow', 20) + '</button>' : cover(i) + '<h2>' + (s || B(i)).title + '</h2><p>' + (s ? 'That was the last one' : B(i).author) + '</p>')
    + '<button class="quiet" data-act="shut">Close</button></div></div>'
}

const Reading = {
  now: null, film: null, reader: null, chapter: 4, page: 1,

  /** src: box() of the cover at rest, hide(yes), away(share), and `win` when it sits in a side panel. */
  open(i, src) {
    if (this.now) { if (this.now.i === i && this.film.way < 0) this.film.play(1, TEMPO.ms, () => this.arrive()); return }
    this.now = { i, src }
    this.place(i)
    guard()
    if (still) { this.arrive(); return void fade(this.reader, 0, 1) }
    this.build()
    this.film.set(0)
    this.film.play(1, TEMPO.ms, () => this.arrive())
  },
  /** Where reading starts. A finished book starts again from its first page. */
  place(i) {
    Object.assign(this.now, { i, comic: drawn(i), rtl: !!rightToLeft(i), over: false })
    this.page = drawn(i) ? startPage(i) : B(i).percent === 100 ? 1 : pageOf(i)
    this.chapter = chapterAt(this.page, i)
  },
  build() {
    const { i, src, comic, rtl } = this.now, n = this.chapter, { w, h } = screen(), last = B(i).pages, p = Math.min(this.page, last - (pad() ? last % 2 : 0))
    // A page of a comic keeps its own shape; a page of text becomes the screen.
    const full = comic ? pad() ? { x: rtl ? 107 : 640, y: 0, w: 533, h: 800 } : { x: 0, y: 129.5, w: 390, h: 585 } : pad() ? { x: 640, y: 0, w: 640, h: 800 } : { x: 0, y: 0, w: 390, h: 844 }
    const fitted = html => '<div class="mirror"><div class="fit" style="width:' + full.w + 'px;height:' + full.h + 'px">' + html + '</div></div>', dusk = html => comic ? '' : '<div class="dusk">' + fitted(html) + '</div>'
    this.film ??= new Film(() => this.draw())
    const right = comic ? panel(i, pad() ? p + 1 : p) : printed(pad() ? (n + 1) % 10 : n, i), left = comic ? panel(i, p) : printed(n, i, 1)
    // Only leaves that exist: near the start of an issue there is one page to turn, or none.
    const faces = comic ? [3, 2, 1].map(k => pad() ? p - 2 * k + 1 : p - k).filter(x => x > 1 || pad() && x === p - 1).map((x, k, all) => [x > 1 ? panel(i, x) : panel(i, 2), pad() && k === all.length - 1 ? left : panel(i, x + 1)])
      : [[titlePage(i), ''], [printed((n + 8) % 10, i), ''], [printed((n + 9) % 10, i), pad() ? left : '']]
    const vol = '<div class="vol' + (comic ? ' thinY' : '') + (rtl ? ' rtlY' : '') + '" style="' + toneStyle(i) + '"><i class="ground"></i><i class="board"></i><i class="edgeR"></i><i class="edgeB"></i><div class="sheetR">' + fitted(right) + dusk(right) + '<i class="dark"></i></div>'
      + [...faces].reverse().map(([a, b]) => '<div class="leaf"><div class="recto">' + fitted(a) + '<i class="dark"></i></div><div class="verso">' + (b ? fitted(b) + dusk(b) : '') + '<i class="dark"></i></div></div>').join('')
      + '<div class="jacket"><div class="recto">' + cover(i) + '</div><div class="verso"><i class="dark"></i></div></div></div>'
    this.stage = el('<div class="flight">' + (src.win ? '<div class="sea">' + field(i) + '</div>' : '') + (comic ? '<i class="void"></i>' : '') + vol + '</div>')
    device().append(this.stage)
    const cw = pad() ? 268 : 224, ch = cw * 1.5
    Object.assign(this.now, {
      vol: $('.vol', this.stage), void: $('.void', this.stage), sea: $('.sea', this.stage), leaves: $$('.leaf', this.stage).reverse(), jacket: $('.jacket', this.stage), sheet: $('.sheetR', this.stage), ground: $('.ground', this.stage), board: $('.board', this.stage),
      from: src.box(), held: { x: (w - cw) / 2 + (pad() ? cw * .16 : 26) * (rtl ? -1 : 1), y: (h - ch) / 2 - (pad() ? 0 : 14), w: cw, h: ch }, full
    })
    src.hide(true)
  },
  draw() {
    const f = this.now
    if (!f?.vol) return
    const o = this.film.x, lift = sway(o, ...BEAT.lift), open = sway(o, ...BEAT.open), read = sway(o, ...BEAT.read)
    const b = mixBox(mixBox(f.from, f.held, lift), f.full, read), arch = Math.sin(Math.PI * unit(o / .52)), thick = (f.comic ? Math.min(14, 2 + B(f.i).pages / 14) : 15) * lift * (1 - read) + 2 * (1 - read), way = f.rtl ? -1 : 1
    f.src.away(ramp(o, 0, .36))
    f.vol.style.width = px(b.w)
    f.vol.style.height = px(b.h)
    f.vol.style.transform = move(b.x, b.y - 10 * arch) + ' rotateX(' + (7 * arch * (1 - read)).toFixed(2) + 'deg) rotateY(' + (-19 * way * arch * (1 - read)).toFixed(2) + 'deg)' + (f.rtl ? ' scaleX(-1)' : '')
    f.vol.style.setProperty('--z', (b.w / f.full.w).toFixed(4))
    f.vol.style.setProperty('--thick', px(thick))
    f.vol.style.setProperty('--dusk', ramp(read, .12, .97).toFixed(4))
    f.vol.style.setProperty('--round', px(5 * (1 - read)))
    f.ground.style.opacity = ramp(lift, 0, .7) * (1 - ramp(read, .5, 1))
    f.board.style.opacity = 1 - ramp(read, .1, .5)
    const turn = (node, a, z) => { node.style.transform = 'rotateY(' + (-a).toFixed(2) + 'deg) translateZ(' + z + 'px)'; node.style.setProperty('--turn', Math.sin(unit(a / 180) * Math.PI).toFixed(3)); node.style.visibility = !pad() && a > 176 && read > .9 ? 'hidden' : '' }
    turn(f.jacket, 179 * open, 2)
    const angles = f.leaves.map((leaf, k) => { const a = 178.6 * sway(o, ...BEAT.leaf(k)); turn(leaf, a, 1.4 - k * .4); return a })
    if (f.void) f.void.style.opacity = ramp(read, .02, .8)
    f.sheet.style.setProperty('--turn', (Math.cos(unit((angles.at(-1) ?? 179 * open) / 180) * Math.PI) * .5 + .5).toFixed(3))
    if (f.sea) {
      const { w, h } = screen(), r = f.src.win(), g = swell(o, .02, .42)
      f.sea.style.opacity = ramp(o, 0, .08)
      f.sea.style.clipPath = 'inset(' + [r.y * (1 - g), (w - r.x - r.w) * (1 - g), (h - r.y - r.h) * (1 - g), r.x * (1 - g)].map(px).join(' ') + ' round ' + px(28 * (1 - g)) + ')'
    }
  },
  /** The page fills the screen: hand over to the real one. */
  arrive() {
    this.stage?.remove()
    this.stage = null
    this.now.vol = null
    if (!this.reader) this.pages()
    this.reader.style.visibility = ''
    this.bars = after(still ? 0 : 60, () => this.reader?.classList.add('barsY'))
    $('button', this.reader).focus({ preventScroll: true })
  },
  pages() {
    const { i, comic, rtl } = this.now, s = B(B(i).parent), dir = rtl ? -1 : 1, last = B(i).pages, spread = n => comic ? panels(i, n) : '<div class="pg">' + (pad() ? printed(n, i, 1) + printed((n + 1) % 10, i) : printed(n, i)) + '</div>'
    this.reader = el('<section class="reader' + (comic ? ' comicY' : '') + (rtl ? ' rtlY' : '') + '" aria-label="' + B(i).title + '"><div class="pgs"></div><header>' + round('left', 'Back', 'shut') + '<div><b>' + (s || B(i)).title + '</b><small></small></div>' + (comic ? '<i class="round"></i>' : '<button class="round" data-act="text" aria-label="Text size" aria-expanded="false">Aa</button>') + '</header><footer><span></span>' + line(percentOf(i)) + '<em></em></footer><div class="sizes" role="group" aria-label="Text size"><button data-act="smaller" aria-label="Smaller text">A</button><i></i><button data-act="larger" aria-label="Larger text">A</button></div></section>')
    device().append(this.reader)
    const pgs = $('.pgs', this.reader), step = pad() ? 2 : 1
    const fill = () => {
      const n = this.chapter, at = Math.max(1, Math.min(last, comic && pad() ? this.page + 1 : this.page)), share = Math.round(at / last * 100) + '%'
      pgs.innerHTML = (comic ? [this.page + step, this.page, this.page - step] : [(n + step) % 10, n, (n + 10 - step) % 10]).map(spread).join('')
      for (const [k, x] of [...pgs.children].entries()) x.inert = k !== 1
      this.flip.x = this.flip.goal = 0
      drawFlip(0)
      $('header small', this.reader).textContent = comic ? s ? issueName(i) + ' of ' + s.issues.length : B(i).author : 'Chapter ' + (n + 1) + ' · ' + chapters[n]
      $('footer span', this.reader).textContent = share
      $('footer em', this.reader).textContent = (comic && pad() && this.page && this.page < last ? this.page + '–' : '') + at + ' / ' + last
      $('footer .line i', this.reader).style.width = share
    }
    // Next: this page slides off the one below. Back: the last one slides in over it.
    const drawFlip = t => {
      const [next, page, before] = pgs.children, w = screen().w
      page.style.transform = 'translateX(' + px(Math.min(0, t) * w * dir) + ')'
      next.style.transform = 'translateX(' + px((1 + Math.max(-1, Math.min(0, t))) * w * .24 * dir) + ')'
      before.style.transform = 'translateX(' + px(((-1 + Math.max(0, t)) * w - (t > 0 ? 0 : 40)) * dir) + ')'
      next.style.visibility = t < 0 ? '' : 'hidden'
      before.style.visibility = t > 0 ? '' : 'hidden'
      next.style.setProperty('--dim', (.4 * (1 + Math.max(-1, Math.min(0, t)))).toFixed(3))
      page.style.setProperty('--dim', (.4 * Math.max(0, t)).toFixed(3))
    }
    this.flip = new Spring(0, drawFlip, { z: 1, k: 190 })
    this.turn = (way, v) => {
      cancel(this.bars)
      this.reader.classList.remove('barsY', 'sizesY')
      // A comic has a first page and, after the last one, a way on to the next issue.
      if (comic && (way < 0 ? this.page - step < (pad() ? 0 : 1) : this.page > last)) return still ? 0 : this.flip.to(0, { v: v ? v * .3 : -way * 1.4 })
      const end = () => {
        if (comic) {
          this.page += way * step
          if (this.page > last) { if (B(i).percent !== 100) State.put(i, 100); this.now.over = true } else if (!this.now.over) State.turned(i, Math.max(1, Math.min(last, this.page + step - 1)))
          drawAhead()
        } else {
          this.chapter = (this.chapter + way * step + 10) % 10
          this.page = Math.max(1, Math.min(last, this.page + way * step * 7))
          State.turned(i, this.page)
        }
        fill()
        if (still) fade(pgs, 0, 1)
      }
      if (moving.has(this.flip)) { moving.delete(this.flip); this.flip.done?.() }
      if (still) return end()
      this.flip.to(-way, { v, done: end })
    }
    const drawAhead = () => { const list = [2, 3, -2].map(k => this.page + k * step).flatMap(n => pad() ? [n, n + 1] : [n]); const one = () => { if (list.length && this.now) { comicPage(i, list.shift()); setTimeout(one, 40) } }; setTimeout(one, 80) }
    fill()
    comic ? drawAhead() : this.text(0)
    let edge = false
    // Past the first and the last page the finger meets resistance.
    const held = t => comic && (t > 0 && this.page - step < (pad() ? 0 : 1) || t < 0 && this.page > last) ? t * .18 : t
    swipe(this.reader, {
      can: e => !still && !e.target.closest('button'),
      begin: e => { edge = e.type !== 'wheel' && toDevice(e).x < 28; if (edge) this.grab() },
      move: d => edge ? this.film.set(1 - unit(d / 620) * .72) : this.flip.set(held(Math.max(-1, Math.min(1, d * dir / screen().w)))),
      end: (d, v) => {
        if (edge) return d > 90 || v > 500 ? this.shut() : this.film.play(1, TEMPO.ms, () => this.arrive())
        d *= dir
        v *= dir
        const w = screen().w, way = v < -300 || d < -w * .3 && v < 200 ? 1 : v > 300 || d > w * .3 && v > -200 ? -1 : 0
        way ? this.turn(way, v / w) : this.flip.to(0, { v: v / w })
      }
    })
    this.reader.addEventListener('click', e => {
      if (e.target.closest('button,.reader>header,.reader>footer,.sizes')) return
      const x0 = toDevice(e).x / screen().w, x = rtl ? 1 - x0 : x0
      x > .72 ? this.turn(1) : x < .28 ? this.turn(-1) : this.reader.classList.toggle('barsY')
    })
  },
  /** The text really changes its size, also on the page of the opening book. */
  text(by) {
    const sizes = [.86, 1, 1.14, 1.3], k = Math.max(0, Math.min(3, sizes.indexOf(State.size) + by))
    State.size = sizes[k]
    device().style.setProperty('--text', State.size)
    $('.sizes i', this.reader).innerHTML = sizes.map((_, n) => '<u class="' + (n <= k ? 'on' : '') + '"></u>').join('')
    $('[data-act=smaller]', this.reader).disabled = !k
    $('[data-act=larger]', this.reader).disabled = k === 3
  },
  /** The next issue lies after the last page: it slides in like one more page. */
  next() {
    const { i, rtl, src } = this.now, s = B(B(i).parent), next = s.issues[s.issues.indexOf(i) + 1], old = this.reader
    src.back?.(i)
    this.place(next)
    this.page = pad() ? 0 : 1
    this.reader = null
    this.pages()
    State.turned(next, 1)
    const now = this.reader, done = () => { old.remove(); if (this.reader === now) now.classList.add('barsY') }
    $('button', now).focus({ preventScroll: true })
    if (still) return fade(now, 0, 1).then(done)
    now.animate([{ transform: 'translateX(' + (rtl ? -100 : 100) + '%)' }, { transform: 'none' }], { duration: 480, easing: 'cubic-bezier(.22,.8,.2,1)' }).finished.then(done, done)
  },
  /** Take the open book back into the hand, from the page that is open now. */
  grab() {
    this.reader.classList.remove('barsY', 'sizesY')
    this.build()
    this.film.set(1)
    this.reader.style.visibility = 'hidden'
  },
  shut() {
    if (!this.now) return
    const back = () => {
      const { src, i } = this.now
      this.stage?.remove()
      this.reader?.remove()
      this.stage = this.reader = this.now = null
      src.hide(false)
      src.away(0)
      src.back?.(i)
      guard()
      src.focus?.()
    }
    // The page below belongs to an issue that is finished by now: no cover there to go back to.
    const other = this.now.src.of && this.now.src.of !== this.now.i
    if (still || other) { const r = this.reader; device().append(r); fade(r, 1, 0).then(back); return }
    if (!this.now.vol) this.grab()
    this.film.play(-1, TEMPO.ms * TEMPO.back, back)
  }
}
