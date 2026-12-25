// ---- What lies on what -------------------------------------------------------------------------
const SHEET = { z: .94, k: 112 }, PAGE = { z: 1, k: 78 }, MENU = { z: .82, k: 420 }
const DIM = .22
const layers = []
const topLayer = () => layers.filter(l => !l.leaving).at(-1)

/** Anything that comes in over the page. p is how far it is in; a finger can hold p anywhere. */
class Layer {
  constructor(kind, node) {
    this.kind = kind
    this.node = node
    this.p = new Spring(0, () => { this.paint(this.p.x); settleBack() }, SHEET)
  }
  show(spec = SHEET) {
    this.asked = document.activeElement
    $('.stack').append(this.node)
    layers.push(this)
    this.ready?.()
    this.paint(0)
    if (still) { this.p.x = this.p.goal = 1; this.paint(1); settleBack(); this.shown?.(); fade(this.node, 0, 1) } else this.p.to(1, { spec, done: () => this.shown?.() })
    guard()
    const first = this.face || $('button', this.node)
    if (this.face) this.face.tabIndex = -1
    first?.focus({ preventScroll: true })
    return this
  }
  hide(v, spec) {
    if (this.leaving) return
    this.leaving = true
    this.going?.()
    guard()
    if (this.asked?.isConnected) this.asked.focus({ preventScroll: true })
    if (still) { this.p.x = 0; settleBack(); return fade(this.node, 1, 0).then(() => this.gone()) }
    this.p.to(0, { v, spec: spec || { z: 1, k: this.kind === 'menu' ? 700 : 125 }, done: () => this.gone() })
  }
  gone() {
    moving.delete(this.p)
    this.node.remove()
    layers.splice(layers.indexOf(this), 1)
    this.left?.()
    settleBack()
  }
}

/** Only the top layer takes focus and touches. */
function guard() {
  const t = topLayer()
  $('.root').inert = !!t || !!Reading.now
  for (const l of layers) l.node.inert = l !== t || !!Reading.now
}

/** Each surface steps back as far as the one above it has come in. */
function settleBack() {
  const all = [null, ...layers]
  all.forEach((l, k) => {
    const over = all.slice(k + 1).filter(o => o.kind !== 'menu'), b = still ? 0 : over.reduce((m, o) => Math.max(m, unit(o.p.x)), 0)
    const dim = over.reduce((m, o) => Math.max(m, unit(o.p.x)), 0) * DIM
    const face = l ? l.face : $('.root'), kind = over[0]?.kind
    if (!face) return
    const side = kind === 'side' || kind === 'detail' && pad()
    const change = !b ? '' : side && !l ? 'scale(' + (1 - .045 * b).toFixed(4) + ')' : side ? 'translateX(' + px(-46 * b) + ') scale(' + (1 - .03 * b).toFixed(4) + ')'
      : l ? 'translateY(' + px(-16 * b) + ') scale(' + (1 - .06 * b).toFixed(4) + ')' : 'translateY(' + px(4 * b) + ') scale(' + (1 - .075 * b).toFixed(4) + ')'
    if (l) l.behind = change
    face.style.transform = ((l?.own || '') + ' ' + change).trim()
    face.style.setProperty('--dim', dim.toFixed(3))
    if (!l) face.style.transformOrigin = side ? '0 50%' : '50% 50%'
    if (!l) face.style.borderRadius = b ? px((pad() ? 30 : 46) * unit(b * 4)) : ''
  })
}

/** A sheet from the edge it belongs to: the bottom on the phone, the right side on the tablet. */
class Sheet extends Layer {
  constructor(title, rows, foot = '') {
    super(pad() ? 'side' : 'sheet', el('<section class="layer ' + (pad() ? 'side' : 'bottom') + '" role="dialog" aria-label="' + title + '"><div class="outside" data-act="back"></div><div class="face card">' + (pad() ? '' : '<i class="pull"></i>') + '<header><h3>' + title + '</h3>' + round('close', 'Close', 'back') + '</header><div class="rows">' + rows + '</div>' + (foot ? '<footer>' + foot + '</footer>' : '') + '</div></section>'))
    this.face = $('.face', this.node)
    ;[...$$('.rows>*', this.node), ...$$('footer', this.node)].forEach((n, k) => n.style.setProperty('--k', Math.min(k, 9)))
    const size = () => pad() ? this.face.offsetWidth : this.face.offsetHeight
    drag(this.face, {
      axis: pad() ? 'x' : 'y', can: e => !still && !e.target.closest('input') && $('.rows', this.node).scrollTop < 1,
      move: d => this.p.set(1 - (d > 0 ? d : d * .12) / size()),
      end: (d, v) => v > 620 || d > size() * .33 && v > -200 ? this.hide(-v / size()) : this.p.to(1, { v: -v / size(), spec: SHEET })
    })
  }
  paint(p) {
    const away = (1 - p) * ((pad() ? this.face.offsetWidth + 24 : this.face.offsetHeight) || 0)
    this.own = pad() ? 'translateX(' + px(away) + ')' : 'translateY(' + px(away) + ')'
    this.face.style.transform = (this.own + ' ' + (this.behind || '')).trim()
    // The rows arrive a little after the sheet that carries them.
    this.node.style.setProperty('--late', Math.max(0, 1 - p).toFixed(4))
  }
}

/** Short choices open as a small menu right under their own button. */
class Menu extends Layer {
  constructor(button, name, rows) {
    super('menu', el('<section class="layer" role="dialog" aria-label="' + name + '"><div class="outside" data-act="back"></div><div class="menu">' + rows + '</div></section>'))
    const b = box(button)
    this.card = $('.menu', this.node)
    this.card.style.top = px(b.y + b.h + 8)
    this.card.style.right = px(Math.max(14, screen().w - b.x - b.w))
  }
  paint(p) {
    this.card.style.transform = 'scale(' + mix(.72, 1, p).toFixed(4) + ')'
    this.card.style.opacity = unit(p * 1.5)
  }
}
