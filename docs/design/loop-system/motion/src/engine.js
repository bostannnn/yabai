// ---- Clock and springs -------------------------------------------------------------------------
// One clock drives everything, so slow motion, pause and single frames work for every idea.
const Clock = { rate: 1, paused: false, now: 0, last: performance.now(), queue: [] }
const moving = new Set()

// The app's own three springs: AppMotion.kt and AppMotion.swift.
const SPATIAL = { z: .8, k: 380 }, FAST = { z: .6, k: 800 }, EFFECTS = { z: 1, k: 1600 }

class Spring {
  constructor(x, draw, spec = SPATIAL) {
    Object.assign(this, { x, goal: x, v: 0, draw, spec })
  }
  /** Keep the current position and speed, so a change of mind never restarts the movement. */
  to(goal, { v, spec, done } = {}) {
    this.goal = goal
    this.done = done
    if (spec) this.spec = spec
    if (v !== undefined) this.v = v
    moving.add(this)
    return this
  }
  /** Follow a finger. */
  set(x) {
    moving.delete(this)
    this.x = this.goal = x
    this.v = 0
    this.draw(x)
  }
  step(ms) {
    const { k, z } = this.spec, c = 2 * z * Math.sqrt(k), size = this.span || 1
    for (let left = ms; left > 0; left -= 2) {
      const dt = Math.min(2, left) / 1000
      this.v += (-k * (this.x - this.goal) - c * this.v) * dt
      this.x += this.v * dt
    }
    const still = Math.abs(this.x - this.goal) < .002 * size && Math.abs(this.v) < .04 * size
    if (still) {
      this.x = this.goal
      this.v = 0
      moving.delete(this)
    }
    this.draw(this.x)
    if (still) {
      const done = this.done
      this.done = null
      done?.()
    }
  }
}

const after = (ms, fn) => {
  const job = { at: Clock.now + ms, fn }
  Clock.queue.push(job)
  return job
}
const cancel = job => { const i = Clock.queue.indexOf(job); if (i >= 0) Clock.queue.splice(i, 1) }

function advance(ms) {
  Clock.now += ms
  for (const job of Clock.queue.filter(j => j.at <= Clock.now)) {
    cancel(job)
    job.fn()
  }
  for (const s of [...moving]) s.step(ms)
}

/** Loop's CSS and WAAPI animations follow the same clock. */
function followClock(step = 0) {
  const rate = Clock.paused ? 0 : Clock.rate
  for (const a of document.getAnimations()) {
    if (!a.effect?.target?.closest?.('.device')) continue
    if (a.playbackRate !== rate) a.playbackRate = rate
    if (step && a.currentTime !== null) a.currentTime += step
  }
}

function frame(t) {
  const ms = Math.min(34, t - Clock.last)
  Clock.last = t
  if (!Clock.paused && ms > 0) advance(ms * Clock.rate)
  followClock()
  requestAnimationFrame(frame)
}
requestAnimationFrame(frame)

const FRAME = 1000 / 60
function stepFrame() {
  if (!Clock.paused) return
  advance(FRAME)
  followClock(FRAME)
}

// Loop's own "no animations now" flag. Its name is taken by a list inside the closure, so reach it from outside.
const hush = new Function('v', 'const was = manual; if (v !== undefined) manual = v; return was')

// Loop waits with real timers. Its single "later" slot moves to the shared clock.
let laterJob
later = (ms, fn) => {
  const view = top()
  cancel(laterJob)
  laterJob = after(ms, () => { if (top() === view) fn() })
}

// ---- Geometry ----------------------------------------------------------------------------------
const unit = x => Math.max(0, Math.min(1, x))
const mix = (a, b, p) => a + (b - a) * p
const ramp = (p, from, to) => { const t = unit((p - from) / (to - from)); return t * t * (3 - 2 * t) }
const mixBox = (a, b, p) => ({ x: mix(a.x, b.x, p), y: mix(a.y, b.y, p), w: mix(a.w, b.w, p), h: mix(a.h, b.h, p) })
const mid = b => ({ x: b.x + b.w / 2, y: b.y + b.h / 2 })
const px = n => n.toFixed(2) + 'px'

/** Smooth path through three boxes: a at 0, b at m, c at 1. */
function arc(a, b, c, m, p) {
  const la = (p - m) * (p - 1) / m, lb = p * (p - 1) / (m * (m - 1)), lc = p * (p - m) / (1 - m)
  const at = k => a[k] * la + b[k] * lb + c[k] * lc
  return { x: at('x'), y: at('y'), w: at('w'), h: at('h') }
}

/** An element's box in device units, wherever the lab scaled the device to. */
function box(el) {
  const d = D2().getBoundingClientRect(), r = el.getBoundingClientRect(), s = d.width / D2().offsetWidth
  return { x: (r.x - d.x) / s, y: (r.y - d.y) / s, w: r.width / s, h: r.height / s }
}
/** The same, with the page behind back in its resting place. */
function restBox(el) {
  const d = D2(), was = d.style.getPropertyValue('--back')
  d.style.setProperty('--back', 0)
  const b = box(el)
  d.style.setProperty('--back', was || 0)
  return b
}
const screenBox = () => ({ x: 0, y: 0, w: dims[form][0], h: dims[form][1] })
const toDevice = e => {
  const d = D2().getBoundingClientRect(), s = d.width / D2().offsetWidth
  return { x: (e.clientX - d.x) / s, y: (e.clientY - d.y) / s }
}
const el = html => { const t = document.createElement('template'); t.innerHTML = html.trim(); return t.content.firstChild }
