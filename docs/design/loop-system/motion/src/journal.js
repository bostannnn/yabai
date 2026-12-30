// ---- Journal -----------------------------------------------------------------------------------
/** Sample numbers that stay the same on every visit. */
function monthData(m) {
  let seed = 59 + m * 83
  const next = () => (seed = (seed * 16807) % 2147483647) / 2147483647
  const long = new Date(2026, m + 1, 0).getDate(), last = m === 11 ? 13 : long
  const days = Array.from({ length: long }, (_, d) => d < last && next() < (m === 11 ? .95 : .74) ? Math.round(12 + next() ** 1.7 * 88) : 0)
  const hours = Array.from({ length: 24 }, (_, h) => h < 1 ? .5 : h < 4 ? .55 + next() * .45 : h > 9 && h < 13 ? .1 + next() * .25 : h > 16 && h < 20 ? .2 + next() * .4 : h > 21 ? .3 + next() * .5 : next() * .04)
  hours[2] = 1.04
  const read = days.filter(Boolean).length, pages = days.reduce((a, b) => a + b, 0), minutes = Math.round(pages * 1.7)
  const stars = [0, 1 + m % 2, 2, 2 + (m > 5), 1 + (m > 8)], score = (stars.reduce((n, v, k) => n + v * (k + 1), 0) / stars.reduce((n, v) => n + v, 0)).toFixed(1)
  return { m, days, hours, stars, score, read, pages, minutes, done: [FINISHED[m], ...(next() > .6 ? [FINISHED[(m + 5) % 12]] : [])], top: [5, 3, 20, 4, 9, 17].slice(m % 3, m % 3 + 3) }
}
const block = (kind, body) => '<article class="jc ' + kind + '">' + body + '</article>'
function monthCards(m) {
  const d = monthData(m), peak = d.hours.indexOf(Math.max(...d.hours)), first = (new Date(2026, m, 1).getDay() + 6) % 7
  const clock = h => String(h).padStart(2, '0') + ':00'
  return {
    hours: block('hours', '<h3>Reading time</h3><div class="sum">' + Math.floor(d.minutes / 60) + '<sub>h</sub> ' + d.minutes % 60 + '<sub>m</sub><small>' + Math.round(d.minutes / d.read) + ' min per<br>reading day</small></div><div class="bars">' + d.hours.map((v, h) => '<i class="' + (h === peak ? 'peak' : '') + '" style="height:' + Math.max(1.5, v * 92) + '%;--k:' + h + '"></i>').join('') + '</div><div class="axis"><span>00</span><span>06</span><span>12</span><span>18</span><span>24</span></div><footer><span>Peak · ' + clock(peak) + '–' + clock(peak + 1) + '</span><b>' + Math.round(d.minutes / 5) + ' min</b></footer>'),
    days: block('days', '<div class="sum">' + d.read + '<small>days read</small></div><div class="week">' + 'MTWTFSS'.split('').map(x => '<small>' + x + '</small>').join('') + '<i></i>'.repeat(first) + d.days.map((v, k) => '<b style="--v:' + v / 100 + ';--k:' + k + '" class="' + (v ? v > 55 ? 'much' : 'some' : '') + '">' + (k + 1) + '</b>').join('') + '</div>'),
    done: block('done', '<div class="sum">' + d.done.length + '<small>finished</small></div><div class="shelfY">' + d.done.map(i => '<div>' + cover(i) + '<b>' + B(i).title + '</b>' + stars(sample.get(i).rating || 4) + '</div>').join('') + '</div>'),
    pages: block('daily', '<h3>Pages by day</h3><div class="sum">' + d.pages.toLocaleString('en') + '<small>pages</small></div><div class="bars thin">' + d.days.map((v, k) => '<i style="height:' + Math.max(1.5, v) + '%;--k:' + k * .8 + '"></i>').join('') + '</div><div class="axis"><span>1</span><span>8</span><span>15</span><span>22</span><span>' + d.days.length + '</span></div>'),
    rated: block('rated', '<h3>Ratings</h3><div class="sum">' + d.score + '<small>average this year</small></div><div class="bars rates">' + d.stars.map((v, k) => '<i class="' + (v === Math.max(...d.stars) ? 'peak' : '') + '" style="height:' + Math.max(1.5, v * 23) + '%;--k:' + k * 4 + '"></i>').join('') + '</div><div class="axis even">' + d.stars.map((v, k) => '<span>' + (k + 1) + ' ★</span>').join('') + '</div>'),
    top: block('most', '<h3>Most read</h3><div class="tops">' + d.top.map((i, k) => '<div>' + cover(i) + '<span><b>' + B(i).title + '</b><i class="line"><i style="width:' + [100, 62, 34][k] + '%;--k:' + k * 4 + '"></i></i></span><small>' + Math.round(d.minutes * [.44, .27, .15][k]) + ' min</small></div>').join('') + '</div>')
  }
}

const Journal = {
  month: 11, visited: new Set(),
  make() {
    this.node = el('<div class="page journal"><header class="top"><h1 class="month"></h1><span class="grow"></span>' + round('left', 'Previous month', 'month-back') + round('right', 'Next month', 'month-next') + '</header><div class="months"></div></div>')
    this.slide = new Spring(0, t => this.draw(t), { z: 1, k: 150 })
    this.positions = new Map()
    this.now = this.pane(this.month)
    $('.months', this.node).append(this.now)
    this.title()
    let from = null
    swipe($('.months', this.node), {
      can: (e, d) => !still && (d === undefined || (d > 0 ? this.month > 0 : this.month < 11)),
      begin: () => { from = null },
      move: d => { const way = d < 0 ? 1 : -1; if (from !== way) { from = way; this.other(way) } this.slide.set(-d / screen().w) },
      end: (d, v) => {
        const w = screen().w, go = Math.abs(v) > 350 ? (v < 0 ? 1 : -1) === from : Math.abs(d) > w * .3
        this.slide.to(go ? from : 0, { v: Math.max(-5, Math.min(5, -v / w)), done: () => go ? this.land(from) : this.drop() })
      }
    })
    return this.node
  },
  pane(m) {
    const c = monthCards(m), node = el('<div class="pane" data-m="' + m + '"></div>')
    if (pad()) {
      const columns = [[c.hours, c.done, c.top], [c.days, c.pages, c.rated]]
      node.innerHTML = '<div class="columns">' + columns.map(cards =>
        '<div class="roll" tabindex="0"><div class="col">' + cards.join('') + '</div></div>').join('') + '</div>'
    } else {
      node.innerHTML = '<div class="roll" tabindex="-1"><div class="col">' + [c.hours, c.days, c.done, c.pages, c.top, c.rated].join('') + '</div></div>'
      if (m) $('.col', node).append(el('<button class="before" data-act="month-back">' + icon('left', 18, 2.4) + '<span>' + MONTHS[m - 1] + '</span></button>'))
    }
    if (this.visited.has(m)) node.classList.add('knownY')
    node.rollers = $$('.roll', node).map(roll => new Roll(roll))
    node.roller = node.rollers[0]
    if (!pad()) hideDock(node.roller)
    return node
  },
  /**
   * Lays the cards out once their heights are known, and lets the bars grow on the first visit. The
   * column is long enough for the last card to come all the way up and lie on the pile.
   */
  settle(node) {
    if (node.ready || !node.clientHeight) return
    node.ready = true
    if (pad()) {
      const saved = this.positions.get(+node.dataset.m)
      node.rollers.forEach((r, i) => tabletPile(r, $$('.jc', r.node), saved?.[i] ?? 0))
    } else {
      const col = $('.col', node), cards = $$('.jc', col)
      let y = 0
      const full = cards.map(n => { const at = y; y += n.offsetHeight + 14; return at })
      const way = full.at(-1) - 10 * (cards.length - 1)
      col.style.height = px(way + node.clientHeight - parseFloat(getComputedStyle(node.roller.node).paddingTop))
      pile(node.roller, cards, 10, full)
    }
    this.visited.add(+node.dataset.m)
  },
  seen() { requestAnimationFrame(() => this.settle(this.now)) },
  title() {
    $('.month', this.node).innerHTML = '<span>' + MONTHS[this.month] + ' <em>2026</em></span>'
    $('[data-act=month-back]', this.node).disabled = this.month === 0
    $('[data-act=month-next]', this.node).disabled = this.month === 11
  },
  /** Newer months lie on top: the next one comes in over this one, the last one is found below it. */
  other(way) {
    this.next?.remove()
    this.next = this.pane(this.month + way)
    this.way = way
    way > 0 ? this.now.after(this.next) : this.now.before(this.next)
    this.title()
    $('.month', this.node).append(el('<span class="nextY">' + MONTHS[this.month + way] + ' <em>2026</em></span>'))
    this.settle(this.next)
  },
  draw(t) {
    if (!this.next) return
    const w = screen().w, n = this.next, c = this.now, a = Math.min(1, Math.abs(t))
    if (this.way > 0) {
      n.style.transform = 'translateX(' + px((1 - Math.max(0, t)) * w) + ')'
      c.style.transform = 'translateX(' + px(-Math.max(0, t) * w * .24) + ')'
      c.style.setProperty('--dim', (.42 * a).toFixed(3))
    } else {
      c.style.transform = 'translateX(' + px(Math.max(0, -t) * w) + ')'
      n.style.transform = 'translateX(' + px(-(1 - a) * w * .24) + ')'
      n.style.setProperty('--dim', (.42 * (1 - a)).toFixed(3))
    }
    ;(this.way > 0 ? n : c).classList.add('overY')
    const [name, soon] = $('.month', this.node).children
    name.style.opacity = 1 - unit(a * 2.4)
    if (soon) soon.style.opacity = unit((a - .42) * 2.4)
  },
  drop() { this.next?.remove(); this.next = null; this.title(); this.clean() },
  clean() { for (const n of [this.now]) { n.style.transform = ''; n.classList.remove('overY'); n.style.removeProperty('--dim') } },
  land(way) {
    if (pad()) {
      this.positions.set(this.month, this.now.rollers.map(r => r.y))
      this.now.rollers.forEach(r => r.halt())
    }
    this.now.remove()
    this.now = this.next
    this.next = null
    this.month += way
    this.slide.x = this.slide.goal = 0
    this.title()
    this.clean()
  },
  step(way) {
    if (moving.has(this.slide)) { moving.delete(this.slide); this.slide.done?.() }
    if (this.month + way < 0 || this.month + way > 11) return
    this.other(way)
    if (still) { this.land(way); return void fade(this.now, 0, 1) }
    this.slide.x = 0
    this.draw(0)
    this.slide.to(way, { done: () => this.land(way) })
  }
}
