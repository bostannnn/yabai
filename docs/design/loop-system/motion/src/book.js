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
const fitted = html => '<div class="fit" style="width:' + (pad() ? 640 : 390) + 'px;height:' + screen().h + 'px">' + html + '</div>'

const Reading = {
  now: null, film: null, reader: null, chapter: 4, page: 1,

  /** src: box() of the cover at rest, hide(yes), away(share), and `win` when it sits in a side panel. */
  open(i, src) {
    if (this.now) { if (this.now.i === i && this.film.way < 0) this.film.play(1, TEMPO.ms, () => this.arrive()); return }
    // A finished book starts again from its first page.
    this.page = B(i).percent === 100 ? 1 : pageOf(i)
    this.chapter = chapterAt(this.page, i)
    this.now = { i, src }
    guard()
    if (still) { this.arrive(); return void fade(this.reader, 0, 1) }
    this.build()
    this.film.set(0)
    this.film.play(1, TEMPO.ms, () => this.arrive())
  },
  build() {
    const { i, src } = this.now, n = this.chapter, { w, h } = screen()
    this.film ??= new Film(() => this.draw())
    const right = printed(pad() ? (n + 1) % 10 : n, i), left = printed(n, i, 1)
    const faces = [
      [titlePage(i), ''], [printed((n + 8) % 10, i), ''], [printed((n + 9) % 10, i), pad() ? left : '']
    ]
    const vol = '<div class="vol" style="' + toneStyle(i) + '"><i class="ground"></i><i class="board"></i><i class="edgeR"></i><i class="edgeB"></i><div class="sheetR">' + fitted(right) + '<div class="dusk">' + fitted(right) + '</div><i class="dark"></i></div>'
      + [2, 1, 0].map(k => '<div class="leaf"><div class="recto">' + fitted(faces[k][0]) + '<i class="dark"></i></div><div class="verso">' + (faces[k][1] ? fitted(faces[k][1]) + '<div class="dusk">' + fitted(faces[k][1]) + '</div>' : '') + '<i class="dark"></i></div></div>').join('')
      + '<div class="jacket"><div class="recto">' + cover(i) + '</div><div class="verso"><i class="dark"></i></div></div></div>'
    this.stage = el('<div class="flight">' + (src.win ? '<div class="sea">' + field(i) + '</div>' : '') + vol + '</div>')
    device().append(this.stage)
    const cw = pad() ? 268 : 224, ch = cw * 1.5
    Object.assign(this.now, {
      vol: $('.vol', this.stage), sea: $('.sea', this.stage), leaves: $$('.leaf', this.stage).reverse(), jacket: $('.jacket', this.stage), sheet: $('.sheetR', this.stage), ground: $('.ground', this.stage), board: $('.board', this.stage),
      from: src.box(), held: { x: (w - cw) / 2 + (pad() ? cw * .16 : 26), y: (h - ch) / 2 - (pad() ? 0 : 14), w: cw, h: ch }, full: pad() ? { x: 640, y: 0, w: 640, h: 800 } : { x: 0, y: 0, w: 390, h: 844 }
    })
    src.hide(true)
  },
  draw() {
    const f = this.now
    if (!f?.vol) return
    const o = this.film.x, lift = sway(o, ...BEAT.lift), open = sway(o, ...BEAT.open), read = sway(o, ...BEAT.read)
    const b = mixBox(mixBox(f.from, f.held, lift), f.full, read), arch = Math.sin(Math.PI * unit(o / .52)), thick = 15 * lift * (1 - read) + 2 * (1 - read)
    f.src.away(ramp(o, 0, .36))
    f.vol.style.width = px(b.w)
    f.vol.style.height = px(b.h)
    f.vol.style.transform = move(b.x, b.y - 10 * arch) + ' rotateX(' + (7 * arch * (1 - read)).toFixed(2) + 'deg) rotateY(' + (-19 * arch * (1 - read)).toFixed(2) + 'deg)'
    f.vol.style.setProperty('--z', (b.w / (pad() ? 640 : 390)).toFixed(4))
    f.vol.style.setProperty('--thick', px(thick))
    f.vol.style.setProperty('--dusk', ramp(read, .12, .97).toFixed(4))
    f.vol.style.setProperty('--round', px(5 * (1 - read)))
    f.ground.style.opacity = ramp(lift, 0, .7) * (1 - ramp(read, .5, 1))
    f.board.style.opacity = 1 - ramp(read, .1, .5)
    const turn = (node, a, z) => { node.style.transform = 'rotateY(' + (-a).toFixed(2) + 'deg) translateZ(' + z + 'px)'; node.style.setProperty('--turn', Math.sin(unit(a / 180) * Math.PI).toFixed(3)); node.style.visibility = !pad() && a > 176 && read > .9 ? 'hidden' : '' }
    turn(f.jacket, 179 * open, 2)
    const angles = f.leaves.map((leaf, k) => { const a = 178.6 * sway(o, ...BEAT.leaf(k)); turn(leaf, a, 1.4 - k * .4); return a })
    f.sheet.style.setProperty('--turn', (Math.cos(unit(angles.at(-1) / 180) * Math.PI) * .5 + .5).toFixed(3))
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
    const { i } = this.now, spread = n => '<div class="pg">' + (pad() ? printed(n, i, 1) + printed((n + 1) % 10, i) : printed(n, i)) + '</div>'
    this.reader = el('<section class="reader" aria-label="' + B(i).title + '"><div class="pgs"></div><header>' + round('left', 'Back', 'shut') + '<div><b>' + B(i).title + '</b><small></small></div><button class="round" data-act="text" aria-label="Text size" aria-expanded="false">Aa</button></header><footer><span></span>' + line(percentOf(i)) + '<em></em></footer><div class="sizes" role="group" aria-label="Text size"><button data-act="smaller" aria-label="Smaller text">A</button><i></i><button data-act="larger" aria-label="Larger text">A</button></div></section>')
    device().append(this.reader)
    const pgs = $('.pgs', this.reader), step = pad() ? 2 : 1
    const fill = () => {
      const n = this.chapter, share = Math.round(this.page / B(i).pages * 100) + '%'
      pgs.innerHTML = [(n + step) % 10, n, (n + 10 - step) % 10].map(spread).join('')
      this.flip.x = this.flip.goal = 0
      drawFlip(0)
      $('header small', this.reader).textContent = 'Chapter ' + (n + 1) + ' · ' + chapters[n]
      $('footer span', this.reader).textContent = share
      $('footer em', this.reader).textContent = this.page + ' / ' + B(i).pages
      $('footer .line i', this.reader).style.width = share
    }
    // Next: this page slides off the one below. Back: the last one slides in over it.
    const drawFlip = t => {
      const [next, page, last] = pgs.children, w = screen().w
      page.style.transform = 'translateX(' + px(Math.min(0, t) * w) + ')'
      next.style.transform = 'translateX(' + px((1 + Math.max(-1, Math.min(0, t))) * w * .24) + ')'
      last.style.transform = 'translateX(' + px((-1 + Math.max(0, t)) * w - (t > 0 ? 0 : 40)) + ')'
      next.style.visibility = t < 0 ? '' : 'hidden'
      last.style.visibility = t > 0 ? '' : 'hidden'
      next.style.setProperty('--dim', (.4 * (1 + Math.max(-1, Math.min(0, t)))).toFixed(3))
      page.style.setProperty('--dim', (.4 * Math.max(0, t)).toFixed(3))
    }
    this.flip = new Spring(0, drawFlip, { z: 1, k: 190 })
    this.turn = (way, v) => {
      cancel(this.bars)
      this.reader.classList.remove('barsY', 'sizesY')
      const end = () => {
        this.chapter = (this.chapter + way * step + 10) % 10
        this.page = Math.max(1, Math.min(B(i).pages, this.page + way * step * 7))
        State.turned(i, this.page)
        fill()
        if (still) fade(pgs, 0, 1)
      }
      if (moving.has(this.flip)) { moving.delete(this.flip); this.flip.done?.() }
      if (still) return end()
      this.flip.to(-way, { v, done: end })
    }
    fill()
    this.text(0)
    let edge = false
    swipe(this.reader, {
      can: e => !still && !e.target.closest('button'),
      begin: e => { edge = e.type !== 'wheel' && toDevice(e).x < 28; if (edge) this.grab() },
      move: d => edge ? this.film.set(1 - unit(d / 620) * .72) : this.flip.set(Math.max(-1, Math.min(1, d / screen().w))),
      end: (d, v) => {
        if (edge) return d > 90 || v > 500 ? this.shut() : this.film.play(1, TEMPO.ms, () => this.arrive())
        const w = screen().w, way = v < -300 || d < -w * .3 && v < 200 ? 1 : v > 300 || d > w * .3 && v > -200 ? -1 : 0
        way ? this.turn(way, v / w) : this.flip.to(0, { v: v / w })
      }
    })
    this.reader.addEventListener('click', e => {
      if (e.target.closest('button,.reader>header,.reader>footer,.sizes')) return
      const x = toDevice(e).x / screen().w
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
    if (still) { const r = this.reader; device().append(r); fade(r, 1, 0).then(back); return }
    if (!this.now.vol) this.grab()
    this.film.play(-1, TEMPO.ms * TEMPO.back, back)
  }
}
