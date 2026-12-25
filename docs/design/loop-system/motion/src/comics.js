// ---- Comics for Kavita -------------------------------------------------------------------------
// Loop's sample has one comic series. A Kavita library is mostly series, so a few invented ones are
// drawn here: a scene per series that changes with every issue, a cover, and pages made of panels.
const TAU = Math.PI * 2
const chance = seed => () => (seed = (seed * 16807 + 11) % 2147483647) / 2147483647
const shade = (g, ...stops) => { const a = g.createLinearGradient(0, 0, 0, 450); stops.forEach((c, k) => a.addColorStop(k / (stops.length - 1), c)); return a }
const fillAll = (g, c) => { g.fillStyle = c; g.fillRect(-400, -400, 1100, 1250) }
const dot = (g, x, y, r, c) => { g.fillStyle = c; g.beginPath(); g.arc(x, y, r, 0, TAU); g.fill() }
const shape = (g, d, c, w) => { const p = new Path2D(d); if (w) { g.strokeStyle = c; g.lineWidth = w; g.lineCap = g.lineJoin = 'round'; g.stroke(p) } else { g.fillStyle = c; g.fill(p) } }
const placed = (g, x, y, s, draw, turn = 0) => { g.save(); g.translate(x, y); g.rotate(turn); g.scale(s, s); draw(); g.restore() }

const SCENES = {
  ronin(g, v) {
    const [night, dusk, sun, light] = [['#140f2e', '#4a1d72', '#ff4d6d', '#ffd166'], ['#071a2b', '#12586a', '#ff8c42', '#9be7ff'], ['#1d0b1f', '#74204f', '#ffb703', '#ff7da3'], ['#0b1026', '#2a45a0', '#ff3d81', '#7df9ff']][v % 4], r = chance(v * 97 + 5)
    fillAll(g, shade(g, night, dusk))
    dot(g, 96 + v * 47 % 110, 206 - v * 13 % 34, 98, sun)
    for (const [far, color] of [[0, night + 'b8'], [1, night]]) for (let x = -40; x < 330;) {
      const w = 26 + r() * 30, top = (far ? 250 : 168) + r() * 96
      g.fillStyle = color
      g.fillRect(x, top, w, 500)
      if (far) for (let y = top + 10; y < 390; y += 11) for (let u = x + 5; u < x + w - 7; u += 9) if (r() < .3) { g.fillStyle = r() < .72 ? light : sun; g.fillRect(u, y, 5, 6) }
      x += w + r() * 5
    }
    g.fillStyle = night
    g.fillRect(-400, 392, 1100, 500)
    for (let k = 0; k < 8; k++) { g.fillStyle = (k % 2 ? sun : light) + '66'; g.fillRect(20 + r() * 220, 402 + k * 6, 20 + r() * 60, 1.8) }
    placed(g, 150 + (v % 3 - 1) * 26, 426, 1.16, () => {
      shape(g, 'M-20 -112C-60 -124-84 -96-128 -112C-104 -94-92 -88-64 -88C-46 -88-34 -92-16 -98Z', sun)
      shape(g, 'M8 -84L92 -16', '#05040c', 7)
      shape(g, 'M10 -82L90 -18', light, 1.6)
      shape(g, 'M-25 -116L-52 -14L-34 -20L-26 -4L-8 -18L6 0L20 -16L46 -8L27 -116Z', '#05040c')
      shape(g, 'M-14 -134h28v24h-28Z', '#05040c')
      shape(g, 'M-58 -122Q-6 -188 0 -174Q6 -188 58 -122Q0 -104-58 -122Z', '#05040c')
      shape(g, 'M-50 -124Q-8 -176 0 -168', light, 1.8)
    })
  },
  eclipse(g, v) {
    const [sky, low, gold] = [['#03141c', '#0f5257', '#ffe2a0'], ['#0a0f24', '#3a3470', '#ffd3b0'], ['#120a12', '#6b2a3a', '#ffd48a']][v % 3], r = chance(v * 31 + 9), x = 150, y = 206
    fillAll(g, shade(g, sky, low))
    for (let k = 0; k < 60; k++) dot(g, r() * 300, r() * 330, .5 + r() * 1.2, '#ffffffb0')
    for (let k = 0; k < 40; k++) { const a = k / 40 * TAU, far = 118 + r() * 66; g.fillStyle = gold + '2e'; g.beginPath(); g.moveTo(x + Math.cos(a - .05) * 84, y + Math.sin(a - .05) * 84); g.lineTo(x + Math.cos(a) * far, y + Math.sin(a) * far); g.lineTo(x + Math.cos(a + .05) * 84, y + Math.sin(a + .05) * 84); g.fill() }
    dot(g, x, y, 90, gold)
    dot(g, x + (v - 4) * 27, y - (v - 4) * 7, 88, sky)
    shape(g, 'M-400 372Q40 306 150 356T700 330V900H-400Z', low + 'ff')
    shape(g, 'M-400 402Q70 344 190 392T700 372V900H-400Z', sky)
    placed(g, 88 + v * 17, 378, .5, () => { shape(g, 'M-16 0L-11 -48Q0 -60 11 -48L16 0Z', '#01060a'); dot(g, 0, -62, 11, '#01060a'); shape(g, 'M10 -40L26 -26', '#01060a', 5); dot(g, 28, -18, 8, gold) })
  },
  moon(g, v) {
    const r = chance(v * 53 + 3), y = 344 - Math.min(v, 18) * 10
    fillAll(g, shade(g, '#0d0a1c', '#3d1030', '#a32a2c'))
    dot(g, 150 + (v % 5 - 2) * 16, y, 84, '#e8482f')
    dot(g, 150 + (v % 5 - 2) * 16 - 22, y - 18, 13, '#c93527')
    dot(g, 150 + (v % 5 - 2) * 16 + 30, y + 20, 19, '#c93527')
    const pine = (x, base, h, c) => { for (let k = 0; k < 4; k++) { const t = base - h * (1 - k * .2), w = h * (.13 + k * .065); shape(g, 'M' + x + ' ' + t + 'L' + (x - w) + ' ' + (t + h * .36) + 'H' + (x + w) + 'Z', c) } g.fillStyle = c; g.fillRect(x - 3, base - 20, 6, 60) }
    for (let x = -10; x < 320; x += 17 + r() * 9) pine(x, 420, 104 + r() * 54, '#4a1431')
    for (let x = -14; x < 330; x += 27 + r() * 20) pine(x, 462, 150 + r() * 74, '#0b0714')
    g.fillStyle = '#0b0714'
    g.fillRect(-400, 412, 1100, 500)
    for (let k = 0; k < 3 + v % 4; k++) placed(g, 50 + r() * 200, 140 + r() * 80, .5 + r() * .5, () => shape(g, 'M-14 -4Q-6 -10 0 0Q6 -10 14 -4', '#12081a', 3))
  },
  garden(g, v) {
    const [paper, stem, a, b, c] = [['#ead9b8', '#2f4a43', '#c4532c', '#e2a23b', '#2a6c74'], ['#dfe3cf', '#27423a', '#a63d40', '#e9b44c', '#3d5a80'], ['#f0d3bd', '#4a2f2a', '#28666e', '#d1495b', '#edae49']][v % 3], r = chance(v * 71 + 7)
    fillAll(g, paper)
    const gear = (x, y, s, teeth, color) => placed(g, x, y, s, () => {
      for (let k = 0; k < teeth; k++) { g.save(); g.rotate(k / teeth * TAU); g.fillStyle = color; g.fillRect(-6.5, -50, 13, 16); g.restore() }
      dot(g, 0, 0, 40, color); dot(g, 0, 0, 25, paper); dot(g, 0, 0, 15, color === b ? a : b); dot(g, 0, 0, 5, stem)
    }, r() * TAU)
    const n = 3 + Math.min(4, Math.floor(v / 2))
    for (let k = 0; k < n; k++) {
      const x = 44 + 212 * (n === 1 ? .5 : k / (n - 1)) + (r() - .5) * 18, y = 178 + (k % 2 ? 84 : 0) + r() * 40, s = .62 + r() * .5
      shape(g, 'M' + x + ' 460C' + (x + 26 * (k % 2 ? 1 : -1)) + ' ' + (y + 190) + ' ' + x + ' ' + (y + 120) + ' ' + x + ' ' + y, stem, 5.5)
      for (const side of [-1, 1]) placed(g, x, y + 96 + side * 14, side * .9, () => shape(g, 'M0 0Q22 -26 46 -10Q28 12 0 0Z', stem))
      gear(x, y, s, 10 + k % 3 * 2, [a, c, b][(k + v) % 3])
    }
    g.fillStyle = stem
    g.fillRect(-400, 432, 1100, 500)
  },
  kite(g, v) {
    const [sky, cloud, kite, tail, field] = [['#8fd3e8', '#f6fbff', '#e4572e', '#17324d', '#3f7d58'], ['#f7b79b', '#fff2e6', '#2d6a8e', '#5b2333', '#8a5a44'], ['#b9e3c6', '#fbfff4', '#d1495b', '#1f3b4d', '#2f6f62'], ['#c9bdf0', '#fbf7ff', '#f2a541', '#3a2d5c', '#5d5a9a']][(v - 1 + 4) % 4], r = chance(v * 41 + 13)
    fillAll(g, sky)
    for (let k = 0; k < 4; k++) { const x = r() * 300, y = 190 + k * 48; for (const [dx, dy, q] of [[-40, 8, 24], [-10, -8, 34], [28, 4, 27], [54, 12, 18]]) dot(g, x + dx, y + dy, q, cloud) }
    const kx = 204 - v % 3 * 22, ky = 178 + v % 2 * 14
    placed(g, kx, ky, 1.2, () => { shape(g, 'M0 -52L34 0L0 60L-34 0Z', kite); shape(g, 'M0 -52L34 0H0Z', cloud); shape(g, 'M0 0H-34L0 60Z', tail) }, .42)
    shape(g, 'M' + (kx - 29) + ' ' + (ky + 66) + 'C130 278 206 300 150 334S104 368 98 398', tail, 2.4)
    for (const [x, y, t] of [[154, 280, .5], [171, 312, -.6], [126, 350, .5]]) placed(g, x, y, .8, () => shape(g, 'M0 0L-13 -7V7ZM0 0L13 -7V7Z', kite), t)
    shape(g, 'M-400 412Q80 380 180 404T700 396V900H-400Z', field)
    placed(g, 86, 414, .84, () => { shape(g, 'M-15 0L-9 -42H9L15 0Z', tail); dot(g, 0, -52, 12, tail); shape(g, 'M-12 -56Q-22 -40-18 -30L-8 -44Z', tail); shape(g, 'M6 -36L17 -19', tail, 5) })
  },
  umbrella(g, v) {
    const [rain, one, two, hot, ink] = [['#5c7c8a', '#e8e4d8', '#274156', '#e4572e', '#132430'], ['#7a6c8f', '#f3e9dc', '#40305c', '#f2a541', '#221a35'], ['#58806c', '#f0ead6', '#1f4d42', '#d1495b', '#10291f']][v % 3], r = chance(v * 61 + 17)
    fillAll(g, rain)
    const top = (x, y, s, a, b) => placed(g, x, y, s, () => {
      dot(g, 5, 8, 62, ink + '55')
      for (let k = 0; k < 8; k++) { const t = k / 8 * TAU, u = (k + 1) / 8 * TAU; g.fillStyle = k % 2 ? a : b; g.beginPath(); g.moveTo(0, 0); g.lineTo(Math.cos(t) * 62, Math.sin(t) * 62); g.quadraticCurveTo(Math.cos((t + u) / 2) * 52, Math.sin((t + u) / 2) * 52, Math.cos(u) * 62, Math.sin(u) * 62); g.fill() }
      dot(g, 0, 0, 5, ink)
    }, r() * TAU)
    const spots = [[62, 96, .95], [214, 70, .8], [262, 214, .92], [56, 262, .78], [230, 356, .86], [84, 404, .95]]
    spots.forEach(([x, y, s], k) => top(x, y, s, k % 2 ? two : one, k % 2 ? one : two))
    top(150 + (v % 3 - 1) * 12, 214, 1.16, hot, one)
    for (let k = 0; k < 46; k++) { const x = r() * 340 - 20, y = r() * 450; shape(g, 'M' + x + ' ' + y + 'l-5 17', '#ffffff66', 1.4) }
  },
  moth(g, v) {
    const [night, wing, band, eye] = [['#161a2c', '#d9b26f', '#8c4a2f', '#f4ead2'], ['#1c1424', '#a88bc9', '#5a3a7e', '#f7e7ff'], ['#0f211f', '#8fc1a9', '#2f6b5c', '#f3f7e4'], ['#241313', '#e08e6d', '#8d2f35', '#ffeeda'], ['#10182b', '#86a9d8', '#33528f', '#eef5ff']][v % 5], r = chance(v * 29 + 21)
    fillAll(g, night)
    dot(g, 150, 214, 128, band + '55')
    const moth = (x, y, s, t = 0) => placed(g, x, y, s, () => {
      for (const side of [-1, 1]) { g.save(); g.scale(side, 1); shape(g, 'M4 -12C34 -84 112 -96 128 -62C130 -22 84 12 8 14Z', wing); shape(g, 'M6 8C44 14 84 44 72 86C46 108 18 70 4 30Z', band); shape(g, 'M40 -34C66 -62 98 -68 112 -56', band, 6); dot(g, 78, -38, 13, band); dot(g, 78, -38, 6.5, eye); dot(g, 46, 56, 9, wing); shape(g, 'M3 -28Q12 -52 28 -56', eye, 2.4); g.restore() }
      shape(g, 'M0 -34Q9 -20 7 10Q5 40 0 52Q-5 40-7 10Q-9 -20 0 -34Z', eye)
    }, t)
    moth(150, 214, 1.02)
    moth(66, 368, .4, -.4 + r() * .2)
    moth(236, 384, .46, .3)
    moth(238, 108, .3, .5)
    for (let k = 0; k < 26; k++) dot(g, r() * 300, r() * 450, .8 + r() * 1.3, eye + '99')
  }
}

/** One line of a title, as wide as asked for: `tall` stretches it, `lean` makes it italic. */
function lettering(g, text, x, y, w, { font = '800 100px Manrope', color = '#fff', tall = 1, lean = 0, under, most = 90, align = 'center' } = {}) {
  g.save()
  g.font = font
  g.textBaseline = 'alphabetic'
  const size = Math.min(w / g.measureText(text).width, most / 100), wide = g.measureText(text).width * size
  g.translate(align === 'left' ? x : x - wide / 2, y)
  g.transform(size, 0, -lean * size * tall, size * tall, 0, 0)
  if (under) { g.fillStyle = under; g.fillText(text, 5, 6) }
  g.fillStyle = color
  g.fillText(text, 0, 0)
  g.restore()
}
const tag = (g, text, x, y, back, ink) => { g.save(); g.translate(x, y); g.fillStyle = back; g.fillRect(0, 0, 54, 27); g.restore(); lettering(g, text, x + 27, y + 20.5, 44, { color: ink, most: 21 }) }
const TITLES = {
  ronin(g, v) { const lit = ['#ffd166', '#9be7ff', '#ffe08a', '#7df9ff'][v % 4]; lettering(g, 'NEON', 152, 60, 262, { tall: .74, lean: .16, color: lit, under: '#05040c' }); lettering(g, 'RONIN', 152, 110, 262, { tall: .74, lean: .16, color: '#fff', under: '#05040c' }); tag(g, '#' + v, 18, 410, lit, '#0a0818') },
  eclipse(g, v) { lettering(g, 'THE LONG', 150, 40, 120, { font: '600 100px Crimson', color: '#ffe9c4' }); lettering(g, 'ECLIPSE', 150, 90, 262, { font: '600 100px Crimson', color: '#ffe9c4', tall: .9 }); tag(g, '#' + v, 18, 410, '#ffe2a0', '#03141c') },
  moon(g, v) { lettering(g, 'BLOOD MOON', 150, 78, 266, { tall: 1.5, color: '#ffe3cf', under: '#0d0a1c' }); lettering(g, 'RISING', 150, 104, 96, { color: '#ff8a5c' }); tag(g, '#' + v, 18, 410, '#e8482f', '#fff') },
  garden(g, v) { const ink = ['#2f4a43', '#27423a', '#4a2f2a'][v % 3]; lettering(g, 'Iron Garden', 150, 76, 256, { font: '700 100px Crimson', color: ink, tall: 1.12 }); tag(g, '#' + v, 18, 412, '#f7ecd4', ink) },
  kite(g, v) { const ink = ['#17324d', '#5b2333', '#1f3b4d', '#3a2d5c'][(v + 3) % 4]; lettering(g, 'Kite', 22, 62, 116, { color: ink, align: 'left', tall: .95 }); lettering(g, 'Season', 22, 104, 150, { color: ink, align: 'left', tall: .95 }); dot(g, 262, 414, 21, '#fff'); lettering(g, String(v), 262, 423, 26, { color: ink, most: 25 }) },
  umbrella(g, v) { g.fillStyle = '#f7f2e6'; g.fillRect(0, 336, 300, 78); lettering(g, 'The Umbrella', 150, 370, 214, { font: '700 100px Crimson', color: '#1a2630' }); lettering(g, 'Repairer', 150, 402, 146, { font: '700 100px Crimson', color: '#1a2630' }); dot(g, 262, 40, 21, '#f7f2e6'); lettering(g, String(v), 262, 49, 26, { color: '#1a2630', most: 25 }) },
  moth(g, v) { const lit = ['#f4ead2', '#f7e7ff', '#f3f7e4', '#ffeeda', '#eef5ff'][v % 5]; lettering(g, 'MOTH', 150, 58, 250, { tall: .62, color: lit, font: '700 100px Crimson' }); lettering(g, 'P A R A D E', 150, 82, 150, { color: lit }); tag(g, '#' + v, 18, 410, lit, '#161a2c') }
}

const LINES = ['You’re late.', 'The last train left at nine.', 'Then we walk.', 'Did you hear that?', 'Keep the light on.', 'Not tonight.', 'One more stop.', 'It was never lost.', 'Who sent you?', 'Look up.', 'Hold this.', 'We were here before.']
/** Panels as [x, y, w, h] on a page of 300 × 450. */
const PLANS = [
  [[12, 12, 276, 168], [12, 188, 134, 118], [154, 188, 134, 118], [12, 314, 276, 124]], [[12, 12, 134, 138], [154, 12, 134, 138], [12, 158, 276, 134], [12, 300, 170, 138], [190, 300, 98, 138]],
  [[12, 12, 276, 110], [12, 130, 98, 176], [118, 130, 170, 176], [12, 314, 276, 124]], [[12, 12, 170, 204], [190, 12, 98, 98], [190, 118, 98, 98], [12, 224, 276, 214]], [[12, 12, 276, 426]]
]
function drawPanels(g, s, issue, n) {
  const r = chance(issue * 131 + n * 17 + 3), manga = s.kind === 'Manga', plan = PLANS[n % 7 === 0 ? 4 : (n * 3 + issue) % 4]
  g.fillStyle = '#f8f5ee'
  g.fillRect(0, 0, 300, 450)
  plan.forEach(([x, y, w, h], k) => {
    if (manga) x = 300 - x - w
    g.save()
    g.beginPath(); g.rect(x, y, w, h); g.clip()
    if (manga) g.filter = 'grayscale(1) contrast(1.12)'
    const near = Math.max(w / 300, h / 450) * (plan.length === 1 ? 1.05 : 1.15 + r() * 1.5) * (s.scene ? 1.5 : 1), fx = 70 + r() * 160, fy = s.scene ? 230 + r() * 70 : 150 + r() * 200
    g.translate(x + w / 2, y + h / 2); g.scale(near, near)
    const wide = w / 2 / near, tall = h / 2 / near
    g.translate(-Math.max(wide, Math.min(300 - wide, fx)), -Math.max(tall, Math.min(450 - tall, fy)))
    s.scene ? s.scene(g) : SCENES[s.art](g, s.art === 'eclipse' ? issue + k : issue)
    g.restore()
    g.strokeStyle = '#141210'; g.lineWidth = 2; g.strokeRect(x, y, w, h)
    if (r() < .62 && w > 96) {
      const text = LINES[Math.floor(r() * LINES.length)]
      g.font = '700 9.5px Manrope'
      const wide = g.measureText(text).width + 18, left = r() < .5 ? x + 9 : x + w - 9 - wide, high = r() < .7 ? y + 10 : y + h - 32
      if (wide < w - 14) {
        g.fillStyle = '#fffdf6'; g.beginPath(); g.roundRect(left, high, wide, 21, 10.5); g.fill()
        shape(g, 'M' + (left + wide * .4) + ' ' + (high + 19) + 'l3 10l8 -10Z', '#fffdf6')
        g.fillStyle = '#141210'; g.textBaseline = 'middle'; g.fillText(text, left + 9, high + 11)
      }
    }
  })
}
const canvasOf = (w, draw) => { const c = document.createElement('canvas'); c.width = w; c.height = w * 1.5; const g = c.getContext('2d'); g.scale(w / 300, w / 300); draw(g); return c }
const saved = c => new Promise(done => c.toBlob(b => done(URL.createObjectURL(b)), 'image/jpeg', .9))
function drawCover(g, s, v) {
  SCENES[s.art](g, v)
  const a = g.createLinearGradient(0, 0, 0, 150)
  if (!/garden|kite|umbrella/.test(s.art)) { a.addColorStop(0, '#0008'); a.addColorStop(1, '#0000'); g.fillStyle = a; g.fillRect(0, 0, 300, 150) }
  TITLES[s.art](g, v)
  if (s.kind !== 'Manga') lettering(g, s.author.toUpperCase(), 224, 430, 116, { color: s.art === 'garden' ? '#2f3f38' : '#ffffffe0', most: 10 })
}

// ---- The Kavita library ------------------------------------------------------------------------
const issueWord = (s, n = 1) => (s.kind === 'Manga' ? 'volume' : 'issue') + (n === 1 ? '' : 's')
const SERIES = [
  { id: 101, title: 'Neon Ronin', author: 'Dara Voss', kind: 'Comics', art: 'ronin', n: 14, read: 11, at: 9, each: 24, genres: ['Comics', 'Science Fiction'], about: 'A sword for hire walks the flooded lower city, where every debt is written in light. The last one she owes is to a building.' },
  { id: 102, title: 'Kite Season', author: 'Yuna Hoshi', kind: 'Manga', art: 'kite', n: 4, read: 1, at: 64, each: 186, genres: ['Manga', 'Family'], about: 'For one windy month a year a whole village stops working and looks up. Emi has never got a kite to stay in the air.' },
  { id: 103, title: 'The Long Eclipse', author: 'K. Ildan', kind: 'Comics', art: 'eclipse', n: 7, read: 3, at: 17, each: 28, genres: ['Comics', 'Fantasy'], about: 'The eclipse was forecast to last four minutes. Nine years later a lamplighter sets out to ask why.' },
  { id: 104, title: 'Blood Moon Rising', author: 'Orrin Pell', kind: 'Comics', art: 'moon', n: 18, read: 6, at: 0, each: 22, genres: ['Comics', 'Mystery'], about: 'Each issue is one hour of one night in a forest that is slightly larger every time somebody measures it.' },
  { id: 105, title: 'The Umbrella Repairer', author: 'Ren Aoba', kind: 'Manga', art: 'umbrella', n: 6, read: 0, at: 0, each: 172, genres: ['Manga', 'Everyday'], about: 'A tiny shop under a railway bridge mends umbrellas, and hears why each of them was broken.' },
  { id: 106, title: 'Moth Parade', author: 'T. Weller', kind: 'Comics', art: 'moth', n: 5, read: 0, at: 0, each: 26, genres: ['Comics', 'Fantasy'], about: 'Once in a generation the moths cross the city at walking pace, and somebody always follows them.' },
  { id: 107, title: 'Star Courier', author: 'M. Aster', kind: 'Comics', ids: [25, 6, 26], genres: ['Comics', 'Science Fiction'], about: 'One ship, no crew worth mentioning, and letters that are always a hundred years late.' },
  { id: 108, title: 'Iron Garden', author: 'Mina Tarr', kind: 'Comics', art: 'garden', n: 9, read: 9, at: 0, each: 24, genres: ['Comics', 'Fantasy'], about: 'The machines were told to look after the garden. Nobody told them what a garden was.' }
]
/** Single files on the same server, between the series. */
const SINGLES = [12, 7, 8, 36, 24]
/** Adds every issue as a book of its own, and every series as an entry that knows its issues. */
async function openKavita() {
  await Promise.all(['800 20px Manrope', '700 20px Manrope', '600 20px Crimson', '700 20px Crimson'].map(f => document.fonts.load(f)))
  await Promise.all(SERIES.map(async s => {
    if (!s.ids) {
      s.ids = Array.from({ length: s.n }, (_, k) => s.id * 100 + k + 1)
      books.push(...await Promise.all(s.ids.map(async (id, k) => {
        const picture = canvasOf(420, g => drawCover(g, s, k + 1))
        hues.set(id, hueOf(picture))
        return {
          id, title: s.title + (s.kind === 'Manga' ? ', volume ' : ' #') + (k + 1), author: s.author, format: 'CBZ', pages: s.each, percent: k < s.read ? 100 : k === s.read && s.at ? Math.max(1, Math.round(s.at / s.each * 100)) : 0,
          series: s.title, part: k + 1, genres: s.genres, language: 'en', about: s.about, cover: await saved(picture)
        }
      })))
      if (s.at) START[s.ids[s.read]] = s.at
    }
  }))
  for (const s of SERIES) {
    for (const b of books) if (s.ids.includes(b.id)) b.parent = s.id
    books.push({ id: s.id, issues: s.ids, title: s.title, author: s.author, format: 'CBZ', kind: s.kind, series: s.title, genres: s.genres, language: 'en', about: s.about, get pages() { return s.ids.reduce((n, i) => n + B(i).pages, 0) }, get percent() { const n = s.ids.filter(i => B(i).percent === 100).length; return n || s.ids.some(i => B(i).percent) ? Math.max(1, Math.floor(n / s.ids.length * 100)) : 0 } })
  }
  for (const b of books) byId.set(b.id, b)
}
const onKavita = i => i > 100 || !!B(i).parent || SINGLES.includes(i)
/** What stands in a library's grid: a series stands for its issues. */
const entry = i => B(i).parent ?? i

// ---- Series ------------------------------------------------------------------------------------
const issuesOf = i => B(i).issues
/** The issue a series offers: the one being read, or the first unread one after the last that was finished. */
function nextIssue(s) {
  const ids = issuesOf(s), on = State.recent.find(i => ids.includes(i) && B(i).percent && B(i).percent < 100)
  if (on) return on
  const last = ids.findLastIndex(i => B(i).percent === 100)
  return ids.slice(last + 1).find(i => B(i).percent < 100) ?? ids.find(i => B(i).percent < 100)
}
/** The book that stands for an entry: itself, or the issue of a series that comes next. */
const face = i => issuesOf(i) ? nextIssue(i) ?? issuesOf(i)[0] : i
const drawn = i => B(i).format === 'CBZ'
const rightToLeft = i => B(B(i).parent)?.kind === 'Manga'
/** The issues that are left, the next one first, then the ones already read. */
const unreadFirst = s => { const ids = issuesOf(s), at = ids.indexOf(face(s)), left = ids.filter(i => B(i).percent < 100); return [...left.filter(i => ids.indexOf(i) >= at), ...left.filter(i => ids.indexOf(i) < at), ...ids.filter(i => B(i).percent === 100).reverse()] }
const issueName = i => { const s = B(B(i).parent), w = issueWord(s); return w[0].toUpperCase() + w.slice(1) + ' ' + B(i).part }

// ---- Pages of a comic --------------------------------------------------------------------------
const drawnPages = new Map(), jackets = new Map()
/** A page as a picture, drawn when it is first needed. */
function comicPage(i, n) {
  if (n < 1 || n > B(i).pages) return ''
  const key = i + ':' + n
  if (!drawnPages.has(key)) {
    const s = SERIES.find(s => s.id === B(i).parent), scene = jackets.get(i)
    drawnPages.set(key, canvasOf(630, g => n === 1 && scene ? g.drawImage(scene, 0, 0, 300, 450) : n === 1 ? drawCover(g, s, B(i).part) : drawPanels(g, s?.art ? s : { kind: 'Comics', scene: g => g.drawImage(scene, 0, 0, 300, 450) }, B(i).part || 1, n)).toDataURL('image/jpeg', .86))
  }
  return drawnPages.get(key)
}
/** Draws the pages around the place you stopped, one at a time, before the comic is opened. */
let warming = 0
function warm(i) {
  clearTimeout(warming)
  if (!drawn(i)) return
  const at = startPage(i), list = [0, 1, -1, 2, -2, 3, -3, 4].map(d => at + d)
  const one = () => { comicPage(i, list.shift()); if (list.length) warming = setTimeout(one, 40) }
  warming = setTimeout(one, 700)
}
/** The cover was just in your hand, so an unread comic opens on the page after it. The tablet shows two pages, an even one first. */
const startPage = i => { const p = B(i).percent === 100 || !B(i).percent ? 2 : pageOf(i); return pad() ? p - p % 2 : p }
