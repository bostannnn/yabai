// ---- Sheets and menus --------------------------------------------------------------------------
const safe = t => t.replace(/[&<>"]/g, c => '&#' + c.charCodeAt(0) + ';')
/** A row that chooses (a check) or leads on (an arrow). */
const pick = (name, note, act, on, data = '') => '<button class="pickY" data-act="' + act + '" ' + (on === undefined ? '' : 'aria-pressed="' + on + '" ') + data + '><span><b>' + name + '</b><small>' + (note || '') + '</small></span>' + (on === undefined ? icon('right', 17) : icon('check', 19, 2.4)) + '</button>'
const bookRow = (i, note) => '<button class="bookY" data-act="' + (issuesOf(i) ? 'series' : 'detail') + '" data-id="' + i + '" aria-label="' + B(i).title + ', ' + (issuesOf(i) ? 'series' : 'details') + '">' + cover(i) + '<span><b>' + B(i).title + '</b><small>' + (note || B(i).author) + '</small></span>' + icon('right', 17) + '</button>'
const megabytes = i => (B(i).pages * (B(i).format === 'EPUB' ? .011 : .32)).toFixed(1)
const ANY = { 'Reading status': 'Any', Genre: 'Any', Author: 'Any', Series: 'Any', Language: 'Any', Pages: 'Any length' }

const SHEETS = {
  filter(list) {
    const s = new Sheet('Filters', Object.keys(ANY).filter(k => list.values(k).length > 1 || list.on[k]?.length).map(k => pick(k, ANY[k], 'facet', undefined, 'data-k="' + k + '"')).join(''), '<button class="go plain" data-act="back"></button>')
    $('.card>header h3', s.node).after(el('<span class="grow"></span>'), el('<button class="clear" data-act="clear">Clear</button>'))
    s.list = list
    s.update = () => {
      const n = list.ids().length
      for (const b of $$('.pickY', s.node)) { const on = list.on[b.dataset.k] || []; $('small', b).textContent = on.join(', ') || ANY[b.dataset.k]; b.classList.toggle('chosen', !!on.length) }
      $('.clear', s.node).disabled = !list.count
      $('footer .go', s.node).textContent = n ? 'Show ' + count(n, 'title') : 'Nothing matches'
    }
    s.closing = () => list.deal()
    s.update()
    return s
  },
  facet(list, k) {
    const s = new Sheet(k, list.values(k).map(([v, n]) => pick(v, count(n, 'title'), 'toggle', !!list.on[k]?.includes(v), 'data-k="' + k + '" data-v="' + safe(v) + '"')).join(''), '<button class="go plain" data-act="back"></button>')
    s.list = list
    s.update = () => {
      for (const b of $$('.pickY', s.node)) b.setAttribute('aria-pressed', !!list.on[k]?.includes(b.dataset.v))
      $('footer .go', s.node).textContent = 'Done · ' + count(list.ids().length, 'title')
    }
    s.closing = () => layers.forEach(l => l !== s && l.update?.())
    s.update()
    return s
  },
  sort(b, list) {
    const m = new Menu(b, 'Sort', [list.first, ...Object.keys(list.sorts)].map(t => '<button data-act="sorted" aria-pressed="' + (list.sort === t) + '">' + t + icon('check', 17, 2.4) + '</button>').join(''))
    m.list = list
    return m
  },
  /** What the heading shows, with how many wait behind each choice. */
  view(b, list) {
    const row = v => { const n = list.all().filter(VIEWS[v]).length; return '<button data-act="viewed" data-v="' + v + '" aria-pressed="' + (list.view === v) + '"' + (n || list.view === v ? '' : ' disabled') + '><span>' + v + '<small>' + n + '</small></span>' + icon('check', 17, 2.4) + '</button>' }
    const all = ['All titles', ...list.shortcuts, 'On this device']
    return new Menu(b, 'Show', all.map(row).join('') + (Library.source ? '<hr>' + ['Books', 'Comics', 'Manga'].map(row).join('') : ''))
  },
  source: b => new Menu(b, 'Source', SOURCES.map((s, k) => '<button data-act="tosource" data-n="' + k + '" aria-pressed="' + (k === Library.source) + '">' + s.name + icon('check', 17, 2.4) + '</button>').join('') + '<button data-act="later" data-name="Local">Local files</button>'),
  search(lists) {
    const name = lists ? 'Search lists and books' : 'Search ' + SOURCES[Library.source].name
    const s = new SearchPage(name), input = $('input', s.node), has = (t, q) => t.toLowerCase().split(/\s+/).some((_, k, a) => a.slice(k).join(' ').startsWith(q))
    s.update = () => {
      const q = input.value.trim().toLowerCase(), hits = $('.hits', s.node)
      if (lists) {
        const names = q ? LISTS.filter(l => has(l.name, q)) : [], inside = q ? [...new Set(LISTS.flatMap(l => l.ids))].filter(i => has(B(i).title, q)) : []
        hits.innerHTML = !q ? '<p class="quiet">Looks through every list and the books in them.</p>' : !names.length && !inside.length ? '<h4>No matches</h4>'
          : (names.length ? '<h4>Lists</h4>' + names.map(l => pick(l.name, counted(l.ids) + ' · ' + (l.place || 'Your lists'), 'back')).join('') : '')
          + (inside.length ? '<h4>Books in your lists</h4>' + inside.map(i => bookRow(i, B(i).author + ' · ' + LISTS.filter(l => l.ids.includes(i)).map(l => l.name).join(', '))).join('') : '')
      } else {
        const found = q ? Library.shown.all().map(B).filter(b => [b.title, b.author, b.series || '', ...b.genres].some(t => has(t, q))).map(b => b.id) : SOURCES[Library.source].ids().slice(0, pad() ? 7 : 3)
        hits.innerHTML = '<h4>' + (q ? found.length ? count(found.length, 'title') : 'No matches' : 'Recently read') + '</h4>'
          + (q ? found.map(i => bookRow(i, B(i).author + ' · ' + (B(i).percent ? percentOf(i) + '% read' : SOURCES[+onKavita(i)].name))).join('')
            : '<div class="recent">' + found.map(i => '<button data-act="' + (issuesOf(i) ? 'series' : 'detail') + '" data-id="' + i + '">' + cover(i) + '<b>' + B(i).title + '</b><small>' + percentOf(i) + '% read</small></button>').join('') + '</div>')
        if (q && found.length) {
          const show = el('<button class="go plain">Show all ' + found.length + '</button>')
          show.onclick = () => { Library.shown.search = { query: input.value, ids: found }; s.hide(); Library.deal() }
          hits.append(show)
        }
      }
      s.roller.y = 0
    }
    if (!lists) input.value = Library.shown.search?.query || ''
    input.addEventListener('input', s.update)
    s.settled = () => input.focus({ preventScroll: true })
    s.update()
    return s
  },
  downloads() {
    const s = new Sheet('Downloads', '<p class="total"></p><div class="hits"></div>')
    s.update = () => {
      const ids = [...State.device]
      $('.total', s.node).textContent = ids.length ? count(ids.length) + ' on this device · ' + ids.reduce((n, i) => n + +megabytes(i), 0).toFixed(0) + ' MB' : 'Nothing on this device yet. Open a book and press Download.'
      $('.hits', s.node).innerHTML = ids.map(i => bookRow(i, B(i).author + ' · ' + megabytes(i) + ' MB')).join('')
    }
    s.update()
    return s
  },
  more: () => new Sheet('Library', pick('Downloads', count(State.device.size) + ' on this device', 'downloads') + pick('Source', SOURCES[Library.source].name, 'source') + pick('Refresh', State.fresh || 'Today, 09:12', 'refresh')),
  addlist(i) {
    const s = new Sheet('Add to list', '<div class="hits"></div>' + pick('New list', 'Name it and choose its books', 'newlist'), '<button class="go plain" data-act="back">Done</button>')
    s.i = i
    s.update = () => { $('.hits', s.node).innerHTML = LISTS.map((l, n) => [l, n]).filter(([l]) => l.place === 'Your lists').map(([l, n]) => pick(l.name, l.ids.length ? count(l.ids.length) : 'Empty', 'inlist', l.ids.includes(i), 'data-n="' + n + '"')).join('') }
    s.closing = () => Lists.fill()
    s.update()
    return s
  },
  newlist(i) {
    const ids = [...new Set([i, ...[...State.reading, ...State.finished].map(entry)].filter(Boolean))].slice(0, 14)
    const s = new Sheet('New list', '<label class="field">Name<input type="text" value="Rivers and maps" aria-label="Name" maxlength="28" autocomplete="off" spellcheck="false"></label><h4>Books</h4><div class="row picks">' + ids.map((x, k) => '<button data-act="pick" data-id="' + x + '" aria-pressed="' + (k < (i ? 1 : 3)) + '" aria-label="' + B(x).title + '">' + cover(x) + '<i>' + icon('check', 15, 3) + '</i></button>').join('') + '</div>', '<button class="go plain" data-act="create"></button>')
    s.update = () => { $('footer .go', s.node).textContent = 'Create list with ' + count($$('.picks [aria-pressed=true]', s.node).length) }
    s.update()
    return s
  }
}

/** A book has changed: every place that shows it follows. */
function changed(i) {
  Library.refresh(i)
  if (layers.some(l => l.origin?.folder)) Lists.stale = true
  else if (Lists.node) Lists.fill()
  for (const l of layers) l.mark ? l.mark(i) : l instanceof Sheet && l.update?.()
  topLayer()?.aim?.()
}
