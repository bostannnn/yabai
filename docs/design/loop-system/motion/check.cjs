// Checks the built page in Chrome: node check.cjs [name…]
// Needs Playwright (or playwright-core) and a local Chrome. Neither is a dependency of this repository.
const path = require('node:path')
const { pathToFileURL } = require('node:url')
const { chromium } = (() => { try { return require('playwright') } catch { return require('playwright-core') } })()
const PAGE = pathToFileURL(path.join(__dirname, 'index.html')).href
const LOOP = pathToFileURL(path.join(__dirname, '../screens/Yabai.html')).href
const IDEAS = ['cover', 'over', 'panels', 'ledge', 'light', 'journal', 'fan', 'landed']
const NAMES = ['phone', '', 'tablet']
const failures = []
let count = 0

async function check(browser, name, options, run) {
  if (process.argv.length > 2 && !process.argv.slice(2).some(a => name.includes(a))) return
  const context = await browser.newContext({ viewport: { width: 1500, height: 1000 }, reducedMotion: options.reduced ? 'reduce' : 'no-preference' })
  const p = await context.newPage(), errors = []
  p.setDefaultTimeout(9000)
  p.on('pageerror', e => errors.push(e.message))
  p.on('console', m => m.type() === 'error' && errors.push(m.text()))
  p.on('request', r => /^(file|data|blob):/.test(r.url()) || errors.push('network: ' + r.url()))
  const ok = (value, text) => { count++; if (!value) failures.push(name + ': ' + text) }
  const t = {
    p, ok,
    async open(query) {
      await p.goto(PAGE + '?' + new URLSearchParams(query))
      await p.waitForFunction(() => window.labReady, null, { timeout: 25000 })
    },
    state: () => p.evaluate(() => lab.state()),
    /** A button by its accessible name, on the topmost surface that has it. */
    press: (text, within = '.device') => p.evaluate(([text, within]) => {
      const b = [...document.querySelectorAll(within + ' button')].findLast(b => (b.getAttribute('aria-label') || b.textContent).trim().startsWith(text) && b.getClientRects().length)
      if (!b) throw Error('no button ' + text)
      b.focus()
      b.click()
    }, [text, within]),
    click: q => p.evaluate(q => [...document.querySelectorAll('.device ' + q)].find(n => n.getClientRects().length).click(), q),
    rest: () => p.waitForFunction(() => { const s = lab.state(); return !s.demo && !s.moving && !s.leavers && !lab.Flight.now }, null, { timeout: 20000 }),
    wait: ms => p.waitForTimeout(ms),
    /** Nothing may be left over once the movement ends. */
    async clean(what) {
      await t.rest()
      await p.waitForFunction(() => !lab.state().ghosts, null, { timeout: 1500 }).catch(() => {})
      const left = await p.evaluate(() => {
        const found = [], open = lab.state().trail.length
        // While a panel is open its button stays away and the page behind stays back.
        for (const q of [...(open ? [] : ['.awayY', '.steppedY']), '.comingY', '.fallingY', '.flightY', '.castY', '.flyY', '.gridGhost', '.busyY', '.fanningY', '.oldY', '.underY', '.touchY', '.slidingY'])
          if (document.querySelector('.device' + q + ',.device ' + q)) found.push(q)
        const top = [...document.querySelectorAll('.device #flows>.flow>.paperFlow')].at(-1)
        if (top && (top.style.transform || top.style.clipPath || top.style.opacity === '0')) found.push('sheet still moved')
        for (const c of document.querySelectorAll('.device .tile .book')) if (getComputedStyle(c).opacity < 1) { found.push('faded cover'); break }
        const s = lab.state()
        if (s.ghosts || s.under) found.push('ghosts ' + s.ghosts + '/' + s.under)
        return found
      })
      ok(!left.length, what + ' left ' + left.join(', '))
    },
    /** Drags with a real pointer, in device units. */
    async drag(from, to, { steps = 12, hold = 0, up = true } = {}) {
      const at = await p.evaluate(() => { const d = document.querySelector('.holder .device, .device'), r = d.getBoundingClientRect(); return { x: r.x, y: r.y, s: r.width / d.offsetWidth } })
      const go = ([x, y]) => [at.x + x * at.s, at.y + y * at.s]
      await p.mouse.move(...go(from))
      await p.mouse.down()
      for (let i = 1; i <= steps; i++) {
        await p.mouse.move(...go([from[0] + (to[0] - from[0]) * i / steps, from[1] + (to[1] - from[1]) * i / steps]))
        await t.wait(16)
      }
      if (hold) await t.wait(hold)
      if (up) await p.mouse.up()
    }
  }
  const started = Date.now()
  try { await run(t) } catch (e) { failures.push(name + ': ' + e.message.split('\n')[0]) }
  for (const e of new Set(errors)) failures.push(name + ': ' + e)
  await context.close()
  console.log((failures.some(f => f.startsWith(name + ':')) ? 'FAIL ' : 'ok   ') + name + ' ' + ((Date.now() - started) / 1000).toFixed(1) + ' s')
}

const jobs = []
const add = (name, options, run) => jobs.push(b => check(b, name, options, run))

// Every idea plays to its end and leaves nothing behind.
for (const size of [0, 2]) for (const mode of ['graphite', 'paper']) for (const motion of size && mode === 'paper' ? ['on', 'reduce'] : ['on'])
  add('play ' + NAMES[size] + ' ' + mode + ' ' + motion, {}, async t => {
    await t.open({ idea: 'cover', size, mode, speed: 3, reduce: +(motion === 'reduce') })
    for (const idea of [...IDEAS, 'together']) {
      await t.p.evaluate(async idea => { lab.show(idea); await new Promise(r => setTimeout(r, 120)); lab.play() }, idea)
      await t.p.waitForFunction(() => !lab.state().demo && lab.state().view, null, { timeout: 25000 })
      await t.clean(idea)
      if (idea === 'together') t.ok(await t.p.evaluate(() => document.querySelectorAll('.labPath .doneY').length) >= 7, 'the path was not walked')
    }
  })

for (const size of [0, 2]) {
  const where = NAMES[size]
  add('interrupt ' + where, {}, async t => {
    await t.open({ idea: 'together', size })
    await t.p.evaluate(() => { lab.Lab.mix.add('panels'); return lab.restart() })
    // Open a book and change your mind at different moments.
    for (const ms of [40, 160, 320]) {
      await t.click('.hero .feature')
      await t.wait(ms)
      await t.p.keyboard.press('Escape')
      await t.clean('reader closed after ' + ms)
      t.ok(!(await t.state()).trail.length, 'reader still open after ' + ms)
    }
    for (const ms of [40, 140]) {
      await t.click('.shelf .tile')
      await t.wait(ms)
      await t.press('Close', '.detail')
      await t.wait(50)
      await t.click('.shelf .tile')
      await t.clean('details reopened after ' + ms)
      t.ok((await t.state()).trail.join() === 'detail', 'details not open')
      await t.press('Close', '.detail')
      await t.clean('details closed')
    }
    if (size) {
      for (const ms of [60, 180, 60]) { await t.click('.paneBtn'); await t.wait(ms) }
      await t.clean('pane toggled three times')
      t.ok((await t.state()).focused, 'pane should be covered')
      await t.click('.paneBtn')
      await t.clean('pane back')
    }
    // Rapid months: no tap may be lost.
    await t.p.evaluate(() => lab.run.home(2))
    await t.wait(300)
    for (let i = 0; i < 5; i++) { await t.press('Previous month'); await t.wait(35) }
    t.ok((await t.state()).period === 6, 'a tap on the month was lost')
    for (let i = 0; i < 2; i++) { await t.press('Next month'); await t.wait(35) }
    await t.clean('months')
    t.ok((await t.state()).period === 8, 'wrong month')
    t.ok(await t.p.evaluate(() => document.querySelector('.monthtitle').textContent.includes('September')), 'the title shows another month')
  })
  add('gestures ' + where, {}, async t => {
    await t.open({ idea: 'together', size })
    const state = () => t.p.evaluate(() => ({ month: lab.state().period, x: Math.max(...lab.Deck.slide.map(s => s.x % 1)), q: lab.Over.q?.x, trail: lab.state().trail.join() }))
    await t.p.evaluate(() => lab.run.home(2))
    await t.wait(700)
    const y = size ? 300 : 230, x = size ? 500 : 60, w = size ? 1200 : 380
    // The month follows the finger, returns when let go early and leaves when pushed far enough.
    await t.drag([x, y], [x + w * .2, y], { hold: 120, up: false })
    const held = await state()
    t.ok(held.x > .1 && held.x < .3, 'the month does not follow the finger: ' + held.x)
    await t.p.mouse.up()
    await t.clean('short swipe')
    t.ok((await state()).month === 11, 'a short swipe changed the month')
    await t.drag([x, y], [x + w * .5, y])
    await t.clean('swipe')
    t.ok((await state()).month === 10, 'a swipe did not change the month')
    await t.drag([x + w * .6, y], [x + w * .1, y])
    await t.clean('swipe back')
    t.ok((await state()).month === 11, 'a swipe back did not change the month')
    await t.p.evaluate(() => lab.run.home(0))
    await t.wait(400)
    if (size) {
      await t.drag([484, 400], [330, 400], { hold: 150, up: false })
      const q = (await state()).q
      t.ok(q > .3 && q < .5, 'the grid does not follow the finger: ' + q)
      await t.p.mouse.up()
      await t.clean('grid let go early')
      t.ok(!(await t.state()).focused, 'grid should have gone back')
      await t.drag([484, 400], [150, 400])
      await t.clean('grid dragged over')
      t.ok((await t.state()).focused, 'grid should cover the pane')
      await t.click('.paneBtn')
      await t.clean('pane shown again')
    } else {
      // Pull a sheet down by its head.
      await t.click('.shelf .tile')
      await t.clean('details')
      await t.drag([195, 90], [195, 190], { hold: 150 })
      await t.clean('sheet let go early')
      t.ok((await state()).trail === 'detail', 'the sheet closed too early')
      await t.drag([195, 90], [195, 460])
      await t.clean('sheet pulled down')
      t.ok(!(await state()).trail, 'the sheet did not close')
    }
    // Back from the edge while reading.
    await t.click('.hero .feature')
    await t.clean('reader')
    t.ok(await t.p.evaluate(() => { const r = document.querySelector('.device').getBoundingClientRect(); return !!document.elementFromPoint(r.x + r.width * .6, r.y + r.height / 2).closest('.immersive') }), 'the open page does not take touches')
    await t.drag([6, 400], [80, 400], { hold: 150 })
    await t.clean('edge let go early')
    t.ok((await state()).trail === 'reader', 'the edge gesture closed too early')
    await t.drag([6, 400], [260, 400])
    await t.clean('edge back')
    t.ok(!(await state()).trail, 'the edge gesture did not go back')
  })
  add('reduce ' + where, { reduced: true }, async t => {
    await t.open({ idea: 'together', size })
    t.ok(await t.p.evaluate(() => lab.Lab.reduce), 'the system setting is ignored')
    // Watch every frame: nothing may travel, turn or grow.
    await t.p.evaluate(() => {
      window.seen = new Set()
      const look = () => {
        for (const q of ['.flightY', '.busyY', '.castY', '.fanningY', '.steppedY', '.flyY', '.slidingY', '.wheelY']) if (document.querySelector('.device' + q + ',.device ' + q)) seen.add(q)
        for (const n of document.querySelectorAll('.device .paperFlow,.ghostsY .paperFlow')) if (/translate|scale/.test(n.style.transform)) seen.add('sheet moves')
        requestAnimationFrame(look)
      }
      look()
    })
    await t.click('.hero .feature')
    await t.wait(500)
    await t.press('Leave reader')
    await t.wait(400)
    await t.click('.shelf .tile')
    await t.wait(350)
    await t.press('Close', '.detail')
    await t.wait(300)
    if (size) { await t.click('.paneBtn'); await t.wait(300); await t.click('.paneBtn'); await t.wait(300) }
    await t.press('Library options', '.mast')
    await t.wait(300)
    await t.p.keyboard.press('Escape')
    await t.p.evaluate(() => lab.run.home(1))
    await t.wait(300)
    await t.click('.listRail .coverBtn')
    await t.wait(400)
    await t.press('Back', '.stage')
    await t.p.evaluate(() => lab.run.home(2))
    await t.wait(300)
    await t.press('Previous month')
    await t.wait(300)
    const seen = await t.p.evaluate(() => [...window.seen])
    t.ok(!seen.length, 'still moves: ' + seen.join(', '))
    await t.clean('reduce')
  })
  // With motion set to Today the page is Loop as it stands, element by element.
  add('today ' + where, { reduced: true }, async t => {
    const boxes = () => t.p.evaluate(() => {
      const d = document.querySelector('.holder .device, .device'), r = d.getBoundingClientRect(), s = r.width / d.offsetWidth
      return [...d.querySelectorAll('.hero *,.shelfwrap *,.titlebar *,.grid .tile *,.mast *,nav *,.railnav *')].filter(n => n.getClientRects().length && !n.closest('svg') && !n.closest('.markY')).map(n => { const b = n.getBoundingClientRect(); return [n.tagName, (b.x - r.x) / s, (b.y - r.y) / s, b.width / s, b.height / s] })
    })
    await t.p.goto(LOOP + '?' + new URLSearchParams({ view: 'library', size, mode: 'graphite', os: size ? 'Android' : 'iOS' }))
    await t.p.waitForFunction(() => window.studyReady, null, { timeout: 25000 })
    await t.wait(400)
    const loop = await boxes()
    await t.open({ idea: 'together', size, mode: 'graphite', motion: 'off' })
    await t.wait(400)
    // The badge for "on this device" is left out: here more books are ready, so that they open at once.
    const here = await boxes(), off = here.filter((b, i) => b.some((v, k) => k ? Math.abs(v - loop[i]?.[k]) > 1.5 : v !== loop[i]?.[0]))
    t.ok(loop.length > 60 && here.length === loop.length && off.length <= loop.length * .01, 'differs from Loop: ' + off.length + ' of ' + loop.length + ' (' + here.length + '), first ' + off[0] + ' for ' + loop[here.indexOf(off[0])])
    t.ok(!(await t.p.evaluate(() => /ledgesY|litY|overY|sheetY6|deckOnY/.test(document.querySelector('.device').className))), 'an idea is still on')
  })
  add('keyboard ' + where, {}, async t => {
    await t.open({ idea: 'panels', size })
    const focus = () => t.p.evaluate(() => { const a = document.activeElement; return (a.getAttribute('aria-label') || a.textContent || '').trim().slice(0, 40) })
    await t.p.keyboard.press('Tab')
    await t.p.keyboard.press('Tab')
    t.ok(await t.p.evaluate(() => !!document.activeElement.closest('.labIdeas') || !!document.activeElement.closest('.labBar')), 'Tab does not reach the page controls')
    await t.p.evaluate(() => { const b = [...document.querySelectorAll('.device .mast button')].find(b => b.getAttribute('aria-label') === 'Library options'); b.focus() })
    await t.p.keyboard.press('Enter')
    await t.clean('opened with Enter')
    t.ok((await t.state()).trail.length === 1, 'Enter does not open the panel')
    t.ok(await t.p.evaluate(() => !!document.activeElement.closest('.scrimY')), 'focus is not in the panel')
    await t.p.keyboard.press('Escape')
    await t.clean('closed with Escape')
    t.ok(await focus() === 'Library options', 'focus went to "' + await focus() + '"')
    await t.p.focus('#labList [data-view=journal]')
    await t.p.keyboard.press('Enter')
    await t.wait(300)
    t.ok((await t.state()).view === 'journal', 'an idea does not open with Enter')
    t.ok(await t.p.evaluate(() => document.activeElement.dataset.view === 'journal'), 'focus is lost when an idea is chosen')
    await t.press('Previous month')
    await t.clean('month')
    t.ok(await focus() === 'Previous month', 'focus is lost when the month changes')
  })
}
// The lines and the light must not make anything hard to read, whatever the cover.
for (const mode of ['graphite', 'paper']) add('contrast ' + mode, {}, async t => {
  await t.open({ idea: 'light', size: 0, mode })
  const worst = await t.p.evaluate(async () => {
    const ink = document.createElement('canvas').getContext('2d', { willReadFrequently: true })
    const rgb = c => { ink.clearRect(0, 0, 1, 1); ink.fillStyle = c; ink.fillRect(0, 0, 1, 1); return [...ink.getImageData(0, 0, 1, 1).data].slice(0, 3) }
    const lum = c => { const [r, g, b] = c.map(v => { v /= 255; return v <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4 }); return .2126 * r + .7152 * g + .0722 * b }
    const ratio = (a, b) => { const [x, y] = [lum(a), lum(b)].sort((m, n) => n - m); return (x + .05) / (y + .05) }
    let low = [99]
    for (let i = 1; i <= 36; i++) {
      lab.run.detail(i)
      await new Promise(r => setTimeout(r, 40))
      const lamp = [...document.querySelectorAll('#flows .lampY')].at(-1), dot = document.createElement('i')
      if (!lamp) return ['no light on book ' + i]
      const style = getComputedStyle(lamp)
      lamp.append(dot)
      dot.style.background = 'color-mix(in srgb,var(--l1) ' + style.getPropertyValue('--glow') + ',' + style.getPropertyValue('--bg') + ')'
      const under = rgb(getComputedStyle(dot).backgroundColor)
      for (const n of lamp.parentNode.querySelectorAll('.bookTop *,.roll p,.roll small')) {
        if (![...n.childNodes].some(c => c.nodeType === 3 && c.data.trim()) || n.closest('.jacket,.cover,.book')) continue
        const r = ratio(rgb(getComputedStyle(n).color), under)
        if (r < low[0]) low = [r, i, n.textContent.trim().slice(0, 30)]
      }
    }
    return low
  })
  t.ok(worst[0] >= 4.5 && worst[0] < 99, 'lowest contrast ' + worst.join(' · '))
})
add('narrow window', {}, async t => {
  for (const [width, size] of [[390, 0], [820, 0], [1100, 2]]) {
    await t.p.setViewportSize({ width, height: 900 })
    await t.open({ idea: 'together', size })
    const over = await t.p.evaluate(() => document.documentElement.scrollWidth - innerWidth)
    t.ok(over <= 1, 'the page is ' + over + ' px too wide at ' + width)
  }
})
add('links', {}, async t => {
  await t.open({ idea: 'nothing', size: 1 })
  const s = await t.p.evaluate(() => ({ ...lab.state(), on: [...document.querySelectorAll('.labBar [aria-pressed=true]')].map(b => b.textContent.trim()) }))
  t.ok(s.form === 2 && s.on.includes('Tablet'), 'a link to any other size does not open the landscape tablet: ' + s.on)
  t.ok(s.view === 'cover', 'a link to an unknown idea opens ' + s.view)
})

;(async () => {
  const browser = await chromium.launch({ channel: 'chrome' }), queue = jobs.slice()
  await Promise.all(Array.from({ length: 5 }, async () => { while (queue.length) await queue.shift()(browser) }))
  await browser.close()
  console.log(failures.length ? '\n' + failures.join('\n') : '\n' + count + ' checks passed')
  process.exitCode = failures.length ? 1 : 0
})()
