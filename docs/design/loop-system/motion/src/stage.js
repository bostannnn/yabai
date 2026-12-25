// ---- What is on, and where things come from ----------------------------------------------------
const IDEAS = ['cover', 'over', 'panels', 'ledge', 'light', 'journal', 'fan', 'landed']
const Lab = { view: 'cover', today: false, reduce: reduced, open: 'turn', roll: true, mix: new Set(IDEAS.filter(k => k !== 'panels')) }
/** Is this idea running? In its own view only that idea runs, so it can be judged alone. */
const on = k => !Lab.today && (Lab.view === 'together' || Lab.view === 'ranking' ? Lab.mix.has(k) : Lab.view === k)
const moves = k => on(k) && !Lab.reduce

let ghosts, underlay, tapped = null
const PANEL_DIM = .22

// Covers are data URLs. A short key is enough to tell them apart.
const srcKey = s => s ? s.length + s.slice(-48) : ''
const coverIds = new Map(books.map(b => [srcKey(b.cover), b.id]))
const coverId = node => coverIds.get(srcKey((node?.matches('img') ? node : $('img', node || document.body))?.getAttribute('src')))

const flows = () => $$('#flows>.flow', D2())
const flowOf = state => flows().find(f => f.state === state)
const seen = b => b && b.w > 0 && b.x > -b.w * .5 && b.x < dims[form][0] - b.w * .5 && b.y > (form ? 60 : 40) - b.h * .5 && b.y < dims[form][1] - b.h * .35

/** Remembers a cover by place and book, because Loop redraws its lists on every change. */
function coverSpot(node) {
  const host = node.closest('.shelf') ? 'shelf' : node.closest('.hero') ? 'card' : node.closest('.chipY') ? 'chip' : node.closest('#flows>.flow')?.state || 'grid'
  return { host, id: coverId(node) }
}
function hostNode(host) {
  if (host === 'shelf') return select('.shelf')
  if (host === 'card') return select('.hero')
  if (host === 'chip') return select('.chipY')
  if (host === 'grid') return select('.grid')
  return flowOf(host)
}
function findCover(spot) {
  const host = spot && hostNode(spot.host)
  if (!host || !host.getClientRects().length) return null
  return $$('.book,.jacket', host).find(c => !c.closest('.mosaic') && coverId(c) === spot.id && seen(restBox(c))) || null
}
/** Where a book lives now: the place it came from, then the reading card, the grid and the shelf. */
function homeOf(spot) {
  for (const host of new Set([spot?.host, 'card', 'chip', 'grid', 'shelf'])) {
    const place = host && { host, id: spot.id }, node = findCover(place)
    if (node) return place
  }
  return null
}

function buttonSpot(b) {
  const flow = b.closest('#flows>.flow')
  return { flow: flow?.state, name: b.getAttribute('aria-label') || b.textContent.trim(), node: b }
}
function findButton(spot) {
  if (!spot) return null
  if (spot.node.isConnected && spot.node.getClientRects().length) return spot.node
  const host = spot.flow ? flowOf(spot.flow) : D2()
  if (!host) return null
  return $$('button', host).find(b => (b.getAttribute('aria-label') || b.textContent.trim()) === spot.name && b.getClientRects().length) || null
}

function noteTap(e) {
  const b = e.target.closest?.('button,[role=button]')
  if (!b || !D2().contains(b) || b.closest('.ghostsY')) return
  const c = b.matches('.feature') ? $('.heroCover', b) : b.matches('.tile,.coverBtn,.resumeY,.lineRow,.chipY') ? $('.book,.jacket', b) : null
  const pile = b.querySelector('.mosaic')
  tapped = {
    at: performance.now(), button: buttonSpot(b), box: restBox(b), html: b.innerHTML, wide: b.offsetWidth > 120,
    round: parseFloat(getComputedStyle(b).borderRadius) || 0,
    cover: c && !pile ? { ...coverSpot(c), box: restBox(c) } : null,
    pile: pile ? { host: b.closest('#flows>.flow')?.state, index: $$('.mosaic', b.closest('#flows>.flow') || D2()).indexOf(pile), box: restBox(pile) } : null
  }
}
const freshTap = () => tapped && performance.now() - tapped.at < 900 ? tapped : null

// ---- The page behind ---------------------------------------------------------------------------
/** Everything that can hold the page: each part shrinks around the middle of the window. */
const backParts = '.scroller,.mast,.journal,.device>nav,.railnav,#flows>.stage'
const backPartsWide = '.hero,.shelfwrap,.sideTitle,.titlebar,.grid,.context,.mast,.journal,.railnav,.sheetback,#flows>.stage'
function placeBack() {
  const d = D2(), { w, h } = screenBox()
  for (const p of $$(form === 2 ? backPartsWide : backParts, d)) {
    if (!p.getClientRects().length) continue
    const b = restBox(p)
    p.style.transformOrigin = px(w / 2 - b.x) + ' ' + px(h / 2 - b.y)
  }
}
function drawBack() {
  let depth = 0
  for (const p of panels.values()) if (p.modal) depth = Math.max(depth, p.presence())
  if (Flight.now && moves('cover')) depth = Math.max(depth, unit(Flight.now.p.x * 1.6))
  const allowed = moves('panels') || moves('cover') && (Flight.now || [...panels.values()].some(p => p.kind === 'zoom'))
  const amount = allowed ? depth : 0
  const d = D2()
  if (amount > 0 && !d.classList.contains('steppedY')) {
    placeBack()
    d.classList.add('steppedY')
  }
  d.style.setProperty('--back', amount.toFixed(4))
  if (!amount) d.classList.remove('steppedY')
}
