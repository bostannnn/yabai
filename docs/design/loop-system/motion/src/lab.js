// ---- The page around the prototype ---------------------------------------------------------------
const VIEWS = [...IDEAS, 'together', 'ranking']
let opened = null, ticks = new Set(), demo = null

const query = new URLSearchParams(location.search)
const startScene = { cover: 0, over: 0, panels: 0, ledge: 0, light: 0, journal: 2, fan: 1, landed: 0, together: 0, ranking: 0 }

resize = function () {
  const d = D2(), [w, h] = dims[form], room = $('main').getBoundingClientRect(), narrow = innerWidth < 900
  const high = narrow ? innerHeight - 40 : Math.max(420, innerHeight - $('.labBar').offsetHeight - 44)
  const s = Math.min((room.width - (narrow ? 20 : 48)) / w, high / h, 1.1)
  d.style.transform = 'scale(' + s + ')'
  d.style.width = w + 'px'
  d.style.height = h + 'px'
  Object.assign(d.parentNode.style, { width: w * s + 'px', height: h * s + 'px', borderRadius: (form ? 26 : 46) * s + 'px' })
  document.body.classList.toggle('wideLab', !!form)
  fit(2)
}

const snap = () => ({ now: books.map(b => [b.percent, b.spot]), order: order.slice(), reading: reading.slice(), done: done.slice(), minutes: { ...minutes } })
async function restart() {
  demo = null
  Clock.queue.length = 0
  moving.clear()
  for (const p of [...panels.values(), ...leavers]) p.release()
  panels.clear()
  leavers.clear()
  Flight.now = null
  Flight.pulling = false
  readingFrom = null
  tapped = null
  ghosts.replaceChildren()
  underlay.replaceChildren()
  showUnder(null)
  Over.slide && Over.reset()
  $('.toastY', D2())?.remove()
  trail.length = 0
  period = 11
  annual = false
  offline = false
  focused = false
  term = ''
  picks = {}
  states[1].finished = false
  books.forEach((b, i) => { b.percent = opened.now[i][0]; b.spot = opened.now[i][1] })
  reading.splice(0, 99, ...opened.reading)
  done = opened.done.slice()
  Deck.reset()
  const kept = hush(true)
  await selectBook(5)
  order = opened.order.slice()
  hush(kept)
  const scene = startScene[Lab.view]
  screenId = -1
  home(scene === 1 ? 0 : scene)
  if (scene === 1) home(1)
  if (Lab.view === 'light') detail(5)
  select('.scroller').scrollTop = 0
  select('.journal').scrollTop = 0
  panels.forEach(p => { p.p.x = p.p.goal = 1; moving.delete(p.p); p.rest(); p.draw() })
  drawBack()
  ticks.clear()
  drawLab()
}

function apply() {
  paused = Lab.reduce
  document.body.classList.toggle('paused', Lab.reduce)
  document.body.classList.toggle('todayY', Lab.today)
  renderJournal(true)
  paint()
  drawLab()
}

// -- What is on the page --
const labButton = (attr, text, active, cls = '') => '<button ' + attr + ' class="' + cls + '" aria-pressed="' + !!active + '">' + text + '</button>'
const para = t => '<p>' + t + '</p>'
function drawLab() {
  const held = document.activeElement?.closest?.('#labList button,.labNote button'), key = held && Object.entries(held.dataset)[0]
  $('#labList').innerHTML = VIEWS.map((k, n) => '<button data-view="' + k + '" aria-current="' + (Lab.view === k ? 'page' : 'false') + '"><i>' + (n < IDEAS.length ? n + 1 : '') + '</i><span>' + NOTES[k].name + '<small>' + NOTES[k].line + '</small></span></button>').join('')
  const press = (q, yes) => $$(q).forEach(b => b.setAttribute('aria-pressed', yes(b)))
  press('[data-speed]', b => +b.dataset.speed === Clock.rate)
  press('[data-form]', b => +b.dataset.form === form)
  press('[data-mode]', b => b.dataset.mode === themes[theme].key)
  press('[data-act=new]', () => !Lab.today)
  press('[data-act=today]', () => Lab.today)
  press('[data-act=pause]', () => Clock.paused)
  press('[data-act=reduce]', () => Lab.reduce)
  $('[data-act=frame]').disabled = !Clock.paused
  const n = NOTES[Lab.view], wide = form === 2
  const extra = Lab.view === 'cover' ? '<div class="labSet" role="group" aria-label="How the book opens">' + labButton('data-open="turn"', 'Opens like a book', Lab.open === 'turn') + labButton('data-open="dissolve"', 'Fades into the page', Lab.open === 'dissolve') + '</div><div class="labSet">' + labButton('data-act="slow"', 'Page not ready yet', Lab.slow) + '</div>'
    : Lab.view === 'journal' ? '<div class="labSet">' + labButton('data-act="roll"', 'Figures roll', Lab.roll) + '</div>'
    : Lab.view === 'together' ? '<div class="labMix">' + IDEAS.map(k => labButton('data-mix="' + k + '"', NOTES[k].name, Lab.mix.has(k))).join('') + '</div>' : ''
  $('.labNote').innerHTML = (Lab.view === 'ranking' ? '<h2>' + n.name + '</h2>' + n.html :
    '<h2>' + n.name + '</h2>' + para(n.what) +
    '<div class="labPlay"><button data-act="play">Play it</button><button data-act="again">Start over</button></div>' + extra +
    '<h3>Try</h3><ul>' + (n.tryWide && wide ? n.tryWide : n.try).map(t => '<li>' + t + '</li>').join('') + '</ul>' +
    (Lab.view === 'together' ? '<h3>The path</h3><ol class="labPath">' + PATH.map(([k, t]) => '<li class="' + (ticks.has(k) ? 'doneY' : '') + '">' + t + '</li>').join('') + '</ol>' : '') +
    (n.verdict ? '<h3>My view</h3>' + para('<b>' + n.verdict + '</b> ' + n.why) : '') +
    (n.today ? '<h3>Today</h3>' + para(n.today) + '<h3>Reduce Motion</h3>' + para(n.reduce) + '<h3>Values</h3><ul>' + n.values.map(t => '<li>' + t + '</li>').join('') + '</ul><h3>Compose</h3>' + para(n.compose) + '<h3>SwiftUI</h3>' + para(n.swift) + '<h3>Risk on the tablet</h3>' + para(n.risk) + '<h3>Size</h3>' + para(n.size) : ''))
  if (key) $(':is(#labList,.labNote) [data-' + key[0] + '="' + key[1] + '"]')?.focus({ preventScroll: true })
}

const PATH = [['scroll', 'Scroll the Library'], ['open', 'Open a book'], ['turn', 'Turn a page'], ['back', 'Go back'], ['lists', 'Open Lists'], ['list', 'Open one list'], ['journal', 'Open the Journal'], ['month', 'Change the month']]
function track() {
  if (Lab.view !== 'together') return
  const was = ticks.size, k = top()?.key, add = x => ticks.add(x)
  if (select('.scroller').scrollTop > 120 || Over.slide) add('scroll')
  if (k === 'reader') add('open')
  if (k === 'reader' && R().changed) add('turn')
  if (ticks.has('turn') && !trail.length) add('back')
  if (k === 'lists') add('lists')
  if (k === 'list') add('list')
  if (screenId === 2 && !trail.length) add('journal')
  if (period !== 11 && screenId === 2) add('month')
  if (ticks.size !== was) drawLab()
}

// -- Play it: the same taps a person would make, with a dot that shows where --
const wait = ms => new Promise(r => after(ms, r))
async function tap(q, d = 520) {
  const run = demo, n = typeof q === 'function' ? q() : $$(q, D2()).find(x => x.getClientRects().length)
  if (!run || !n) return
  const c = mid(box(n)), dot = el('<i class="touchY"></i>')
  dot.style.cssText = 'left:' + px(c.x) + ';top:' + px(c.y)
  ghosts.append(dot)
  await wait(d)
  dot.remove()
  if (demo !== run || !n.isConnected) return
  noteTap({ target: n })
  n.click()
}
function glide(to, ms = 900) {
  const sc = select('.scroller'), from = sc.scrollTop
  return new Promise(r => {
    const t0 = Clock.now, job = () => {
      const p = ramp((Clock.now - t0) / ms, 0, 1)
      sc.scrollTop = mix(from, to, p)
      p < 1 && demo ? after(1, job) : r()
    }
    job()
  })
}
const listNamed = t => () => $$('.listRail .coverBtn', D2()).find(b => b.textContent.includes(t))
const button = (name, within = '') => () => $$(within + ' button', D2()).findLast(b => (b.getAttribute('aria-label') || b.textContent).trim().startsWith(name) && b.getClientRects().length)
const DEMOS = {
  async cover() {
    await tap('.hero .feature'); await wait(1300)
    await tap(button('Leave reader')); await wait(1200)
    if (!form) await glide(320)
    await tap(() => $$('.grid .tile', D2())[form ? 2 : 1]); await wait(1200)
    await tap(button('Close', '.detail')); await wait(300)
  },
  async over() {
    if (form) { await tap('.paneBtn'); await wait(1300); await tap('.paneBtn'); return }
    await glide(620, 1300); await wait(700); await glide(0, 1100)
  },
  async panels() {
    await tap(button('Library options', '.mast')); await wait(900)
    await tap(button('Sort')); await wait(900)
    await tap(button('Back', '.scrimY')); await wait(700)
    await tap(button('Close', '.scrimY'))
  },
  async ledge() {
    for (const k of form ? [0, 1, 2] : [0, 1]) {
      const c = $$('.shelf .tile .book', D2())[k]
      if (!c || !moves('ledge')) return
      c.style.setProperty('--tx', .4)
      const s = c.press ??= new Spring(0, x => c.style.setProperty('--press', x.toFixed(3)), FAST)
      s.to(1); await wait(260); s.to(0); await wait(320)
    }
  },
  async light() {
    await wait(300); await tap(button('Close', '.detail')); await wait(700)
    await tap(() => $$('.shelf .tile', D2())[2]); await wait(1200)
    await tap(button('Close', '.detail')); await wait(500)
    home(1); await wait(900); await tap(listNamed('Across the meridian'))
  },
  async journal() {
    home(0); await wait(260); home(2); await wait(1300)
    for (const d of [-1, -1, -1]) { shift(d); await wait(170) }
    await wait(1100); shift(1); await wait(700); shift(1)
  },
  async fan() {
    await tap(listNamed('Across the meridian')); await wait(1500)
    await tap(button('Back', '.stage')); await wait(1100)
    home(0); await wait(400)
    begin(3); await wait(1200)
    await tap(button('Finish book')); await wait(900)
    await tap(button('Back to library'))
  },
  async landed() {
    await tap('.hero .feature'); await wait(1200)
    for (let k = 0; k < 2; k++) { turn(1); await wait(380) }
    await tap(button('Leave reader'))
  },
  async together() {
    if (!form) { await glide(560, 1200); await wait(500); await glide(0, 800) } else { await tap('.paneBtn'); await wait(900); await tap('.paneBtn') }
    await wait(500); await tap('.hero .feature'); await wait(1200)
    turn(1); await wait(500); turn(1); await wait(500)
    await tap(button('Leave reader')); await wait(1700)
    await tap(button('Lists', form ? '.railnav' : 'nav')); await wait(900)
    await tap(listNamed('Across the meridian')); await wait(1500)
    await tap(button('Journal', form ? '.railnav' : 'nav')); await wait(1300)
    await tap(button('Previous month')); await wait(900)
    await tap(button('Previous month'))
  }
}
async function play() {
  await restart()
  if (!DEMOS[Lab.view]) return
  const mine = demo = {}
  await wait(250)
  await DEMOS[Lab.view]()
  if (demo === mine) demo = null
}

function show(view) {
  Lab.view = view
  document.body.dataset.idea = view
  restart()
  try {
    const u = new URL(location.href)
    u.searchParams.set('idea', view)
    history.replaceState(null, '', u)
  } catch { /* A page opened from disk may not rewrite its address. */ }
}

function labClick(e) {
  const b = e.target.closest('button')
  if (!b) return
  const { view, act, speed, form: f, mode, open, mix: m } = b.dataset
  if (view) return show(view)
  if (speed) Clock.rate = +speed
  if (f) { size(+f); platform = +f ? 'Android' : 'iOS'; restart() }
  if (mode) pickTheme(mode)
  if (open) Lab.open = open
  if (m) { Lab.mix.has(m) ? Lab.mix.delete(m) : Lab.mix.add(m); restart() }
  if (act === 'new' || act === 'today') { Lab.today = act === 'today'; restart().then(apply) }
  if (act === 'pause') Clock.paused = !Clock.paused
  if (act === 'frame') stepFrame()
  if (act === 'reduce') { Lab.reduce = !Lab.reduce; restart().then(apply) }
  if (act === 'slow') Lab.slow = !Lab.slow
  if (act === 'roll') { Lab.roll = !Lab.roll; home(0); home(2) }
  if (act === 'play') play()
  if (act === 'again') restart()
  drawLab()
}

function idle() {
  track()
  requestAnimationFrame(idle)
}

const startLoop = start
start = async function () {
  await startLoop()
  const d = D2()
  underlay = el('<div class="underlayY"></div>')
  ghosts = el('<div class="ghostsY" aria-hidden="true"></div>')
  d.append(underlay, ghosts)
  readyBooks = new Set([...readyBooks, 5, 17, ...order.slice(0, 12)])
  opened = snap()
  await Promise.all(all.map(extract))
  Over.setup()
  Deck.grab(select('.journal'))
  pressing(d)
  keepShelves()
  edgeBack(d)
  d.addEventListener('pointerdown', e => { if (ownPull() && e.target.closest('.scrimY')) e.stopPropagation() })
  d.addEventListener('pointerdown', () => { if (demo) demo = null }, true)
  d.addEventListener('click', noteTap, true)
  window.addEventListener('click', e => {
    if (performance.now() - swallow < 120 && d.contains(e.target)) {
      e.preventDefault()
      e.stopImmediatePropagation()
    }
  }, true)
  for (const q of ['.labIdeas', '.labBar', '.labNote']) $(q).addEventListener('click', labClick)
  window.addEventListener('resize', () => resize())
  document.body.classList.add('labY')
  if (query.has('speed')) Clock.rate = +query.get('speed') || 1
  if (query.has('reduce')) Lab.reduce = query.get('reduce') === '1'
  if (query.get('motion') === 'off') Lab.today = true
  Lab.view = VIEWS.includes(query.get('idea')) ? query.get('idea') : 'cover'
  document.body.dataset.idea = Lab.view
  if (form === 1) { size(2); platform = 'Android' }
  resize()
  await restart()
  apply()
  idle()
  window.lab = { run: { begin, home, turn, shift, detail }, Lab, Clock, stepFrame, advance, followClock, play, show, restart, apply, panels, Flight, Over, Deck, moving, trail, state: () => ({ view: Lab.view, trail: trail.map(t => t.key), form, period, focused, moving: moving.size, ghosts: ghosts.childElementCount, under: underlay.childElementCount, leavers: leavers.size, current, demo: !!demo }) }
  window.labReady = true
}
