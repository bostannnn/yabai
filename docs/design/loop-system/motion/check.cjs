// Checks the built page in Chrome: node check.cjs [part of a group's name…]
// Needs Playwright (or playwright-core) and a local Chrome. Neither is a dependency of this repository.
const path = require('node:path')
const { pathToFileURL } = require('node:url')
const { chromium } = (() => { try { return require('playwright') } catch { return require('playwright-core') } })()
const PAGE = pathToFileURL(path.join(__dirname, 'index.html')).href
const IDEAS = ['all', 'over', 'reel', 'open', 'detail', 'sheets', 'lists', 'journal']
const SIZE = { phone: '0', tablet: '2' }
const failures = [], groups = []
let count = 0
const group = (name, options, run) => groups.push({ name, options, run })

async function runGroup(browser, { name, options, run }) {
  const context = await browser.newContext({ viewport: options.view || { width: 1700, height: 1000 }, reducedMotion: options.reduced ? 'reduce' : 'no-preference' })
  const p = await context.newPage(), errors = []
  p.setDefaultTimeout(9000)
  p.on('pageerror', e => errors.push(e.message))
  p.on('console', m => m.type() === 'error' && errors.push(m.text()))
  p.on('request', r => /^(file|data|blob):/.test(r.url()) || errors.push('network: ' + r.url()))
  const t = {
    p,
    ok(value, text) { count++; if (!value) failures.push(name + ': ' + text) },
    near(a, b, by, text) { t.ok(Math.abs(a - b) <= by, text + ' (' + (+a).toFixed(1) + ' and ' + (+b).toFixed(1) + ')') },
    async open(query) {
      await p.goto(PAGE + '?' + new URLSearchParams(query))
      await p.waitForFunction(() => window.labReady, null, { timeout: 25000 })
      await p.evaluate(() => {
        window.D = () => document.querySelector('.device')
        window.seen = q => [...D().querySelectorAll(q)].find(n => n.getClientRects().length && getComputedStyle(n).visibility !== 'hidden')
        /** Where an element is, in the device's own units. */
        window.at = q => { const n = typeof q === 'string' ? seen(q) : q; if (!n) return null; const d = D().getBoundingClientRect(), s = d.width / D().offsetWidth, r = n.getBoundingClientRect(); return { x: (r.x - d.x) / s, y: (r.y - d.y) / s, w: r.width / s, h: r.height / s } }
        window.frames = n => { for (let k = 0; k < n; k++) lab.stepFrame() }
      })
    },
    state: () => p.evaluate(() => lab.state()),
    at: q => p.evaluate(q => at(q), q),
    rest: () => p.waitForFunction(() => !lab.moving.size, null, { timeout: 12000 }),
    wait: ms => p.waitForTimeout(ms),
    /** From device units to the window, for a real pointer. */
    async win(x, y) { return p.evaluate(([x, y]) => { const d = D().getBoundingClientRect(), s = d.width / D().offsetWidth; return [d.x + x * s, d.y + y * s] }, [x, y]) },
    async tap(q) {
      const b = await p.evaluate(q => at(q), q)
      if (!b) throw Error('nothing to tap: ' + q)
      await p.mouse.click(...await t.win(b.x + b.w / 2, b.y + b.h / 2))
    },
    async drag(x0, y0, x1, y1, { steps = 12, hold = false } = {}) {
      await p.mouse.move(...await t.win(x0, y0))
      await p.mouse.down()
      for (let k = 1; k <= steps; k++) await p.mouse.move(...await t.win(x0 + (x1 - x0) * k / steps, y0 + (y1 - y0) * k / steps))
      if (!hold) await p.mouse.up()
    }
  }
  try { await run(t) } catch (e) { failures.push(name + ': stopped, ' + e.message.split('\n')[0]) }
  for (const e of new Set(errors)) failures.push(name + ': console, ' + e.slice(0, 200))
  await context.close()
}

// ---- Every idea shows itself, in both sizes and themes ----
for (const [device, size] of Object.entries(SIZE)) for (const mode of ['graphite', 'paper']) for (const half of [0, 1]) {
  group(['demo', device, mode, half + 1].join(' '), {}, async ({ p, ok, open }) => {
    for (const idea of half ? IDEAS.slice(1) : IDEAS.slice(0, 1)) {
      await open({ idea, size, mode, speed: 3 })
      const done = await p.evaluate(async key => {
        const steps = lab.IDEAS.find(x => x.key === key).steps()
        let last = 0
        await lab.demo([...steps, () => { last = 1 }])
        return last
      }, idea)
      ok(done, idea + ' did not play to its end')
      await p.waitForFunction(() => !lab.moving.size, null, { timeout: 9000 })
      const left = await p.evaluate(() => ({ s: lab.state(), stage: !!D().querySelector('.flight'), gone: D().querySelectorAll('.gone').length, dot: !!D().querySelector('.touch'), root: document.querySelector('.root').style.transform, layer: D().querySelectorAll('.layer').length }))
      ok(!left.s.layers && !left.s.reading && !left.stage && !left.gone && !left.dot && !left.root && !left.layer, idea + ' left something behind: ' + JSON.stringify(left))
    }
  })
}

// ---- The Library slides over the book ----
group('over phone', {}, async ({ p, ok, near, open, at, rest, wait, drag }) => {
  await open({ size: 0 })
  const rest0 = await at('.library .reel .front')
  await drag(300, 620, 300, 420, { steps: 14, hold: true })
  const half = await p.evaluate(() => ({ y: seen('.library .fold>.roll').scrollTop, w: at('.library .reel .front').w }))
  ok(half.y > 120 && half.w < rest0.w && half.w > 40, 'the sheet does not follow the finger')
  await p.mouse.up()
  await wait(1400); await rest()
  near(await p.evaluate(() => Math.min(seen('.library .fold>.roll').scrollTop, 388)), 388, 1, 'it stopped half way')
  const bar = await at('.library .reel .front')
  near(bar.w, 34, .5, 'cover in the bar')
  near(bar.y, 49, .5, 'place in the bar'); near(rest0.y, 112, .5, 'place at rest')
  ok(await p.evaluate(() => { const n = [...document.querySelectorAll('.library .tell')].find(x => getComputedStyle(x).visibility !== 'hidden'); return n.textContent.startsWith('Glass Meridian') && n.parentNode.style.opacity > .95 }), 'the bar does not name the book')
  ok(await p.evaluate(() => seen('.library .stick').getBoundingClientRect().top >= seen('.library .lip').getBoundingClientRect().top - 1), 'the title is not under the sheet’s edge')
  await p.evaluate(() => { seen('.library .fold>.roll').scrollTop = 0 })
  await wait(120)
  const back = await at('.library .reel .front')
  near(back.x, rest0.x, .2, 'x after coming back'); near(back.w, rest0.w, .2, 'width after coming back')
})
group('over tablet', {}, async ({ p, ok, near, open, at, rest, wait, drag, tap }) => {
  await open({ size: 2 })
  await drag(505, 400, 380, 400, { hold: true })
  const x = await p.evaluate(() => at('.library .front:not(.cov)').x)
  near(x, 376, 8, 'the sheet does not follow the finger')
  await p.mouse.up(); await rest()
  const q = await p.evaluate(() => at('.library .front:not(.cov)').x)
  ok(Math.abs(q - 196) < 1 || Math.abs(q - 496) < 1, 'it stopped half way')
  await p.evaluate(() => { lab.Library.fold.go(1) }); await rest()
  const grid = await p.evaluate(() => { const t = [...document.querySelectorAll('.library .spread .tile')].map(n => at(n)); return { row: t.filter(b => Math.abs(b.y - t[0].y) < 2).length, right: Math.max(...t.map(b => b.x + b.w)), hidden: [...document.querySelectorAll('.library .spread .tile')].filter(n => n.style.opacity < 1).length } })
  ok(grid.row === 6 && grid.right < 1280 && !grid.hidden, 'wide grid: ' + JSON.stringify(grid))
  // Far down the page the same books stay in view.
  await p.evaluate(() => { seen('.library .front>.roll').scrollTop = 700 }); await wait(80)
  const first = () => p.evaluate(() => { const top = at('.library .front>.roll').y; return [...document.querySelectorAll('.library .spread .tile')].filter(n => at(n).y > top - 90).slice(0, 8).map(n => +n.dataset.id) })
  const was = await first()
  await tap('.library [aria-label="Reading pane"]'); await rest()
  const now = await first()
  ok(was.some(i => now.includes(i)), 'other books after the pane opened: ' + was + ' / ' + now)
})

// ---- The pile of books ----
for (const [device, size, x] of [['phone', 0, 195], ['tablet', 2, 292]]) group('reel ' + device, {}, async ({ p, ok, near, open, at, rest, drag, tap }) => {
  await open({ size })
  const id = () => p.evaluate(() => lab.Library.fold.reel.id), home = await at('.library .reel .front'), first = await id()
  await drag(x + 40, 260, x - 80, 260, { hold: true, steps: 16 })
  const mid = await p.evaluate(() => lab.Library.fold.reel.c.x)
  ok(mid > .3 && mid < 1, 'the cover does not follow the finger: ' + mid)
  await p.mouse.up()
  // Catch it while it moves: no jump.
  const jump = await p.evaluate(async () => { const c = lab.Library.fold.reel.c; let last = c.x, most = 0; for (let k = 0; k < 40; k++) { await new Promise(requestAnimationFrame); most = Math.max(most, Math.abs(c.x - last)); last = c.x } return most })
  ok(jump < .2, 'the pile jumps: ' + jump.toFixed(2))
  await rest()
  ok(await id() !== first, 'a swipe did not turn to the next book')
  const now = await at('.library .reel .front')
  near(now.x, home.x, .2, 'the front cover rests elsewhere'); near(now.w, home.w, .2, 'the front cover has another size')
  const title = await p.evaluate(() => [...document.querySelectorAll('.library .say')].filter(n => getComputedStyle(n).visibility !== 'hidden' && n.style.opacity > .9).length)
  ok(title === 1, 'titles in view: ' + title)
  await tap('.library .reel [data-id="' + first + '"]'); await rest()
  ok(await id() === first, 'a tap on the side cover did not bring it forward')
  ok(!(await p.evaluate(() => lab.state().reading)), 'that tap opened the book')
})

// ---- The book opens ----
for (const [device, size, w, h] of [['phone', 0, 390, 844], ['tablet', 2, 640, 800]]) {
  group('open ' + device, {}, async ({ p, ok, near, open, at, rest, tap, drag, wait }) => {
    await open({ size })
    const home = await at('.library .reel .front')
    const film = await p.evaluate(() => {
      lab.Clock.paused = true
      seen('.library .reel .front').click()
      const n = D().querySelector('.vol'), all = []
      const pose = () => ({ x: lab.Reading.film.x, w: parseFloat(n.style.width), h: parseFloat(n.style.height), t: n.style.transform })
      all.push(pose())
      for (let k = 0; k < 400 && !lab.Reading.reader; k++) { frames(1); all.push(pose()) }
      return { all, count: all.length }
    })
    const f0 = film.all[0], f1 = film.all.at(-1)
    near(f0.w, home.w, .3, 'first frame, width'); near(parseFloat(f0.t.slice(10)), home.x, .3, 'first frame, x')
    near(f1.w, w, .6, 'last frame, width'); near(f1.h, h, .6, 'last frame, height')
    near(film.count * 1000 / 60, 1680, 90, 'time to open')
    ok(film.all.every((f, k) => !k || f.x >= film.all[k - 1].x), 'it runs backwards on the way in')
    ok(film.all.every((f, k) => !k || Math.abs(f.w - film.all[k - 1].w) < 26), 'the book jumps in size')
    await p.evaluate(() => { lab.Clock.paused = false }); await wait(700)
    const bars = await p.evaluate(() => ({ on: D().querySelector('.reader').classList.contains('barsY'), focus: D().querySelector('.reader').contains(document.activeElement), root: D().querySelector('.root').inert, bar: at('.reader>header'), title: at('.reader .pg:nth-child(2) small') }))
    ok(bars.on && bars.focus && bars.root, 'the reader is not in charge')
    ok(bars.title.y > bars.bar.y + bars.bar.h, 'the bar covers the text')
    // Turn a page with the finger, then the arrows.
    const page = () => p.evaluate(() => lab.Reading.chapter), n0 = await page(), mid = size ? 640 : 195
    await drag(mid + 100, 600, mid - 120, 600); await rest()
    ok(await page() !== n0, 'a swipe did not turn the page')
    await p.keyboard.press('ArrowLeft'); await rest()
    ok(await page() === n0, 'the arrow did not turn back')
    // Hold it half open from the edge, change your mind, then let it close.
    await drag(8, 500, 230, 500, { hold: true })
    const half = await p.evaluate(() => ({ x: lab.Reading.film.x, vol: !!D().querySelector('.vol') }))
    ok(half.vol && half.x > .5 && half.x < .9, 'the edge does not hold the book: ' + JSON.stringify(half))
    await p.mouse.move(...await p.evaluate(() => { const d = D().getBoundingClientRect(), s = d.width / D().offsetWidth; return [d.x + 40 * s, d.y + 500 * s] }), { steps: 6 }); await wait(140)
    await p.mouse.up(); await rest(); await wait(100)
    ok(await p.evaluate(() => lab.state().reading && !D().querySelector('.flight') && getComputedStyle(D().querySelector('.reader')).visibility === 'visible'), 'letting go did not return to the page')
    await drag(8, 500, 260, 500); await rest(); await wait(80)
    const back = await at('.library .reel .front')
    ok(!(await p.evaluate(() => lab.state().reading)), 'the book did not close')
    near(back.x, home.x, .3, 'the cover is not back, x'); near(back.w, home.w, .3, 'the cover is not back, width')
  })
  group('turn round ' + device, {}, async ({ p, ok, open, rest, wait }) => {
    await open({ size })
    for (const ms of [250, 700, 1200]) {
      const r = await p.evaluate(ms => {
        lab.Clock.paused = true
        seen('.library .reel .front').click(); frames(Math.round(ms / 16.7))
        const a = lab.Reading.film.x; lab.back(); const b = lab.Reading.film.x; frames(1); const c = lab.Reading.film.x
        frames(4); const d = lab.Reading.film.x
        frames(12); const e = lab.Reading.film.x
        lab.Clock.paused = false
        return { a, b, c, d, e }
      }, ms)
      ok(r.a === r.b && Math.abs(r.c - r.b) < .03 && r.e < r.d, 'it does not turn round at ' + ms + ' ms: ' + JSON.stringify(r))
      await rest(); await wait(60)
      ok(await p.evaluate(() => !lab.state().reading && !D().querySelector('.gone') && !D().querySelector('.root').inert), 'something is left after turning at ' + ms + ' ms')
    }
  })
}

// ---- Details ----
for (const [device, size] of Object.entries(SIZE)) group('detail ' + device, {}, async ({ p, ok, near, open, at, rest, drag, wait, tap }) => {
  await open({ size })
  if (size === '0') { await p.evaluate(() => { seen('.library .fold>.roll').scrollTop = 520 }); await wait(500); await rest() }
  const tile = size === '0' ? '.library .tile:nth-child(3)' : '.library .tile:nth-child(6)', from = await at(tile + ' .cov')
  const r = await p.evaluate(tile => {
    lab.Clock.paused = true
    const cov = D().querySelector(tile + ' .cov')
    D().querySelector(tile).click()
    const a = at('.fly .cov'), hidden = getComputedStyle(cov).visibility
    let last, jump = 0, prev = a
    for (let k = 0; k < 200 && lab.moving.size; k++) { frames(1); const f = seen('.fly .cov'); if (f) { last = at(f); jump = Math.max(jump, Math.hypot(last.x - prev.x, last.y - prev.y)); prev = last } }
    lab.Clock.paused = false
    return { a, last, hidden, jump, pocket: at('.detail .reel .front'), edge: at('.detail .lip').y }
  }, tile)
  near(r.a.x, from.x, .5, 'it does not start on the cover, x'); near(r.a.w, from.w, .5, 'it does not start on the cover, width')
  near(r.last.x, r.pocket.x, 1.5, 'it does not land in the pocket, x'); near(r.last.w, r.pocket.w, 1.5, 'it does not land in the pocket, width')
  ok(r.hidden === 'hidden', 'there are two covers'); ok(r.jump < 90, 'the cover jumps: ' + r.jump)
  ok(r.pocket.y + r.pocket.h > r.edge + 20, 'the cover is not in the pocket')
  ok(await p.evaluate(() => D().querySelector('.root').inert && document.activeElement.closest('.detail')), 'the details are not in charge')
  // Pull it half way and let it go back, then away.
  const mid = size === '0' ? [195, 250, 195, 330] : [1050, 200, 1130, 200]
  await drag(...mid, { hold: true }); await wait(120); const held = await p.evaluate(() => lab.topLayer().p.x)
  ok(held > .6 && held < .97, 'the page does not follow the finger: ' + held); await p.mouse.up(); await rest()
  ok((await p.evaluate(() => lab.state().layers)) === 1, 'a short pull closed it')
  await drag(mid[0], mid[1], mid[0] + (size === '0' ? 0 : 200), mid[1] + (size === '0' ? 300 : 0)); await rest(); await wait(60)
  const back = await at(tile + ' .cov')
  ok(!(await p.evaluate(() => lab.state().layers + D().querySelectorAll('.gone').length)), 'a long pull did not close it')
  near(back.x, from.x, .3, 'the cover is not back')
  // Read from the details and come back to them.
  await tap(tile); await rest(); await tap('.detail .go')
  await p.waitForFunction(() => lab.Reading.reader, null, { timeout: 6000 }); await wait(500)
  await p.keyboard.press('Escape'); await rest(); await wait(80)
  ok(await p.evaluate(() => { const s = lab.state(); return !s.reading && s.layers === 1 && !D().querySelector('.detail .gone') }), 'reading did not come back to the details')
  await p.keyboard.press('Escape'); await rest(); await wait(60)
  ok(await p.evaluate(tile => document.activeElement === D().querySelector(tile), tile), 'focus is not back on the book')
})

// ---- Sheets and menus ----
for (const [device, size] of Object.entries(SIZE)) group('sheets ' + device, {}, async ({ p, ok, near, open, at, rest, drag, tap, wait }) => {
  await open({ size })
  const face = '.layer:last-child .face'
  const r = await p.evaluate(face => {
    lab.Clock.paused = true
    seen('.library [data-act=filter]').focus()
    seen('.library [data-act=filter]').click()
    const a = at(face); frames(6); const b = at(face); frames(300); lab.Clock.paused = false
    return { a, b, c: at(face), dim: getComputedStyle(D().querySelector('.root')).getPropertyValue('--dim'), root: at('.root'), blur: [...D().querySelectorAll('.stack *')].filter(n => getComputedStyle(n).backdropFilter !== 'none').length }
  }, face)
  if (size === '0') { ok(r.a.y > 840 && r.b.y < r.a.y && r.b.x === r.c.x, 'the sheet does not come from the bottom'); near(r.root.w, 390 * .925, .5, 'the page does not step back') }
  else { ok(r.a.x > 1275 && r.b.x < r.a.x, 'the panel does not come from the right'); near(r.root.w, 1280 * .955, .5, 'the page does not step back'); near(r.root.x, 0, .5, 'the rail moved away') }
  near(r.dim, .22, .001, 'dimming'); ok(!r.blur, 'something behind a sheet is blurred')
  await tap('[data-act=genre]'); await rest()
  ok(await p.evaluate(() => { const [a, b] = D().querySelectorAll('.layer'); return a.inert && !b.inert && a.querySelector('.face').style.transform.includes('scale') && document.activeElement.closest('.layer') === b }), 'the second sheet does not push the first one back')
  const b = await at(face)
  await (size === '0' ? drag(b.x + 100, b.y + 20, b.x + 100, b.y + 330) : drag(b.x + 100, b.y + 40, b.x + 330, b.y + 40)); await rest(); await wait(60)
  ok(await p.evaluate(() => lab.state().layers === 1 && D().querySelector('.layer .face').style.transform.indexOf('scale') < 0), 'dragging did not close the second sheet')
  await p.keyboard.press('Escape'); await rest(); await wait(60)
  ok(await p.evaluate(() => document.activeElement.dataset.act === 'filter' && !D().querySelector('.root').style.transform), 'focus or the page is not back')
  // Quick changes of mind.
  await p.evaluate(async () => { const f = seen('.library [data-act=filter]'); for (let k = 0; k < 4; k++) { f.click(); await new Promise(r => setTimeout(r, 70)); lab.back(); await new Promise(r => setTimeout(r, 40)) } }); await rest(); await wait(60)
  ok(await p.evaluate(() => !lab.state().layers && !D().querySelector('.stack').children.length && !D().querySelector('.root').inert), 'fast taps left a sheet')
  await tap('.library [data-act=sort]'); await rest()
  const m = await p.evaluate(() => ({ menu: at('.menu'), button: at('.library [data-act=sort]') }))
  ok(m.menu.y >= m.button.y + m.button.h && m.menu.y < m.button.y + m.button.h + 14 && Math.abs(m.menu.x + m.menu.w - m.button.x - m.button.w) < 16, 'the menu is not under its button')
  await tap('.menu button:nth-child(2)'); await rest()
  ok(await p.evaluate(() => seen('.library .sortname').textContent === 'Title'), 'the menu did not choose')
})

// ---- Lists ----
for (const [device, size] of Object.entries(SIZE)) group('lists ' + device, {}, async ({ p, ok, near, open, at, rest, wait, tap, drag }) => {
  await open({ size, idea: 'lists' })
  const card = '.folder:nth-child(2)', from = await at(card), cover = await at(card + ' .cov')
  if (size === '0') {
    await drag(120, 640, 120, 380); await wait(200); await rest()
    ok(await p.evaluate(() => { const c = [...D().querySelectorAll('.folder')]; return at(c[0]).w < at(c[2]).w - 4 && at(c[1]).y >= at(c[0]).y }), 'covered folders do not sink back')
    await p.evaluate(() => { seen('.lists .roll').scrollTop = 0 }); await wait(120)
  }
  const r = await p.evaluate(card => {
    lab.Clock.paused = true
    D().querySelector(card).click()
    const clip = D().querySelector('.listpage .win').style.clipPath, fly = at('.fly .cov:last-of-type')
    frames(400); lab.Clock.paused = false
    return { clip, fly, end: D().querySelector('.listpage .win').style.clipPath, titles: [...D().querySelectorAll('.listpage h1')].filter(n => getComputedStyle(n).visibility !== 'hidden' && n.textContent === 'Want to read' && n.getClientRects().length).length, gone: D().querySelectorAll('.listpage .gone').length }
  }, card)
  const inset = r.clip.split(' round')[0].match(/-?[\d.]+/g).map(Number)
  near(inset[0], from.y, 1, 'the page does not start on its folder, top'); near(inset[3] ?? inset[1], from.x, 1, 'the page does not start on its folder, left')
  near(r.fly.x, cover.x, 1, 'the covers do not start in the folder')
  ok(!r.end && r.titles === 1 && !r.gone, 'the page did not settle: ' + JSON.stringify(r))
  await tap(size === '0' ? '.listpage .resume' : '.listpage .words .say .go'); await p.waitForFunction(() => lab.Reading.reader, null, { timeout: 6000 }); await wait(400)
  await p.keyboard.press('Escape'); await rest(); await wait(80)
  ok(await p.evaluate(() => !lab.state().reading && lab.state().layers === 1 && !D().querySelector('.listpage .gone')), 'reading did not come back to the list')
  await tap('.listpage .tile:nth-child(2)'); await rest()
  ok(await p.evaluate(() => lab.state().layers === 2), 'details do not open over a list')
  await p.keyboard.press('Escape'); await rest(); await p.keyboard.press('Escape'); await rest(); await wait(80)
  near((await at(card)).y, from.y, .5, 'the folder is not back'); ok(await p.evaluate(() => !D().querySelector('.gone')), 'the folder stays hidden')
})

// ---- Journal ----
for (const [device, size] of Object.entries(SIZE)) group('journal ' + device, {}, async ({ p, ok, near, open, at, rest, wait, drag, tap }) => {
  await open({ size, idea: 'journal' }); await wait(1300)
  const grown = await p.evaluate(() => [...seen('.journal .hours').querySelectorAll('.bars i')].every(n => getComputedStyle(n).transform === 'none' || getComputedStyle(n).transform.startsWith('matrix(1, 0, 0, 1')))
  ok(grown, 'the bars did not grow')
  const top = (await at('.journal .hours')).y
  await p.evaluate(() => { lab.Journal.now.scrollTop = 300 }); await wait(120)
  const c = await p.evaluate(() => ({ a: at('.journal .hours'), b: at(size0() ? '.journal .days' : '.journal .done') , dim: +D().querySelector('.journal .hours').style.getPropertyValue('--dim') }), await p.evaluate(() => { window.size0 = () => D().offsetWidth < 500 }))
  near(c.a.y, top, 1, 'the covered card moved away'); ok(c.b.y - c.a.y < 60 && c.dim > .1, 'the next card does not lie over it: ' + JSON.stringify(c))
  await p.evaluate(() => { lab.Journal.now.scrollTop = 0 }); await wait(100)
  const w = size === '0' ? 390 : 1280, x = size === '0' ? 100 : 500
  await drag(x, 400, x + w * .45, 400, { hold: true })
  const held = await p.evaluate(() => ({ t: lab.Journal.slide.x, panes: D().querySelectorAll('.months>.roll').length }))
  near(held.t, -.45, .04, 'the month does not follow the finger'); ok(held.panes === 2, 'the other month is not below')
  await p.mouse.up(); await rest(); await wait(60)
  ok(await p.evaluate(() => lab.state().month === 10 && seen('.month').textContent.trim() === 'November 2026' && D().querySelectorAll('.months>.roll').length === 1 && !D().querySelector('[data-act=month-next]').disabled), 'the month did not change')
  await p.evaluate(() => { for (let k = 0; k < 3; k++) seen('[data-act=month-back]').click() }); await rest(); await wait(60)
  ok(await p.evaluate(() => lab.state().month === 7 && seen('.month').textContent.trim() === 'August 2026'), 'three fast taps did not move three months')
  await p.evaluate(() => { for (let k = 0; k < 9; k++) seen('[data-act=month-next]:not(:disabled)')?.click() }); await rest(); await wait(60)
  ok(await p.evaluate(() => lab.state().month === 11 && lab.Journal.now.classList.contains('knownY')), 'December is not the last month, or its charts grow again')
})

// ---- Tabs, keyboard, clock ----
group('tabs', {}, async ({ p, ok, open, rest, wait }) => {
  for (const size of [0, 2]) {
    await open({ size })
    await p.evaluate(async () => { for (const n of [1, 2, 0, 2, 1]) { D().querySelector('[data-act=tab][data-n="' + n + '"]').click(); await new Promise(r => setTimeout(r, 90)) } }); await rest(); await wait(60)
    const s = await p.evaluate(() => ({ seen: [...D().querySelectorAll('.page')].filter(n => !n.hidden).map(n => n.className), moved: [...D().querySelectorAll('.page')].some(n => n.style.transform), mark: D().querySelectorAll('[aria-current=page]').length }))
    ok(s.seen.length === 1 && s.seen[0].includes('lists') && !s.moved && s.mark === 1, 'fast taps on the tabs, size ' + size + ': ' + JSON.stringify(s))
  }
})
group('keyboard', {}, async ({ p, ok, open, rest, wait }) => {
  await open({ size: 0 })
  await p.evaluate(() => { const s = [...document.querySelectorAll('.bar button')].at(-1); s.focus() })
  const seen = []
  for (let k = 0; k < 9; k++) {
    await p.keyboard.press('Tab')
    seen.push(await p.evaluate(() => { const n = document.activeElement, s = getComputedStyle(n); return { in: !!n.closest('.device'), name: (n.getAttribute('aria-label') || n.textContent).trim().slice(0, 30), ring: s.outlineStyle !== 'none' && parseFloat(s.outlineWidth) > 1 } }))
  }
  ok(seen.filter(x => x.in).length > 5 && seen.every(x => x.name && x.ring), 'focus is lost or invisible: ' + JSON.stringify(seen.filter(x => !x.ring || !x.name)))
  await p.evaluate(() => D().querySelector('.library .tile:nth-child(2)').focus()); await p.keyboard.press('Enter'); await rest()
  ok(await p.evaluate(() => lab.state().layers === 1), 'Enter does not open details')
  for (let k = 0; k < 12; k++) await p.keyboard.press('Tab')
  ok(await p.evaluate(() => !document.activeElement.closest('.root')), 'focus went behind the open page')
  await p.keyboard.press('Escape'); await rest(); await wait(50)
  ok(await p.evaluate(() => !lab.state().layers && document.activeElement.matches('.library .tile:nth-child(2)')), 'Escape does not come back')
})
group('clock', {}, async ({ p, ok, near, open, wait }) => {
  await open({ size: 0 })
  await p.click('[data-set=pause]')
  await p.evaluate(() => seen('.library .reel .front').click()); await wait(200)
  const a = await p.evaluate(() => lab.Reading.film.x); await wait(250); const b = await p.evaluate(() => lab.Reading.film.x)
  ok(a === b, 'it moves while paused')
  await p.click('[data-set=step]'); const c = await p.evaluate(() => lab.Reading.film.x)
  ok(c > b && c < .02, 'one frame is not one frame')
  await p.click('[data-set="rate:0.1"]'); await p.click('[data-set=pause]'); await wait(900); const t0 = await p.evaluate(() => [performance.now(), lab.Reading.film.x]); await wait(900)
  const t1 = await p.evaluate(() => [performance.now(), lab.Reading.film.x])
  near((t1[1] - t0[1]) / (t1[0] - t0[0]) * 16000, 1, .25, 'a tenth of the speed')
  await p.click('[data-set="idea:open"]'); await p.click('[data-set="tempo:2200"]')
  ok(await p.evaluate(() => lab.TEMPO.ms === 2200 && document.querySelector('[data-set="tempo:2200"]').getAttribute('aria-pressed') === 'true'), 'the opening time does not change')
  await p.click('[data-set="field:bright"]')
  ok(await p.evaluate(() => D().dataset.field === 'bright' && document.querySelector('[data-set="field:bright"]').getAttribute('aria-pressed') === 'true'), 'the colour does not change')
})

// ---- Reduce Motion ----
for (const [device, size] of Object.entries(SIZE)) group('reduce ' + device, { reduced: true }, async ({ p, ok, near, open, rest, wait }) => {
  for (const idea of ['all', 'sheets', 'lists', 'journal']) {
    await open({ size, idea, speed: 3 })
    ok(await p.evaluate(() => lab.state().still), 'the system setting is ignored')
    const flew = await p.evaluate(async key => {
      let found = ''
      const look = setInterval(() => { if (D().querySelector('.flight')) found = 'a flying book'; const r = document.querySelector('.root').style.transform; if (r) found = 'the page behind moved ' + r }, 16)
      await lab.demo(lab.IDEAS.find(x => x.key === key).steps()); clearInterval(look); return found
    }, idea)
    ok(!flew, idea + ': ' + flew)
    await rest(); await wait(300)
    ok(await p.evaluate(() => !lab.state().layers && !lab.state().reading && !D().querySelector('.gone')), idea + ' left something behind')
  }
  await open({ size })
  await p.evaluate(() => seen('.library [data-act=filter]').click())
  const y = await p.evaluate(() => at('.layer .face')); await wait(250)
  const z = await p.evaluate(() => at('.layer .face'))
  near(y.y, z.y, .5, 'the sheet travels'); near(y.x, z.x, .5, 'the sheet travels')
  await p.keyboard.press('Escape'); await wait(350)
  ok(await p.evaluate(() => !lab.state().layers), 'the sheet does not close')
})

// ---- Today ----
group('today', {}, async ({ p, ok, open, wait }) => {
  for (const [size, mode] of [[0, 'paper'], [2, 'graphite']]) {
    await open({ size, mode })
    for (const idea of ['over', 'open', 'detail', 'sheets', 'lists', 'journal']) {
      await p.click('[data-set="idea:' + idea + '"]')
      if (idea === 'over') await p.click('[data-set="today:1"]')
      await wait(900)
      const f = p.frames().find(x => x.url().includes('Yabai.html'))
      const s = f && await f.evaluate(() => { const d = document.querySelector('.device').getBoundingClientRect(); return { w: d.width, h: d.height, x: d.x, y: d.y, text: document.querySelector('.device').textContent.length } })
      ok(s && Math.abs(s.w - (size ? 1280 : 390)) < 1 && Math.abs(s.h - (size ? 800 : 844)) < 1 && Math.abs(s.x) < 1 && Math.abs(s.y) < 1 && s.text > 60, idea + ' today, size ' + size + ': ' + JSON.stringify(s))
    }
    await p.click('[data-set="today:0"]')
    ok(await p.evaluate(() => D().style.visibility !== 'hidden' && document.querySelector('.holder iframe').hidden), 'New does not come back')
  }
})

// ---- The page itself ----
for (const width of [390, 820, 1280]) group('page ' + width, { view: { width, height: 900 } }, async ({ p, ok, open, wait }) => {
  for (const size of [0, 2]) for (const idea of ['open', 'build']) {
    await open({ size, idea }); await wait(60)
    const s = await p.evaluate(() => { const h = document.querySelector('.holder').getBoundingClientRect(); return { over: document.documentElement.scrollWidth - innerWidth, left: h.left, right: innerWidth - h.right, note: document.querySelector('.note').textContent.length } })
    ok(s.over <= 0 && s.left > 0 && s.right > 0 && s.note > 400, idea + ' size ' + size + ': ' + JSON.stringify(s))
  }
})
// White on deep and dark on bright, measured on the drawn colour where the words are.
for (const field of ['deep', 'bright']) group('contrast ' + field, { view: { width: 1500, height: 1000 } }, async ({ p, ok, open }) => {
  await open({ size: 0 })
  const shot = await p.evaluate(field => {
    D().dataset.field = field
    const ids = [...new Set([...lab.Library.fold.reel.ids, 3, 4, 5, 12, 15, 16, 17, 25, 30])], art = [...D().querySelectorAll('.library .fields .art')], styles = new Map(lab.Library.fold.reel.ids.map((i, k) => [i, art[k].getAttribute('style')]))
    for (const f of D().querySelectorAll('.folder')) styles.set(+f.querySelector('.cov').dataset.book, f.querySelector('.art').getAttribute('style'))
    const board = document.createElement('div')
    board.id = 'board'
    board.dataset.field = field
    board.className = 'device'
    board.style.cssText = 'position:fixed;left:0;top:0;z-index:999;transform:none;background:none;visibility:visible;width:1500px;height:1000px;overflow:visible'
    board.innerHTML = ids.filter(i => styles.has(i)).map((i, k) => '<div data-i="' + i + '" style="position:absolute;overflow:hidden;width:146px;height:316px;left:' + k % 10 * 150 + 'px;top:' + Math.floor(k / 10) * 320 + 'px"><i class="art" style="' + styles.get(i) + ';visibility:visible;opacity:1"></i></div>').join('')
    document.body.append(board)
    return [...board.children].map(n => ({ i: +n.dataset.i, x: n.offsetLeft, y: n.offsetTop }))
  }, field)
  const png = (await p.screenshot({ clip: { x: 0, y: 0, width: 1500, height: 960 } })).toString('base64')
  const low = await p.evaluate(async ([png, shot, field]) => {
    const img = new Image(); img.src = 'data:image/png;base64,' + png; await img.decode()
    const c = document.createElement('canvas'); c.width = img.width; c.height = img.height; const g = c.getContext('2d'); g.drawImage(img, 0, 0)
    const lin = v => (v /= 255) <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4, lum = ([r, g, b]) => .2126 * lin(r) + .7152 * lin(g) + .0722 * lin(b)
    const ratio = (a, b) => (Math.max(lum(a), lum(b)) + .05) / (Math.min(lum(a), lum(b)) + .05), ink = field === 'deep' ? [255, 255, 255] : [19, 18, 22], soft = field === 'deep' ? .86 : .95
    return shot.map(({ i, x, y }) => {
      let main = 99, second = 99
      // Where the words are on the phone: the bar, a list's title and note, the Library's words.
      for (const [u0, v0, u1, v1] of [[25, 20, 98, 34], [7, 42, 104, 78], [20, 140, 126, 182]]) for (let v = v0; v < v1; v += 4) for (let u = u0; u < u1; u += 5) { const px = [...g.getImageData(x + u, y + v, 1, 1).data].slice(0, 3); main = Math.min(main, ratio(ink, px)); second = Math.min(second, ratio(ink.map((n, k) => n * soft + px[k] * (1 - soft)), px)) }
      return { i, main: +main.toFixed(2), second: +second.toFixed(2) }
    })
  }, [png, shot, field])
  ok(low.length >= 9, 'too few colours: ' + low.length)
  for (const x of low) ok(x.main >= 4.5 && x.second >= 4.5, 'book ' + x.i + ': words ' + x.main + ', second line ' + x.second)
})

;(async () => {
  const wanted = process.argv.slice(2), list = groups.filter(g => !wanted.length || wanted.some(w => g.name.includes(w)))
  const began = Date.now(), browser = await chromium.launch({ channel: 'chrome' }), queue = [...list]
  await Promise.all(Array.from({ length: 5 }, async () => { while (queue.length) await runGroup(browser, queue.shift()) }))
  await browser.close()
  console.log(count + ' checks in ' + list.length + ' groups, ' + Math.round((Date.now() - began) / 1000) + ' s')
  if (failures.length) { console.log(failures.length + ' failed:\n' + failures.map(f => '  ' + f).join('\n')); process.exit(1) }
  console.log('All passed.')
})()
