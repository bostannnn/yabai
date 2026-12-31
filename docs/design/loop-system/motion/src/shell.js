// ---- Actions in the device ---------------------------------------------------------------------
const back = () => {
  if (Reading.now) return Reading.shut()
  if (topLayer()) return topLayer().hide()
  if (Chrome.tab === 0) Library.view('All titles')
}
function read(i, source) {
  // A series on a list stands for the issue that comes next.
  Reading.open(face(i), source || Library.home())
}
/** The books a button belongs to: those of the page or sheet it lies on. */
const shownAt = b => b.closest('.layer') ? topLayer().list || topLayer().shown : Library.shown
const ACTS = {
  back, shut: () => Reading.shut(), later: b => { if (topLayer()?.kind === 'menu') back(); hint((b.dataset.name || b.getAttribute('aria-label')) + ' isn’t part of this prototype') },
  // On the tablet both libraries stand in the rail: the same page, with another pile.
  tab: b => {
    const { n, from } = b.dataset, other = from !== undefined && +from !== Library.source
    if (other) Library.to(+from, Chrome.tab !== 0)
    if (!other || Chrome.tab !== +n) Chrome.go(+n)
  },
  tosource: b => { back(); Library.to(+b.dataset.n) },
  // The pile: a cover at the side comes forward, the front one opens.
  reel: b => {
    const at = topLayer(), { reel } = at?.fold || Library.fold, i = +b.dataset.id
    if (reel.ids.length > 1 && i !== reel.id) return reel.turn(Math.round(wrap(reel.ids.indexOf(i) - reel.c.goal, reel.ids.length)))
    read(i, at?.source())
  },
  front: () => { const at = topLayer(); read((at?.fold || Library.fold).reel.id, at?.source()) },
  read: b => read(+b.dataset.id, topLayer()?.source()),
  // Phone: the pile spreads out over the page. Tablet: the sheet beside it shows the same books.
  seeall: () => {
    if (pad()) return Library.view(Library.shown.view === 'In progress' ? 'All titles' : 'In progress')
    new ListPage({ name: 'In progress', ids: SOURCES[Library.source].ids(), shelf: true, note: 'What you are reading', sort: 'Last read' }, fromPile()).show(PAGE)
  },
  view: b => SHEETS.view(b, Library.shown).show(MENU),
  viewed: b => { if (topLayer()) back(); Library.view(b.dataset.v) },
  series: b => new ListPage(seriesPage(+b.dataset.id), fromStack(b)).show(PAGE),
  loadall: () => topLayer().loadAll(), nextissue: () => Reading.next(),
  pane: b => (b.closest('.layer') ? topLayer() : Library).fold.toggle(),
  // Order and filters
  sort: b => SHEETS.sort(b, shownAt(b)).show(MENU),
  sorted: b => { const { list } = topLayer(); list.sort = b.textContent; back(); list.deal() },
  filter: () => SHEETS.filter(Library.shown).show(), facet: b => SHEETS.facet(topLayer().list, b.dataset.k).show(),
  toggle: b => { const at = topLayer(); at.list.toggle(b.dataset.k, b.dataset.v); at.update() },
  clear: () => { const at = topLayer(); Library.shown.clear(); at ? at.update() : Library.deal() },
  // One book
  detail: b => openDetail(+b.dataset.id, b),
  readingStatus: b => {
    const { i } = topLayer(), options = onKavita(i) ? ['Not started','Finished'] : ['Not started','In progress','On hold','Dropped','Finished']
    new Menu(b, 'Reading status', options.map(t => '<button data-act="setStatus" data-id="' + i + '" data-v="' + t + '" aria-pressed="' + (progress(i) === t) + '"' + (t === progress(i) || (t === 'In progress' && !B(i).aside) ? ' disabled' : '') + '>' + icon(t,19) + t + icon('check',17) + '</button>').join('')).show(MENU)
  },
  setStatus: b => {
    const i = +b.dataset.id, t = b.dataset.v
    back()
    if (t === progress(i)) return
    if (t === 'Finished' || t === 'Not started') State.put(i, t === 'Finished' ? 100 : 0)
    else B(i).aside = t === 'In progress' ? null : t
    changed(i)
  },
  download: () => topLayer().download(),
  addlist: () => SHEETS.addlist(topLayer().i).show(),
  inlist: b => { const at = topLayer(), { ids } = LISTS[+b.dataset.n], k = ids.indexOf(at.i); k < 0 ? ids.push(at.i) : ids.splice(k, 1); at.update() },
  // Lists
  list: b => { const l = LISTS[+b.dataset.n]; l.ids.length ? new ListPage(l.auto ? { ...l, ids: l.ids } : l, fromFolder(b)).show(PAGE) : hint('This list is empty. Add books from their details.') },
  newlist: () => SHEETS.newlist(topLayer()?.i).show(),
  pick: b => { b.setAttribute('aria-pressed', b.getAttribute('aria-pressed') !== 'true'); topLayer().update?.() },
  create: () => {
    const at = topLayer(), name = safe($('input', at.node).value.trim()) || 'New list'
    LISTS.unshift({ name, place: 'Your lists', note: 'Made today', ids: $$('.picks [aria-pressed=true]', at.node).map(b => +b.dataset.id) })
    Lists.fill()
    for (const l of layers) if (l !== at) l.update?.()
    back()
    if (Chrome.tab === 1 && !topLayer() && (!pad() || Lists.roller.now === 0)) { Lists.roller.to(0); const n = $('.folder', Lists.node); if (!still) n.animate([{ translate: '0px -60px', opacity: 0 }, { translate: '0px 0px', opacity: 1 }], { duration: 520, delay: 180, easing: 'cubic-bezier(.2,.8,.2,1)', fill: 'backwards' }) } else hint('“' + name + '” is in Lists')
  },
  // The Library's own sheets
  more: () => SHEETS.more().show(), search: () => SHEETS.search().show(), searchlists: () => SHEETS.search(true).show(), downloads: () => SHEETS.downloads().show(), source: b => SHEETS.source(b).show(MENU),
  refresh: b => { State.fresh = 'Just now'; $('small', b).textContent = State.fresh; hint('The Library is up to date') },
  // The reader
  text: b => b.setAttribute('aria-expanded', Reading.reader.classList.toggle('sizesY')), smaller: () => Reading.text(-1), larger: () => Reading.text(1),
  'month-back': () => Journal.step(-1), 'month-next': () => Journal.step(1)
}

// ---- The ideas ---------------------------------------------------------------------------------
const idea = { key: 'all', today: false }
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
    /** A swipe that lets go before the finger has stopped, so the page glides on like it does for you. */
    async scroll(roller, by, ms = 700) {
      const column = roller.node.closest('.columns') && box(roller.node)
      const x = column ? column.x + column.w / 2 : pad() ? 900 : 300
      const y = roller.y, way = Math.sign(by), far = Math.min(Math.abs(by), 460)
      roller.halt()
      await this.stroke(x, way > 0 ? 660 : 300, x, (way > 0 ? 660 : 300) - way * far, ms, (_, d) => { roller.y = y - d })
      const left = Math.abs(by) - far
      roller.fling(way * Math.max(160, left * 1000 / GLIDE))
      await wait(left > 0 ? 900 : 420)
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
const cover0 = async h => pad() ? (await h.tap('.library [data-act=pane]'), await h.wait(900)) : (await h.scroll(lib().roller, 640, 620), await h.wait(300))
const uncover = async h => pad() ? (await h.tap('.library [data-act=pane]'), await h.wait(900)) : (await h.scroll(lib().roller, -900, 520), await h.wait(500))
const showAll = async h => { await h.tap('.library [data-act=seeall]'); await h.wait(1500); await h.tap(pad() ? '.library [data-act=seeall]' : '.listpage [data-act=back]'); await h.wait(1100) }
const openBook = async h => { await h.tap('.library .reel .front'); await h.wait(TEMPO.ms + 700) }
const closeBook = async h => { await h.tap('.reader [data-act=shut]'); await h.wait(TEMPO.ms * TEMPO.back + 700) }

const tap = (q, ms = 900) => async h => { await h.tap(typeof q === 'function' ? q() : q); await h.wait(ms) }
/** The other library: from the name at the top on the phone, from the rail on the tablet. */
const toLibrary = k => pad() ? [tap('.rail [data-from="' + k + '"]', 1100)] : [tap('.library .source', 600), tap('.menu [data-act=tosource][data-n="' + k + '"]', 1100)]
const IDEAS = [
  { key: 'all', name: 'An evening with a book', line: 'Everything together, on a normal path', steps: () => [
    h => h.wait(500), swipeReel(1), swipeReel(-1), openBook, async h => { Reading.turn(1); await h.wait(900) }, closeBook, showAll, cover0,
    tap('.library .tile:nth-child(' + (pad() ? 3 : 5) + ')', 1300), tap('.detail [data-act=back]'), uncover,
    tap('[data-act=tab][data-n="1"]'), tap(pad() ? '.folder' : '.folder:nth-child(2)', 1500), tap('.listpage [data-act=back]', 1000),
    tap('[data-act=tab][data-n="2"]', 1400), async h => { await h.scroll(Journal.now.roller, 900, 900); await h.wait(500) }, tap('[data-act=month-back]', 1200)] },
  { key: 'over', name: 'The Library slides over your book', line: 'The book folds into the bar', steps: () => [h => h.wait(400), cover0, async h => { await h.scroll(lib().roller, 1500, 380); await h.scroll(lib().roller, -1500, 380); await h.wait(300) }, uncover] },
  { key: 'reel', name: 'Your books lie on each other', line: 'Swipe them, or spread them out', steps: () => [h => h.wait(400), swipeReel(1), swipeReel(1), swipeReel(-1), showAll] },
  { key: 'kavita', name: 'Kavita, with its series', line: 'Issues lie as a stack, and the stack opens', steps: () => [
    h => h.wait(400), swipeReel(1), swipeReel(-1), cover0, tap('.library .tile[data-act=series]', 1700), async h => { await h.scroll(topLayer().fold.roller, pad() ? 300 : 420, 600); await h.wait(300); await h.scroll(topLayer().fold.roller, -900, 600); await h.wait(500) },
    tap('.listpage .tile:nth-child(2)', 1300), tap('.detail [data-act=back]', 1000), tap('.listpage [data-act=back]', 1200), uncover, openBook, async h => { Reading.turn(1); await h.wait(800); Reading.turn(1); await h.wait(900) }, closeBook, ...toLibrary(0), ...toLibrary(1)] },
  { key: 'open', name: 'The book opens', line: 'Cover, title page, leaves, and you are in', steps: () => [h => h.wait(300), openBook, closeBook] },
  { key: 'detail', name: 'The cover slips into a pocket', line: 'Details rise around the book you touched', steps: () => [cover0, tap('.library .tile:nth-child(3)', 1400), async h => { await h.scroll(topLayer().fold.roller, 420, 600); await h.wait(400); await h.scroll(topLayer().fold.roller, -700, 600); await h.wait(500) }, tap('.detail [data-act=back]', 1000)] },
  { key: 'sheets', name: 'Sheets come from their edge', line: 'The page steps back, the rows follow', steps: () => [cover0, tap('.library [data-act=filter]', 1100), tap('.pickY[data-k=Genre]', 1100), tap('.pickY[data-v="Science Fiction"]', 500), tap(() => topLayer().node.querySelector('footer .go')), tap(() => topLayer().node.querySelector('footer .go'), 1300), tap('.library [data-act=sort]', 700), tap('.menu button:nth-child(2)', 1000), tap('.library [data-act=filter]', 900), tap('.clear', 600), tap(() => topLayer().node.querySelector('footer .go'), 1200)] },
  { key: 'lists', name: 'Lists are folders in a drawer', line: 'One comes out and becomes the page', tab: 1, steps: () => [h => h.wait(400), async h => { if (pad()) return h.scroll(Lists.columns[1].roller, 360); await h.scroll(Lists.roller, 420, 700); await h.wait(300); await h.scroll(Lists.roller, -600, 600); await h.wait(300) }, tap('.folder:nth-child(2)', 1600), tap('.listpage [data-act=back]', 1100)] },
  { key: 'journal', name: 'The Journal is a pile of cards', line: 'Cards and months slide over each other', tab: 2, steps: () => [h => h.wait(900), async h => { if (pad()) { await h.scroll(Journal.now.roller, 460); return h.scroll(Journal.now.rollers[1], 190) } await h.scroll(Journal.now.roller, 700, 800); await h.scroll(Journal.now.roller, 1200, 700); await h.wait(500); await h.scroll(Journal.now.roller, -1800, 600); await h.wait(500) }, tap('[data-act=month-back]', 1300), tap('[data-act=month-next]', 1000)] },
  { key: 'build', name: 'Where this stands', line: 'Built, decided, not drawn here' }
]
const ideaNow = () => IDEAS.find(x => x.key === idea.key)

// ---- The page around it ------------------------------------------------------------------------
const VIEW = { kavita: 'series', lists: 'lists', journal: 'month', detail: 'book', open: 'epub', sheets: 'filters' }
function build() {
  run++
  moving.clear()
  Clock.jobs.length = 0
  layers.length = 0
  Object.assign(Reading, { now: null, reader: null, stage: null, film: null })
  Object.assign(Chrome, { tab: ideaNow().tab || 0, slide: null })
  Object.assign(Journal, { month: 11, visited: new Set() })
  State.reset()
  Library.source = +(idea.key === 'kavita')
  const d = device(), { w, h } = screen(), t = modes[mode]
  d.className = 'device ' + (pad() ? 'pad' : 'phone') + (still ? ' stillY' : '')
  d.dataset.mode = mode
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
/** A white clock on a book's colour, the page's own ink on a page. */
function status() {
  const l = topLayer(), { now, reader, film } = Reading, x = film?.x || 0, list = l instanceof ListPage, wide = pad(), under = l ? list || l instanceof SearchPage && Chrome.tab === 0 && !wide || l instanceof Detail && !wide : Chrome.tab === 0 && !wide
  // While a book opens, its colour covers the screen first and the page covers the colour.
  const sea = !!now && !reader && x > .2, on = now ? !reader && x < .86 && (sea || under) : under
  device().classList.toggle('darkpage', !!now?.comic && (!!reader || x > .75))
  device().classList.toggle('onfield', on)
  device().classList.toggle('halfY', on && wide && list && !sea)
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
    b('today:0', 'Current', !idea.today) + b('today:1', 'Loop 1.0', idea.today), [1, .5, .25, .1].map((r, k) => b('rate:' + r, ['1×', '½', '¼', '1/10'][k], Clock.rate === r)).join(''),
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
  form: v => { form = +v; build(); if (idea.today) today() }, mode: v => { mode = v; build(); if (idea.today) today() }, still: () => { still = !still; build() }, play, tempo: v => { TEMPO.ms = +v }
}

async function start() {
  await Promise.all(books.map(b => readHue(b.id)))
  await openKavita()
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
  addEventListener('keydown', e => {
    if (e.key === 'Escape') { back(); status() }
    const way = { ArrowRight: 1, ArrowLeft: -1 }[e.key]
    if (way && Reading.reader && !e.target.closest?.('aside,.bar')) return void Reading.turn(way * (Reading.now.rtl ? -1 : 1))
    // The page scrolls by itself, so the page keys go to it.
    if ((e.key === 'Enter' || e.key === ' ') && e.target.matches?.('[role=button]')) { e.preventDefault(); return void e.target.click() }
    if (Reading.now || !d.contains(e.target) || e.target.closest('input,.menu')) return
    const at = topLayer(), roller = at ? at.roller || at.fold?.roller : rollOf(e.target.closest('.columns > .roll')) || Chrome.roller()
    if (roller?.key(e.key)) e.preventDefault()
  })
  document.addEventListener('click', e => { const b = e.target.closest('[data-set]'); if (!b) return; const [k, v] = b.dataset.set.split(':'); SET[k](v); if (k !== 'step' && k !== 'play') drawPage() })
  setInterval(status, 120)
  window.lab = { B, toneStyle, warm, play, build, demo, back, advance, stepFrame, Clock, moving, layers, Library, Lists, Journal, Reading, Chrome, TEMPO, ACTS, IDEAS, State, LISTS, books, topLayer, rollOf, state: () => ({ idea: idea.key, form, mode, still, tab: Chrome.tab, layers: layers.length, moving: moving.size, reading: !!Reading.now, month: Journal.month }) }
  window.labReady = true
}
start()
