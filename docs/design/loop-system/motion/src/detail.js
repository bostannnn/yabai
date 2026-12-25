// ---- Book details ------------------------------------------------------------------------------
// The cover flies out of the page into a pocket: the sheet with the text comes up over its lower edge.
const SIDE = { x: 836, y: 12, w: 432, h: 776 }

class Detail extends Layer {
  constructor(i, from) {
    const W = pad() ? SIDE : { x: 0, y: 0, ...screen() }
    super('detail', el('<section class="layer detail" role="dialog" aria-label="' + B(i).title + '"><div class="outside" data-act="back"></div><div class="face win"></div><div class="fly">' + cover(i, 'big') + '</div></section>'))
    const cw = pad() ? 176 : 200
    this.i = i
    this.W = W
    this.from = from
    this.face = $('.win', this.node)
    Object.assign(this.face.style, { left: px(W.x), top: px(W.y), width: px(W.w), height: px(W.h) })
    this.big = { x: (W.w - cw) / 2, y: pad() ? 54 : 88, w: cw, h: cw * 1.5 }
    this.fold = new Fold({
      w: W.w, h: W.h, hero: this.big.y + this.big.h - 38, bar: pad() ? 84 : 106, ids: [i], cover: this.big, small: pad() ? { x: 24, y: 18, w: 32, h: 48 } : { x: 20, y: 49, w: 34, h: 51 },
      say: () => '', tell: () => '<b>' + B(i).title + '</b>' + line(percentOf(i)), tools: '<span class="grow"></span>' + round('close', 'Close', 'back'), front: this.text(i)
    })
    this.face.append(this.fold.node, el('<div class="cta"><button class="go" data-act="read" data-id="' + i + '">' + icon('book', 20) + '<span>' + (B(i).percent === 100 ? 'Read again' : B(i).percent ? 'Continue · page ' + pageOf(i) : 'Start reading') + '</span>' + icon('arrow', 20) + '</button></div>'))
    this.copy = $('.fly .cov', this.node)
    this.copy.style.width = px(this.big.w)
    this.copy.style.height = px(this.big.h)
    this.fold.drawn = (p, o) => { $('.cta', this.node).style.transform = 'translateY(' + px(120 * o + this.fold.lift * .5) + ')' }
    if (!still) drag(this.fold.node, {
      axis: pad() ? 'x' : 'y', can: (e, d) => this.fold.roll.scrollTop < 1 && (d === undefined || d > 0) && !Reading.now,
      begin: () => { this.fold.roll.dataset.held = 1; this.aim() },
      move: d => this.p.set(1 - Math.max(0, d) / (pad() ? 520 : 640)),
      end: (d, v) => { delete this.fold.roll.dataset.held; d > 120 || v > 600 ? this.hide(-Math.max(0, v) / 640, PAGE) : this.p.to(1, { v: -v / 640, spec: PAGE, done: () => this.shown() }) }
    })
  }
  text(i) {
    const b = B(i), also = books.filter(x => x.id !== i && (b.series && x.series === b.series || x.author === b.author)).map(x => x.id).concat([31, 13, 19, 9]).filter((x, k, a) => x !== i && a.indexOf(x) === k).slice(0, 5)
    return '<div class="about"><small>' + b.format + ' · ' + b.pages + ' pages</small><h2>' + b.title + '</h2><p class="by">' + b.author + (b.series ? '<span>' + b.series + ' · ' + b.part + '</span>' : '') + '</p>'
      + (b.percent ? '<div class="facts"><b>' + percentOf(i) + '%</b><span>' + (b.percent === 100 ? 'Finished' : 'Read yesterday') + '</span></div>' + line(percentOf(i), 'thick') : '')
      + '<div class="acts"><button data-act="none">' + icon('done') + 'Mark finished</button><button data-act="none">' + icon('down') + 'Download</button><button data-act="addlist">' + icon('add') + 'Add to list</button></div>'
      + '<h3>About</h3><p class="story">' + (ABOUT[i] || 'A quiet book about a loud year, told in letters, lists and one very long train journey. The last chapter begins where the first one refused to.') + '</p><h3>More like this</h3><div class="row">' + also.map(tile).join('') + '</div></div>'
  }
  /** Look again where the cover belongs: the page may have moved since. */
  aim() {
    const n = this.home?.()
    this.from = n ? box(n) : null
    this.tile?.classList.remove('gone')
    this.tile = n || null
    this.tile?.classList.add('gone')
  }
  ready() { this.aim(); this.fold.node.classList.add('waitsY') }
  shown() { this.copy.parentNode.style.visibility = 'hidden'; this.fold.node.classList.remove('waitsY') }
  going() {
    this.fold.node.classList.add('waitsY')
    if (!this.p || this.p.x === 1 || this.p.x === undefined) this.aim()
  }
  left() { this.tile?.classList.remove('gone') }
  paint(p) {
    const { W, big, fold } = this, f = this.from, flying = p !== 1, side = pad()
    this.copy.parentNode.style.visibility = flying && f ? '' : 'hidden'
    fold.node.classList.toggle('waitsY', flying && !!f)
    fold.lift = (1 - ramp(p, .18, 1)) * (W.h - fold.edge + 30)
    fold.draw()
    if (side || !f) {
      this.own = side ? 'translateX(' + px((1 - p) * (W.w + 30)) + ')' : 'translateY(' + px((1 - p) * W.h) + ')'
      this.face.style.clipPath = side ? '' : 'inset(0 round 46px)'
    } else {
      // The page opens out of the cover's own edges.
      const full = { x: 0, y: 0, w: W.w, h: W.h }, w = mixBox(f, full, p), r = mix(5, 46, unit(p * 2.5))
      this.own = ''
      this.face.style.clipPath = p === 1 ? '' : 'inset(' + [w.y, W.w - w.x - w.w, W.h - w.y - w.h, w.x].map(px).join(' ') + ' round ' + px(r) + ')'
    }
    this.face.style.transform = ((this.own || '') + ' ' + (this.behind || '')).trim()
    if (!f || !flying) return
    const at = this.fold.reel.front(), to = { x: W.x + at.x, y: W.y + at.y, w: at.w, h: at.h }, b = mixBox(f, to, p)
    b.y -= Math.sin(unit(p) * Math.PI) * 22
    this.copy.style.transform = move(b.x, b.y, b.w / big.w)
    // Slides into the pocket: whatever is below the sheet's edge is behind the sheet.
    const under = Math.max(0, b.y + b.h - (W.y + fold.edge + fold.lift)) * ramp(p, side ? .7 : .3, side ? .98 : .7)
    this.copy.style.clipPath = 'inset(-60px -60px ' + (under ? px(under * big.w / b.w) : '-60px') + ' -60px)'
  }
  source() {
    const { fold, W } = this
    return {
      box: () => { const b = fold.reel.front(); return { ...b, x: b.x + W.x, y: b.y + W.y } }, hide: yes => $('.reel .cov', fold.node).classList.toggle('gone', yes),
      away: o => { fold.out = o; fold.draw() }, win: pad() ? () => W : null, focus: () => $('.go', this.node)?.focus({ preventScroll: true }),
      back: i => { Library.refresh(i); $('.go span', this.node).textContent = 'Continue · page ' + pageOf(i) }
    }
  }
}
function openDetail(i, button) {
  const d = new Detail(i)
  const host = button.closest('.page,.layer')
  d.home = () => {
    const all = $$('.cov[data-book="' + i + '"]', host).filter(n => !n.closest('.reel,.fly') && n.getClientRects().length)
    return all.find(n => { const b = box(n); return b.x > -b.w / 2 && b.x < screen().w - b.w / 2 && b.y > 40 - b.h / 2 && b.y < screen().h - b.h / 3 }) || null
  }
  d.show(PAGE)
}
