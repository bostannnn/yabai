// ---- Actions in the device ---------------------------------------------------------------------
const back = () => { if (Reading.now) return Reading.shut(); topLayer()?.hide() }
function read(i, source) {
  Reading.open(i, source || Library.source())
}
const ACTS = {
  back, shut: () => Reading.shut(), none: () => {},
  tab: b => Chrome.go(+b.dataset.n),
  detail: b => openDetail(+b.dataset.id, b),
  read: b => read(+b.dataset.id, topLayer()?.source()),
  reel: b => {
    const { reel } = topLayer()?.fold || Library.fold, i = +b.dataset.id
    if (reel.ids.length === 1 || i === reel.id) return read(i, topLayer()?.source())
    reel.turn(Math.round(wrap(reel.ids.indexOf(i) - reel.c.goal, reel.ids.length)))
  },
  front: () => { const at = topLayer(); read((at?.fold || Library.fold).reel.id, at?.source()) },
  filter: () => SHEETS.filter().show(), genre: () => SHEETS.genre().show(), more: () => SHEETS.more().show(), addlist: () => SHEETS.addlist().show(), newlist: () => SHEETS.newlist().show(),
  sort: b => SHEETS.sort(b).show(MENU),
  sorted: b => { for (const n of $$('.sortname', device())) n.textContent = b.textContent; back() },
  pick: b => b.setAttribute('aria-pressed', b.getAttribute('aria-pressed') !== 'true'),
  list: b => new ListPage(LISTS[+b.dataset.n], b).show(PAGE),
  pane: b => b.closest('.layer') ? topLayer().fold.toggle() : Library.fold.toggle(),
  'month-back': () => Journal.step(-1), 'month-next': () => Journal.step(1)
}

// ---- The ideas ---------------------------------------------------------------------------------
const idea = { key: 'all', today: false, field: '' }
const wait = ms => new Promise(done => after(ms, done))
let run = 0
/** Shows itself: the same taps and drags a person would make, with a dot where the finger is. */
async function demo(steps) {
  const mine = ++run, dot = el('<i class="touch"></i>')
  dot.style.opacity = 0
  device().append(dot)
  const alive = () => mine === run && dot.isConnected
  const put = (x, y) => { dot.style.transform = move(x, y) }
  const mid = n => { const b = box(n); return { x: b.x + b.w / 2, y: b.y + b.h / 2 } }
  const hand = {
    wait,
    async tap(q) {
      const n = typeof q === 'string' ? $$(q, device()).find(x => x.getClientRects().length && getComputedStyle(x).visibility !== 'hidden') : q
      if (!n) throw Error('Nothing to tap: ' + q)
      const at = mid(n)
      put(at.x, at.y)
      fade(dot, 0, 1, 90)
      dot.style.opacity = 1
      await wait(170)
      if (!alive()) return
      n.click()
      await wait(70)
      dot.style.opacity = 0
    },
    /** One stroke of a finger. `on` gets the distance; it eases like a hand does. */
    async stroke(x0, y0, x1, y1, ms, on) {
      dot.style.opacity = 1
      await new Promise(done => {
        const s = { t: 0, step(d) { this.t = Math.min(1, this.t + d / ms); const e = 1 - (1 - this.t) ** 2.2, x = mix(x0, x1, e), y = mix(y0, y1, e); put(x, y); on(x - x0, y - y0); if (this.t === 1) { moving.delete(this); done() } } }
        moving.add(s)
      })
      dot.style.opacity = 0
    },
    async scroll(roll, by, ms = 700) {
      const y = roll.scrollTop, x = pad() ? 900 : 300
      roll.dataset.held = 1
      await this.stroke(x, by > 0 ? 640 : 330, x, by > 0 ? 640 - Math.min(by, 480) : 330 - Math.max(by, -430), ms, (_, d) => { roll.scrollTop = y - d * Math.abs(by) / Math.min(Math.abs(by), by > 0 ? 480 : 430) })
      delete roll.dataset.held
    }
  }
  try { for (const s of steps) { if (!alive()) break; await s(hand) } } catch (e) { if (alive()) console.error(e) }
  dot.remove()
}

const lib = () => Library.fold
const swipeReel = way => async h => {
  const r = lib().reel, from = r.c.x, x = pad() ? 292 : 195
  await h.stroke(x + way * 60, 250, x - way * 70, 250, 330, d => r.c.set(from - d / (r.at.w * .8)))
  r.c.to(from + way, { v: way * 2.5, spec: SWIPE })
  r.settle()
  await h.wait(620)
}
const cover0 = async h => pad() ? (lib().go(1), await h.wait(900)) : (await h.scroll(lib().roll, 640, 760), await h.wait(700))
const uncover = async h => pad() ? (lib().go(0), await h.wait(900)) : (await h.scroll(lib().roll, -640, 700), await h.wait(800))
const openBook = async h => { await h.tap('.library .reel .front'); await h.wait(TEMPO.ms + 700) }
const closeBook = async h => { await h.tap('.reader [data-act=shut]'); await h.wait(TEMPO.ms * TEMPO.back + 700) }

const IDEAS = [
  { key: 'all', name: 'An evening with a book', line: 'Everything together, on a normal path', steps: () => [
    h => h.wait(500), swipeReel(1), swipeReel(-1), openBook, async h => { Reading.turn(1); await h.wait(900) }, closeBook, cover0,
    async h => { await h.tap(pad() ? '.library .tile:nth-child(3)' : '.library .tile:nth-child(5)'); await h.wait(1300) }, async h => { await h.tap('.detail [data-act=back]'); await h.wait(900) }, uncover,
    async h => { await h.tap('[data-act=tab][data-n="1"]'); await h.wait(900) }, async h => { await h.tap(pad() ? '.folder' : '.folder:nth-child(2)'); await h.wait(1500) }, async h => { await h.tap('.listpage [data-act=back]'); await h.wait(1000) },
    async h => { await h.tap('[data-act=tab][data-n="2"]'); await h.wait(1500) }, async h => { await h.scroll(Journal.now, 620, 1100); await h.wait(700) }, async h => { await h.tap('[data-act=month-back]'); await h.wait(1200) }] },
  { key: 'over', name: 'The Library slides over your book', line: 'The book folds into the bar', steps: () => [h => h.wait(400), cover0, h => h.wait(500), uncover] },
  { key: 'reel', name: 'Your books lie on each other', line: 'Swipe through what you are reading', steps: () => [h => h.wait(400), swipeReel(1), swipeReel(1), swipeReel(1), swipeReel(-1)] },
  { key: 'open', name: 'The book opens', line: 'Cover, title page, leaves, and you are in', steps: () => [h => h.wait(300), openBook, closeBook] },
  { key: 'detail', name: 'The cover slips into a pocket', line: 'Details rise around the book you touched', steps: () => [cover0, async h => { await h.tap(pad() ? '.library .tile:nth-child(3)' : '.library .tile:nth-child(3)'); await h.wait(1400) }, async h => { await h.scroll(topLayer().fold.roll, 420, 800); await h.wait(600) }, async h => { await h.scroll(topLayer().fold.roll, -420, 700); await h.wait(500) }, async h => { await h.tap('.detail [data-act=back]'); await h.wait(1000) }] },
  { key: 'sheets', name: 'Sheets come from their edge', line: 'The page steps back, the rows follow', steps: () => [cover0, async h => { await h.tap('.library [data-act=filter]'); await h.wait(1100) }, async h => { await h.tap('[data-act=genre]'); await h.wait(1200) }, async h => { back(); await h.wait(800) }, async h => { back(); await h.wait(800) }, async h => { await h.tap('.library [data-act=sort]'); await h.wait(800) }, async h => { await h.tap('.menu button:nth-child(2)'); await h.wait(500) }] },
  { key: 'lists', name: 'Lists are folders in a drawer', line: 'One comes out and becomes the page', tab: 1, steps: () => [h => h.wait(400), async h => { if (!pad()) { await h.scroll($('.lists .roll'), 260, 800); await h.wait(400); await h.scroll($('.lists .roll'), -260, 700); await h.wait(300) } }, async h => { await h.tap('.folder:nth-child(2)'); await h.wait(1600) }, async h => { await h.tap('.listpage [data-act=back]'); await h.wait(1100) }] },
  { key: 'journal', name: 'The Journal is a pile of cards', line: 'Cards and months slide over each other', tab: 2, steps: () => [h => h.wait(900), async h => { await h.scroll(Journal.now, 700, 1400); await h.wait(600) }, async h => { await h.scroll(Journal.now, -700, 1000); await h.wait(500) }, async h => { await h.tap('[data-act=month-back]'); await h.wait(1300) }, async h => { await h.tap('[data-act=month-next]'); await h.wait(1000) }] },
  { key: 'build', name: 'What I would build', line: 'In order, with size and risk' }
]
const ideaNow = () => IDEAS.find(x => x.key === idea.key)

// ---- The page around it ------------------------------------------------------------------------
const VIEW = { lists: 'lists', journal: 'month', detail: 'book', open: 'epub', sheets: 'filters' }
function build() {
  run++
  moving.clear()
  Clock.jobs.length = 0
  layers.length = 0
  Object.assign(Reading, { now: null, reader: null, stage: null, film: null })
  Object.assign(Chrome, { tab: ideaNow().tab || 0, slide: null })
  Object.assign(Journal, { month: 11, visited: new Set() })
  const d = device(), { w, h } = screen(), t = modes[mode]
  d.className = 'device ' + (pad() ? 'pad' : 'phone') + (still ? ' stillY' : '')
  Object.assign(d.dataset, { mode, field: idea.field || (mode === 'graphite' ? 'deep' : 'bright') })
  // Paper keeps the palette's own action and surface colours, as in Loop.
  const dark = mode === 'graphite', action = t.action || t.primary, onAction = t.onAction || t.onPrimary
  const vars = {
    bg: t.background, fg: t.onBackground, sub: t.muted, a: action, action, onAction, raised: t.raised || t.surfaceContainer, warm: t.highlight,
    hair: 'color-mix(in srgb,' + t.onBackground + ' 14%,transparent)', rim: dark ? '#ffffff21' : '#ffffffd9', surface2: dark ? '#1c1c22' : '#fffaf4', raised2: dark ? '#2b2b34' : '#f1e8dd', navy: dark ? '#30363c' : '#f3e7da', page: dark ? '#000' : '#fbf7f0', pageInk: dark ? '#cfc9bf' : '#201d1a'
  }
  d.style.cssText = 'width:' + w + 'px;height:' + h + 'px;' + Object.entries(vars).map(([k, v]) => '--' + k + ':' + v).join(';')
  d.innerHTML = '<div class="root"><div class="pages"></div></div><div class="stack"></div><div class="status"><span>9:41</span></div>'
  Chrome.make()
  if (Chrome.tab === 2) Journal.seen()
  settleBack()
  status()
  fit()
}
/** Dark clock on a bright colour, light clock on the page. */
function status() {
  const l = topLayer(), on = Reading.now ? !Reading.reader : l ? l instanceof ListPage || l instanceof Detail && !pad() : Chrome.tab === 0
  device().classList.toggle('onfield', on && !(pad() && !(l instanceof ListPage)))
}
function fit() {
  const { w, h } = screen(), room = $('main').clientWidth - 60, s = Math.min(room / w, Math.max(.62, (innerHeight - 96) / h), pad() ? 1.1 : 1.15)
  const holder = $('.holder'), frame = $('.holder iframe')
  holder.style.width = w * s + 'px'
  holder.style.height = h * s + 'px'
  holder.classList.toggle('pad', pad())
  device().style.transform = 'scale(' + s + ')'
  frame.style.cssText = 'width:' + w + 'px;height:' + h + 'px;transform:scale(' + s + ');border-radius:' + (pad() ? 30 : 46) + 'px'
}
function today() {
  const frame = $('.holder iframe')
  frame.hidden = !idea.today
  device().style.visibility = idea.today ? 'hidden' : ''
  if (idea.today) frame.src = '../screens/Yabai.html?embed=1&view=' + (VIEW[idea.key] || 'library') + '&size=' + (pad() ? 2 : 0) + '&mode=' + mode
  else frame.removeAttribute('src')
}
function drawPage() {
  const was = document.activeElement?.dataset?.set, b = (set, name, on, extra = '') => '<button data-set="' + set + '" aria-pressed="' + !!on + '" ' + extra + '>' + name + '</button>'
  $('.ideas').innerHTML = IDEAS.map(x => '<button data-set="idea:' + x.key + '"' + (x.key === idea.key ? ' aria-current="true"' : '') + '><b>' + x.name + '</b><small>' + x.line + '</small></button>').join('')
  $('.bar').innerHTML = (ideaNow().steps ? '<button class="play" data-set="play">Play it</button>' : '') + [
    b('today:0', 'New', !idea.today) + b('today:1', 'Today', idea.today), [1, .5, .25, .1].map((r, k) => b('rate:' + r, ['1×', '½', '¼', '1/10'][k], Clock.rate === r)).join(''),
    b('pause', 'Pause', Clock.paused) + '<button data-set="step"' + (Clock.paused ? '' : ' disabled') + '>Frame ›</button>', b('form:0', 'Phone', !pad()) + b('form:1', 'Tablet', pad()),
    b('mode:graphite', 'Graphite', mode === 'graphite') + b('mode:paper', 'Paper', mode === 'paper'), b('still', 'Reduce Motion', still)
  ].map(x => '<div>' + x + '</div>').join('')
  $('.note').innerHTML = noteFor(idea.key)
  if (was) $('[data-set="' + was + '"]')?.focus()
}
function play() {
  if (idea.today) { idea.today = false; today() }
  build()
  drawPage()
  const steps = ideaNow().steps
  if (steps) requestAnimationFrame(() => demo(steps()))
}
const SET = {
  idea: v => { idea.key = v; if (idea.today) today(); build() }, today: v => { idea.today = v === '1'; today() }, rate: v => { Clock.rate = +v }, pause: () => { Clock.paused = !Clock.paused }, step: stepFrame,
  form: v => { form = +v; build(); if (idea.today) today() }, mode: v => { mode = v; build(); if (idea.today) today() }, still: () => { still = !still; build() }, play, tempo: v => { TEMPO.ms = +v }, field: v => { idea.field = v; build() }
}

async function start() {
  await Promise.all(books.map(b => readHue(b.id)))
  const q = new URLSearchParams(location.search)
  if (IDEAS.some(x => x.key === q.get('idea'))) idea.key = q.get('idea')
  form = q.has('size') ? +(q.get('size') !== '0') : 0
  if (modes[q.get('mode')]) mode = q.get('mode')
  if (+q.get('speed') > 0) Clock.rate = +q.get('speed')
  if (q.has('reduce')) still = q.get('reduce') === '1'
  build()
  drawPage()
  requestAnimationFrame(tick)
  addEventListener('resize', fit)
  const d = device()
  d.addEventListener('pointerdown', e => { if (e.isTrusted) run++; $$('.touch', d).forEach(n => n.remove()) }, true)
  d.addEventListener('click', e => { const b = e.target.closest('[data-act]'); if (b && !b.disabled) { ACTS[b.dataset.act]?.(b); status() } })
  d.addEventListener('dragstart', e => e.preventDefault())
  // The left edge takes you back, and the page follows the finger.
  addEventListener('keydown', e => {
    if (e.key === 'Escape') { back(); status() }
    const way = { ArrowRight: 1, ArrowLeft: -1 }[e.key]
    if (way && Reading.reader && !e.target.closest?.('aside,.bar')) Reading.turn(way)
  })
  document.addEventListener('click', e => { const b = e.target.closest('[data-set]'); if (!b) return; const [k, v] = b.dataset.set.split(':'); SET[k](v); if (k !== 'step' && k !== 'play') drawPage() })
  setInterval(status, 120)
  window.lab = { play, build, demo, back, advance, stepFrame, Clock, moving, layers, Library, Lists, Journal, Reading, Chrome, TEMPO, ACTS, IDEAS, topLayer, state: () => ({ idea: idea.key, form, mode, still, tab: Chrome.tab, layers: layers.length, moving: moving.size, reading: !!Reading.now, month: Journal.month }) }
  window.labReady = true
}
start()
