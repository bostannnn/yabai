// ---- Scrolling ---------------------------------------------------------------------------------
// The page scrolls by itself. A browser scrolls on its own thread and tells the page afterwards, so
// whatever hangs on the scroll position trails behind in a fast flick. Here the position and
// everything that follows it change in the same frame, as they do in the apps.
const GLIDE = 420
const rolls = new WeakMap()
const rollOf = node => rolls.get(node)

class Roll {
  /** `ends(y, v)` may name a place to come to rest at; without it the page glides out freely. */
  constructor(node, { axis = 'y', ends } = {}) {
    Object.assign(this, { node, axis, ends, follow: [], told: -1, goal: null, prop: axis === 'y' ? 'scrollTop' : 'scrollLeft' })
    rolls.set(node, this)
    // Keyboard focus may still move it.
    node.addEventListener('scroll', () => this.tell(), { passive: true })
    node.addEventListener('focusin', e => { if (this.ends && !this.run && e.target.matches(':focus-visible')) { this.began = this.y; this.quiet() } })
    node.addEventListener('wheel', e => this.wheel(e), { passive: false })
    node.addEventListener('pointerdown', () => { if (this.speed > 60) caught = true; this.halt() })
    let from = 0
    drag(node, {
      axis, can: (e, d) => !this.held && this.max > 0 && (d === undefined || !(d > 0 && this.y < 1)),
      begin: () => { from = this.y },
      move: d => { this.y = from - d },
      end: (d, v) => this.fling(-v)
    })
  }
  get y() { return this.node[this.prop] }
  set y(y) { this.node[this.prop] = y; this.tell() }
  /** The place everything was last drawn for. */
  get now() { return Math.max(0, this.told) }
  get max() { return this.axis === 'y' ? this.node.scrollHeight - this.node.clientHeight : this.node.scrollWidth - this.node.clientWidth }
  get speed() { return moving.has(this.run) ? Math.abs(this.run.v) : 0 }
  tell(always) {
    const y = this.y
    if (y === this.told && !always) return
    this.told = y
    for (const f of this.follow) f(y)
  }
  halt() { moving.delete(this.run); this.run = this.goal = null; cancel(this.idle) }
  wheel(e) {
    const mine = this.axis === 'y' ? e.deltaY : e.deltaX, other = this.axis === 'y' ? e.deltaX : e.deltaY
    if (Math.abs(other) > Math.abs(mine) || this.max < 1) return
    e.preventDefault()
    e.stopPropagation()
    if (this.held) return
    if (!Clock.jobs.includes(this.idle) && !this.run) this.began = this.y
    const d = mine * [1, 32, 500][e.deltaMode] / scaleNow()
    if (Math.abs(mine) < 60 || Clock.paused || still) {
      this.halt()
      this.y += d
      return this.quiet()
    }
    // A notch of a mouse wheel is a jump; it becomes a short glide.
    const goal = Math.max(0, Math.min(this.max, (this.goal ?? this.y) + d))
    let at = this.y
    this.halt()
    this.goal = goal
    moving.add(this.run = { v: 0, step: ms => {
      this.run.v = (goal - at) / .045
      at += (goal - at) * (1 - Math.exp(-ms / 45))
      const there = Math.abs(goal - at) < .5
      this.y = there ? goal : at
      if (there) { this.halt(); this.quiet() }
    } })
  }
  /** The wheel has stopped: go on to a resting place in the direction it was turned. */
  quiet() {
    cancel(this.idle)
    this.idle = after(130, () => {
      const by = this.y - (this.began ?? this.y), y = this.ends?.(this.y, Math.abs(by) > 24 ? Math.sign(by) * 400 : 0)
      this.idle = null
      if (y != null) this.to(y)
    })
  }
  fling(v) {
    this.halt()
    const land = Math.max(0, Math.min(this.max, this.y + v * GLIDE / 1000)), stop = this.ends?.(land, v)
    if (stop != null) return this.to(stop, { v })
    if (Math.abs(v) < 40) return
    let at = this.y
    const run = this.run = { v, step: ms => {
      at += run.v * ms / 1000
      run.v *= Math.exp(-ms / GLIDE)
      this.y = at
      if (Math.abs(run.v) < 12 || at < 0 || at > this.max) this.halt()
    } }
    moving.add(run)
  }
  to(y, { v = 0, done } = {}) {
    this.halt()
    y = Math.max(0, Math.min(this.max, y))
    if (still) { this.y = y; done?.(); return }
    const s = this.run = new Spring(this.y, at => { this.y = at }, FOLD), most = Math.sqrt(FOLD.k) * Math.abs(y - this.y)
    s.size = 300
    // Never so fast that it runs past the place and has to come back.
    s.to(y, { v: Math.max(-most, Math.min(most, v)), done: () => { this.run = null; done?.() } })
  }
  /** Page keys work like a finger. */
  key(k) {
    const page = this.node.clientHeight * .8, y = { PageDown: this.y + page, PageUp: this.y - page, Home: 0, End: this.max, ArrowDown: this.y + 90, ArrowUp: this.y - 90 }[k]
    if (y === undefined || this.max < 1) return false
    this.to(this.ends?.(Math.max(0, Math.min(this.max, y)), y > this.y ? 400 : -400) ?? y)
    return true
  }
}

/** A sideways swipe, with a finger or with two fingers on a trackpad. */
function swipe(node, o, limit = 90) {
  drag(node, o)
  let sum = 0, live = false, spent = false, quiet
  node.addEventListener('wheel', e => {
    if (Math.abs(e.deltaX) <= Math.abs(e.deltaY)) return
    e.preventDefault()
    clearTimeout(quiet)
    quiet = setTimeout(() => { if (live) o.end(sum, 0); live = spent = false }, 120)
    if (spent) return
    if (!live) {
      if (!o.can(e) || !o.can(e, -e.deltaX)) return
      live = true
      sum = 0
      o.begin?.(e)
    }
    sum -= e.deltaX / scaleNow()
    o.move(sum)
    if (Math.abs(sum) > limit) { live = false; spent = true; o.end(sum, Math.sign(sum) * 700) }
  }, { passive: false })
}
