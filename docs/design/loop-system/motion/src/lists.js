// ---- A pile fans out into its grid -------------------------------------------------------------
const FAN = { z: .88, k: 210 }
class Deal {
  constructor(node, from) {
    const hero = $('.listHero .mosaic', node), pile = restBox(hero)
    this.node = node
    this.hero = hero
    this.pile = pile
    this.scale = from.w / pile.w
    this.dx = from.x - pile.x
    this.dy = from.y - pile.y
    const jackets = $$('.jacket', hero).map(restBox)
    const { h } = screenBox()
    this.cards = $$('.roll>.covers .jacket', node).map(c => ({ c, at: restBox(c) })).filter(x => x.at.y < h && x.at.y + x.at.h > 60)
    this.cards.forEach((x, n) => { x.from = jackets[n % Math.max(1, jackets.length)] || pile })
    node.classList.add('fanningY')
  }
  /** A jacket of the pile where the pile is right now, so a book leaves the pile while it moves. */
  now(j, p, s) {
    const o = this.pile, k = 1 - p
    return { x: o.x + this.dx * k + (j.x - o.x) * s, y: o.y + this.dy * k + (j.y - o.y) * s, w: j.w * s, h: j.h * s }
  }
  draw(p) {
    this.node.style.setProperty('--in', ramp(p, .55, .95).toFixed(3))
    this.node.style.setProperty('--page', ramp(p, 0, .45).toFixed(3))
    this.node.style.setProperty('--words', ramp(p, .7, 1).toFixed(3))
    const s = mix(this.scale, 1, p)
    this.hero.style.transform = 'translate(' + px(this.dx * (1 - p)) + ',' + px(this.dy * (1 - p)) + ') scale(' + s.toFixed(4) + ')'
    const step = .035, last = Math.min(this.cards.length, 9) * step
    this.cards.forEach((x, n) => {
      // The books leave the pile once it has nearly arrived, one just after the other.
      const q = unit((p - .3 - Math.min(n, 9) * step) / (1 - .3 - last)) + Math.max(0, p - 1), a = this.now(x.from, p, s), b = x.at
      const c = mid(mixBox(a, b, q)), e = mid(b)
      x.c.style.transform = 'translate(' + px(c.x - e.x) + ',' + px(c.y - e.y) + ') scale(' + mix(a.w / b.w, 1, q).toFixed(4) + ') rotate(' + ((n % 2 ? 1 : -1) * 5 * (1 - unit(q))).toFixed(2) + 'deg)'
      x.c.style.opacity = q > .001 ? 1 : 0
    })
  }
  clear() {
    this.node.classList.remove('fanningY')
    this.hero.style.transform = ''
    for (const { c } of this.cards) c.style.transform = c.style.opacity = ''
    for (const n of ['--in', '--page', '--words']) this.node.style.removeProperty(n)
  }
}

// ---- A finished book drops onto its shelf ------------------------------------------------------
const DROP = 44
/** Shows Finished with the new book first. Returns its place, or nothing if the shelf is not in view. */
function dropReady(i) {
  if (!moves('fan') || screenId !== 0 || trail.length || focused) return null
  done = [i, ...done.filter(k => k !== i)]
  states[1].finished = true
  switchShelf(2, true, true)
  const count = $$('.tabs button span', D2())[1]
  if (count) count.textContent = done.length - 1
  dress()
  const place = { host: 'shelf', id: i }, line = select('.shelf')
  line.scrollLeft = line.scrollTop = 0
  if (!findCover(place)) return null
  const tiles = $$('.tile', line).slice(0, 9), boxes = tiles.map(restBox)
  // The others start where they stood and move up by one place.
  const s = new Spring(0, t => tiles.forEach((n, k) => {
    if (k) n.style.transform = t === 1 ? '' : 'translate(' + px((boxes[k - 1].x - boxes[k].x) * (1 - t)) + ',' + px((boxes[k - 1].y - boxes[k].y) * (1 - t)) + ')'
  }))
  s.draw(0)
  s.to(1)
  return place
}
function dropFinished(i, wait = 0) {
  if (!moves('fan')) return
  const place = !moves('cover') ? dropReady(i) : { host: 'shelf', id: i }
  const c = place && findCover(place)
  if (!c) return
  c.classList.add('fallingY')
  // A copy falls in front of the page, because the shelf would cut the cover off at its top edge.
  const fall = () => {
    if (!c.isConnected) return
    const at = restBox(c), fly = el('<span class="flyY"><img alt=""></span>')
    $('img', fly).src = B(i).cover
    fly.style.cssText = 'left:' + px(at.x) + ';top:' + px(at.y) + ';width:' + px(at.w) + ';height:' + px(at.h)
    ghosts.append(fly)
    if (wait) fly.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 120 })
    // It bounces off the board and never falls through it.
    const s = new Spring(1, t => fly.style.transform = 'translateY(' + px(-DROP * Math.abs(t)) + ')', { z: .5, k: 620 })
    s.draw(1)
    s.to(0, { done: () => { fly.remove(); c.classList.remove('fallingY') } })
    const count = $$('.tabs button span', D2())[1]
    if (count) after(90, () => count.textContent = done.length)
  }
  wait ? after(280, fall) : fall()
}
