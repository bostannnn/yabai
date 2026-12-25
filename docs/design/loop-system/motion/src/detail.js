// ---- Book details ------------------------------------------------------------------------------
// The cover flies out of the page into a pocket: the sheet with the text comes up over its lower edge.
const SIDE = { x: 836, y: 12, w: 432, h: 776 }

class Detail extends Layer {
  constructor(i) {
    const W = pad() ? SIDE : { x: 0, y: 0, ...screen() }
    super('detail', el('<section class="layer detail" role="dialog" aria-label="' + B(i).title + '"><div class="outside" data-act="back"></div><div class="face win"></div><div class="fly">' + cover(i, 'big') + '</div></section>'))
    const cw = pad() ? 176 : 200
    this.i = i
    this.W = W
    this.face = $('.win', this.node)
    Object.assign(this.face.style, { left: px(W.x), top: px(W.y), width: px(W.w), height: px(W.h) })
    this.big = { x: (W.w - cw) / 2, y: pad() ? 54 : 88, w: cw, h: cw * 1.5 }
    this.fold = new Fold({
      w: W.w, h: W.h, hero: this.big.y + this.big.h - 38, bar: pad() ? 84 : 106, cover: this.big, small: pad() ? { x: 24, y: 18, w: 32, h: 48 } : { x: 20, y: 49, w: 34, h: 51 },
      shelves: [{ ids: () => [i], say: () => '', tell: () => '<b>' + B(i).title + '</b>' + (B(i).percent ? line(percentOf(i)) : '<small>' + B(i).author + '</small>') }], tools: '<span class="grow"></span>' + round('close', 'Close', 'back'), front: this.text(i)
    })
    this.face.append(this.fold.node, el('<div class="cta"><button class="go" data-act="read" data-id="' + i + '">' + icon('book', 20) + '<span></span>' + icon('arrow', 20) + '</button></div>'))
    this.mark(i)
    new Roll($('.about .row', this.node), { axis: 'x' })
    this.copy = $('.fly .cov', this.node)
    this.copy.style.width = px(this.big.w)
    this.copy.style.height = px(this.big.h)
    this.fold.drawn = (p, o) => { $('.cta', this.node).style.transform = 'translateY(' + px(130 * Math.max(o, 1 - ramp(this.p?.x ?? 0, .4, .9))) + ')' }
    if (!still) drag(this.fold.node, {
      axis: pad() ? 'x' : 'y', can: (e, d) => (pad() ? !e.target.closest('.row') : this.fold.roller.y < 1) && (d === undefined || d > 0) && !Reading.now,
      begin: () => { this.fold.roller.held = true; this.aim() },
      move: d => this.p.set(1 - Math.max(0, d) / (pad() ? 520 : 640)),
      end: (d, v) => { this.fold.roller.held = false; d > 120 || v > 600 ? this.hide(-Math.max(0, v) / 640, PAGE) : this.p.to(1, { v: -v / 640, spec: PAGE, done: () => this.settled() }) }
    })
  }
  text(i) {
    const b = B(i), s = B(b.parent), at = s?.issues.indexOf(i), more = s ? [...s.issues.slice(at + 1), ...s.issues.slice(0, at)].slice(0, 6) : books.filter(x => x.id !== i && !x.parent && x.author === b.author).map(x => x.id).concat(onKavita(i) ? [12, 7, 36, 8, 24] : [31, 13, 19, 9]).filter((x, k, a) => x !== i && a.indexOf(x) === k).slice(0, 5)
    return '<div class="about"><small>' + b.format + ' · ' + b.pages + ' pages</small><h2>' + b.title + '</h2><p class="by">' + b.author + (s ? '<span>' + issueName(i) + ' of ' + s.issues.length + '</span>' : b.series ? '<span>' + b.series + ' · ' + b.part + '</span>' : '') + '</p><div class="state"></div>'
      + '<div class="acts"><button data-act="finish"></button><button data-act="download"></button><button data-act="addlist">' + icon('add') + 'Add to list</button></div>'
      + '<h3>About</h3><p class="story">' + (b.about || ABOUT[i] || s?.about || 'A quiet book about a loud year, told in letters, lists and one very long train journey. The last chapter begins where the first one refused to.') + '</p><h3>' + (s ? 'In this series' : 'More like this') + '</h3><div class="row">' + more.map(x => tile(x, s ? inIssue : inTile)).join('') + '</div></div>'
  }
  /** Everything here that a button can change. */
  mark(i) {
    if (i !== this.i) return
    const b = B(i), here = State.device.has(i), [finish, load] = $$('.acts button', this.node), was = $('.state .line i', this.node)?.style.width
    $('.state', this.node).innerHTML = !b.percent ? '' : '<div class="facts"><b>' + percentOf(i) + '%</b><span>' + (b.percent === 100 ? when(i) : 'Page ' + pageOf(i) + ' of ' + b.pages) + '</span></div>' + line(percentOf(i), 'thick')
    const bar = $('.state .line i', this.node)
    if (!still && was && bar && was !== bar.style.width) bar.animate([{ width: was }, { width: bar.style.width }], { duration: 700, easing: 'cubic-bezier(.3,0,.2,1)' })
    finish.innerHTML = icon('done') + (b.percent === 100 ? 'Finished' : 'Mark finished')
    finish.setAttribute('aria-pressed', b.percent === 100)
    if (!this.load) load.innerHTML = here ? icon('check') + 'Downloaded' : icon('down') + 'Download'
    load.setAttribute('aria-pressed', here)
    $('.go span', this.node).textContent = b.percent === 100 ? 'Read again' : b.percent ? 'Continue · page ' + pageOf(i) : 'Start reading'
  }
  /** The ring fills while the book comes to the device. */
  download() {
    const { i } = this, b = $$('.acts button', this.node)[1]
    if (this.load) { moving.delete(this.load); this.load = null; return this.mark(i) }
    if (State.device.has(i)) { State.device.delete(i); return changed(i) }
    b.innerHTML = '<svg class="ring" aria-hidden="true" width="21" height="21" viewBox="0 0 24 24"><circle cx="12" cy="12" r="9.5"/><circle cx="12" cy="12" r="9.5" pathLength="100"/></svg>Cancel'
    const ring = $$('circle', b)[1]
    let t = 0
    moving.add(this.load = { step: ms => {
      t += ms / 1700
      ring.style.strokeDashoffset = 100 - 100 * unit(t)
      if (t < 1) return
      moving.delete(this.load)
      this.load = null
      State.device.add(i)
      changed(i)
    } })
  }
  /** Look again where the cover belongs: the page may have moved since. */
  aim() {
    this.tile?.classList.remove('gone')
    atRest(this, () => { this.tile = this.home?.() || null; this.from = this.tile ? box(this.tile) : null })
    this.tile?.classList.add('gone')
  }
  ready() { this.aim(); this.fold.node.classList.add('waitsY') }
  settled() { warm(this.i); this.copy.parentNode.style.visibility = 'hidden'; this.fold.node.classList.remove('waitsY') }
  going() {
    this.fold.node.classList.add('waitsY')
    if (this.p.x === 1) this.aim()
  }
  left() { this.tile?.classList.remove('gone'); if (this.load) moving.delete(this.load) }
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
      of: this.i, box: () => { const b = fold.reel.front(); return { ...b, x: b.x + W.x, y: b.y + W.y } }, hide: yes => $('.reel .cov', fold.node).classList.toggle('gone', yes),
      away: o => { fold.out = o; fold.draw() }, win: pad() ? () => W : null, focus: () => $('.go', this.node)?.focus({ preventScroll: true }), back: changed
    }
  }
}
function openDetail(i, button) {
  const d = new Detail(i), host = button.closest('.page,.layer'), reel = button.closest('.reel')
  d.home = () => {
    if (reel) return $$('.reel .front', host).find(n => +n.dataset.book === i && getComputedStyle(n).visibility !== 'hidden') || null
    const all = $$('.cov[data-book="' + i + '"]', host).filter(n => !n.closest('.reel,.fly') && n.getClientRects().length)
    return all.find(n => { const b = box(n); return b.x > -b.w / 2 && b.x < screen().w - b.w / 2 && b.y > 40 - b.h / 2 && b.y < screen().h - b.h / 3 }) || null
  }
  d.show(PAGE)
}
