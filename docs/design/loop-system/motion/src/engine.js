// ---- One clock ---------------------------------------------------------------------------------
// Everything that moves is stepped here, so slow motion, pause and single frames work everywhere.
const Clock = { rate: 1, paused: false, now: 0, last: performance.now(), jobs: [] }
const moving = new Set()
/** Reduce Motion: nothing travels. Surfaces fade, and folds switch between their two ends. */
let still = matchMedia('(prefers-reduced-motion: reduce)').matches

class Spring {
  constructor(x, draw, spec) { Object.assign(this, { x, goal: x, v: 0, draw, spec }) }
  /** Goes on from the current place and speed, so a change of mind never restarts a movement. */
  to(goal, { v, spec, done } = {}) {
    this.goal = goal
    this.done = done
    if (spec) this.spec = spec
    if (v !== undefined) this.v = v
    moving.add(this)
    return this
  }
  /** Follows a finger. */
  set(x) {
    moving.delete(this)
    this.x = this.goal = x
    this.v = 0
    this.draw(x)
  }
  step(ms) {
    const { k, z } = this.spec, c = 2 * z * Math.sqrt(k), size = this.size || 1
    for (let left = ms; left > 0; left -= 2) {
      const dt = Math.min(2, left) / 1000
      this.v += (-k * (this.x - this.goal) - c * this.v) * dt
      this.x += this.v * dt
    }
    const rest = Math.abs(this.x - this.goal) < .0012 * size && Math.abs(this.v) < .02 * size
    if (rest) { this.x = this.goal; this.v = 0; moving.delete(this) }
    this.draw(this.x)
    if (rest) { const done = this.done; this.done = null; done?.() }
  }
}

/** A film from 0 to 1 that can be turned round or dragged at any moment. */
class Film {
  constructor(draw) { Object.assign(this, { x: 0, rate: 0, way: 0, ms: 1000, draw }) }
  play(way, ms, done) {
    Object.assign(this, { way, ms, done })
    moving.add(this)
  }
  set(x) { moving.delete(this); this.x = x; this.rate = 0; this.draw(x) }
  step(ms) {
    this.rate += (this.way / this.ms - this.rate) * (1 - Math.exp(-ms / 45))
    this.x = unit(this.x + this.rate * ms)
    const end = this.way > 0 ? this.x >= 1 : this.x <= 0
    if (end) { moving.delete(this); this.rate = 0 }
    this.draw(this.x)
    if (end) { const done = this.done; this.done = null; done?.() }
  }
}

const after = (ms, fn) => { const job = { at: Clock.now + ms, fn }; Clock.jobs.push(job); return job }
const cancel = job => { const i = Clock.jobs.indexOf(job); if (i >= 0) Clock.jobs.splice(i, 1) }
function advance(ms) {
  Clock.now += ms
  for (const job of Clock.jobs.filter(j => j.at <= Clock.now)) { cancel(job); job.fn() }
  for (const s of [...moving]) s.step(ms)
}
/** The few CSS movements (bars that grow, fades) follow the same clock. */
function followClock(step = 0) {
  const rate = Clock.paused ? 0 : Clock.rate
  for (const a of document.getAnimations()) {
    if (!a.effect?.target?.closest?.('.device')) continue
    if (a.playbackRate !== rate) a.playbackRate = rate
    if (step && a.currentTime !== null) a.currentTime += step
  }
}
function tick(t) {
  const ms = Math.min(34, t - Clock.last)
  Clock.last = t
  if (!Clock.paused && ms > 0) advance(ms * Clock.rate)
  if (Clock.paused || Clock.rate !== 1 || Clock.was !== 1) followClock()
  Clock.was = Clock.paused ? 0 : Clock.rate
  requestAnimationFrame(tick)
}
function stepFrame() {
  if (!Clock.paused) return
  advance(1000 / 60)
  followClock(1000 / 60)
}

// ---- Numbers -----------------------------------------------------------------------------------
const unit = x => Math.max(0, Math.min(1, x))
const mix = (a, b, p) => a + (b - a) * p
/** Eased part of a longer movement: 0 before `from`, 1 after `to`. */
const ramp = (p, from, to) => { const t = unit((p - from) / (to - from)); return t * t * (3 - 2 * t) }
const swell = (p, from, to) => { const t = unit((p - from) / (to - from)); return t < .5 ? 4 * t * t * t : 1 - (2 - 2 * t) ** 3 / 2 }
const mixBox = (a, b, p) => ({ x: mix(a.x, b.x, p), y: mix(a.y, b.y, p), w: mix(a.w, b.w, p), h: mix(a.h, b.h, p) })
const px = n => n.toFixed(2) + 'px'
const move = (x, y, s = 1) => 'translate(' + px(x) + ',' + px(y) + ')' + (s === 1 ? '' : ' scale(' + s.toFixed(4) + ')')

// ---- Fingers -----------------------------------------------------------------------------------
let swallow = 0, caught = false
addEventListener('pointerdown', () => { caught = false }, true)
/**
 * Follows a drag along one axis. `can` decides whether this drag is ours, `move` gets the distance,
 * `end` the distance and the speed in px/s.
 */
function drag(node, { axis = 'x', can = () => true, begin, move, end }) {
  node.addEventListener('pointerdown', e => {
    if (e.button || !can(e)) return
    const a = toDevice(e), k = axis === 'x' ? 'x' : 'y', other = axis === 'x' ? 'y' : 'x'
    let live = false, last = a[k], speed = 0, time = e.timeStamp
    const go = m => {
      if (m.pointerId !== e.pointerId) return
      const at = toDevice(m), d = at[k] - a[k]
      if (!live) {
        if (Math.abs(at[other] - a[other]) > 10 && Math.abs(at[other] - a[other]) > Math.abs(d)) return stop(m)
        if (Math.abs(d) < 6 || !can(e, d)) return
        live = true
        try { node.setPointerCapture(m.pointerId) } catch {}
        begin?.(e)
      }
      speed = mix(speed, (at[k] - last) / Math.max(1, m.timeStamp - time) * 1000, .45)
      last = at[k]
      time = m.timeStamp
      move(d, at)
    }
    const stop = m => {
      if (m.pointerId !== e.pointerId) return
      removeEventListener('pointermove', go)
      removeEventListener('pointerup', stop)
      removeEventListener('pointercancel', stop)
      if (!live) return
      swallow = performance.now()
      if (m.timeStamp - time > 80) speed = 0
      end(last - a[k], speed, m.type === 'pointercancel')
    }
    addEventListener('pointermove', go)
    addEventListener('pointerup', stop)
    addEventListener('pointercancel', stop)
  })
}
addEventListener('click', e => {
  // A touch that stops a gliding page is not a tap on what lies under it.
  const stopped = caught
  caught = false
  if (e.isTrusted && (stopped || performance.now() - swallow < 120) && e.target.closest?.('.device')) { e.preventDefault(); e.stopImmediatePropagation() }
}, true)
