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
    if (still) { this.p.x = this.p.goal = 1; this.paint(1); settleBack(); this.settled?.(); fade(this.node, 0, 1) } else this.p.to(1, { spec, done: () => this.settled?.() })
    guard()
    const first = this.face || $('button', this.node)
    if (this.face) this.face.tabIndex = -1
    first?.focus({ preventScroll: true })
    return this
  }
  hide(v, spec) {
    if (this.leaving) return
    this.closing?.()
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

/** Measures what lies below as if nothing had stepped back: that is how it will be when `layer` is gone. */
function atRest(layer, measure) {
  const below = [['', $('.root')], ...layers.slice(0, layers.indexOf(layer)).filter(l => l.face).map(l => [l.own || '', l.face])], was = below.map(([, n]) => n.style.transform)
  for (const [own, n] of below) n.style.transform = own
  measure()
  below.forEach(([, n], k) => { n.style.transform = was[k] })
}

/** Each surface steps back as far as the one above it has come in. */
function settleBack() {
  const all = [null, ...layers]
  all.forEach((l, k) => {
    const over = all.slice(k + 1).filter(o => o.kind !== 'menu' && o.kind !== 'spread'), b = still ? 0 : over.reduce((m, o) => Math.max(m, unit(o.p.x)), 0)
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
    super(pad() ? 'side' : 'sheet', el('<section class="layer ' + (pad() ? 'side' : 'bottom') + '" role="dialog" aria-label="' + title + '"><div class="outside" data-act="back"></div><div class="face card">' + (pad() ? '' : '<i class="pull"></i>') + '<header><h3>' + title + '</h3>' + round('close', 'Close', 'back') + '</header><div class="rows" tabindex="-1">' + rows + '</div>' + (foot ? '<footer>' + foot + '</footer>' : '') + '</div></section>'))
    this.face = $('.face', this.node)
    ;[...$$('.rows>*', this.node), ...$$('footer', this.node)].forEach((n, k) => n.style.setProperty('--k', Math.min(k, 9)))
    const size = () => pad() ? this.face.offsetWidth : this.face.offsetHeight, roller = this.roller = new Roll($('.rows', this.node))
    for (const n of $$('.row', this.node)) new Roll(n, { axis: 'x' })
    drag(this.face, {
      axis: pad() ? 'x' : 'y', can: (e, d) => !still && !e.target.closest('input,.row') && (pad() || !e.target.closest('.rows') || roller.y < 1 && (d === undefined || d > 0 || roller.max < 1)),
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

/**
 * Search is a page of the Library and of Lists, not a tab and not a sheet: the field and Cancel are
 * its whole header, and the list's own sheet comes up under it, as for a filter.
 */
class SearchPage extends Layer {
  constructor(name) {
    super('spread', el('<section class="layer searchpage" role="dialog" aria-label="' + name + '"><div class="face card"><header><label class="field find">' + icon('search', 19) + '<input type="text" placeholder="' + name + '" aria-label="' + name + '" autocomplete="off" spellcheck="false"></label><button class="cancel" data-act="back">Cancel</button></header><div class="rows" tabindex="-1"><div class="hits"></div></div></div></section>'))
    this.face = $('.face', this.node)
    this.roller = new Roll($('.rows', this.node))
  }
  paint(p) {
    this.face.style.transform = still ? '' : 'translateY(' + px((1 - p) * 56) + ')'
    this.face.style.opacity = unit(p * 1.6)
  }
}

/** Short choices open as a small menu at their own button: below it, or above it near the bottom. */
class Menu extends Layer {
  constructor(button, name, rows) {
    super('menu', el('<section class="layer" role="dialog" aria-label="' + name + '"><div class="outside" data-act="back"></div><div class="menu">' + rows + '</div></section>'))
    const b = box(button)
    this.card = $('.menu', this.node)
    const high = $$('button', this.card).length * 46 + 12, below = b.y + b.h + 8 + high < screen().h - (pad() ? 14 : 96), left = b.x + b.w / 2 < screen().w / 2
    this.card.style.top = px(below ? b.y + b.h + 8 : Math.max(pad() ? 30 : 50, b.y - 8 - high))
    this.card.style[left ? 'left' : 'right'] = px(Math.max(14, left ? b.x : screen().w - b.x - b.w))
    this.card.style.transformOrigin = (left ? '14%' : '86%') + (below ? ' -8px' : ' calc(100% + 8px)')
  }
  paint(p) {
    this.card.style.transform = 'scale(' + mix(.72, 1, p).toFixed(4) + ')'
    this.card.style.opacity = unit(p * 1.5)
  }
}
