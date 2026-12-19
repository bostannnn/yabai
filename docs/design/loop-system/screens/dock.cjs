// Run from screens with Playwright and local Chrome, against the offline prototype.
const { chromium } = require('playwright')
const assert = require('node:assert/strict')
const { pathToFileURL } = require('node:url')

;(async () => {
  const browser = await chromium.launch({channel: 'chrome', args: ['--disable-gpu']})
  try {
    const p = await browser.newPage({viewport: {width: 1600, height: 1040}})
    p.setDefaultTimeout(5000)
    const errors = []
    p.on('pageerror', e => errors.push(e.message))
    const nav = p.locator('.device nav')
    const scroller = p.locator('.device .scroller')
    const open = async (os, size, mode, motion) => {
      await p.emulateMedia({reducedMotion: motion})
      const url = pathToFileURL('Yabai.html')
      url.search = new URLSearchParams({os, size, mode, view: 'library'})
      await p.goto(url.href)
      await p.waitForFunction(() => window.studyReady)
      await p.evaluate(() => document.fonts.ready)
    }
    const move = async delta => {
      await scroller.evaluate((el, dy) => { el.scrollTop += dy }, delta)
      await p.waitForTimeout(330)
    }
    for (const os of ['iOS', 'Android']) {
      await open(os, 0, 'graphite', 'no-preference')
      await move(428)
      assert(await nav.isHidden())
      const offset = await scroller.evaluate(el => el.scrollTop)
      await p.locator('#theme').selectOption({label:'High Contrast'})
      await nav.waitFor()
      assert.equal(await scroller.evaluate(el => el.scrollTop), offset)
      await move(420)
      assert(await nav.isVisible())
      console.log('PASS', os, 'live contrast switch')
      for (const mode of ['graphite', 'paper', 'high_contrast']) {
        for (const motion of ['no-preference', 'reduce']) {
          await open(os, 0, mode, motion)
          assert.deepEqual(await nav.locator('button').allTextContents(), ['Library', 'Lists', 'Journal', 'Settings', 'Search'])
          assert(await nav.evaluate(n => {
            const boxes = Array.from(n.children, el => el.getBoundingClientRect())
            return boxes.every((r, i) => r.width >= 44 && r.height >= 44 && (!i || boxes[i-1].right <= r.left))
          }))
          const fixed = motion === 'reduce' || mode === 'high_contrast'
          await move(16)
          assert(await nav.isVisible())
          await move(360)
          assert.equal(await nav.isVisible(), fixed)
          await move(-32)
          assert(await nav.isVisible())
          await move(140)
          await p.keyboard.press('Tab')
          await nav.getByRole('button', {name:'Search'}).focus()
          await move(160)
          assert(await nav.isVisible())
          await p.keyboard.press('Enter')
          await p.locator('#flows [data-view="search"]').waitFor()
          await p.keyboard.press('Escape')
          await move(-100000)
          assert(await nav.isVisible())
          await move(100000)
          const last = p.locator('.device .grid .tile').last()
          const box = await last.boundingBox()
          const jump = p.locator('.toTopY')
          assert(box.y + box.height <= (await jump.boundingBox()).y)
          if (fixed) assert(box.y + box.height <= (await nav.boundingBox()).y)
          await jump.click()
          await p.waitForFunction(() => document.querySelector('.device .scroller').scrollTop === 0)
          await nav.waitFor()
          console.log('PASS', os, mode, motion)
        }
      }
    }
    for (const size of [1, 2]) {
      await open('Android', size, 'graphite', 'no-preference')
      await move(384)
      assert(await nav.isHidden())
      assert(await p.locator('.device .railnav').isVisible())
      console.log('PASS tablet rail', size)
    }
    assert.deepEqual(errors, [])
  } finally { await browser.close() }
})()
