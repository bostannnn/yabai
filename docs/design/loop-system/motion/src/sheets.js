// ---- Sheets and menus --------------------------------------------------------------------------
const safe = t => t.replace(/[&<>"]/g, c => '&#' + c.charCodeAt(0) + ';')
/** A row that chooses (a check) or leads on (an arrow). */
const pick = (name, note, act, on, data = '') => '<button class="pickY" data-act="' + act + '" ' + (on === undefined ? '' : 'aria-pressed="' + on + '" ') + data + '><span><b>' + name + '</b><small>' + (note || '') + '</small></span>' + (on === undefined ? icon('right', 17) : icon('check', 19, 2.4)) + '</button>'
const bookRow = (i, note) => '<button class="bookY" data-act="detail" data-id="' + i + '" aria-label="' + B(i).title + ', details">' + cover(i) + '<span><b>' + B(i).title + '</b><small>' + (note || B(i).author) + '</small></span>' + icon('right', 17) + '</button>'
const megabytes = i => (B(i).pages * (B(i).format === 'EPUB' ? .011 : .32)).toFixed(1)
const ANY = { Genre: 'Any', Author: 'Any', Series: 'Any', Language: 'Any', Pages: 'Any length' }

const SHEETS = {
  filter(list) {
    const s = new Sheet('Filters', '<div class="chips"></div>' + Object.keys(ANY).map(k => pick(k, ANY[k], 'facet', undefined, 'data-k="' + k + '"')).join(''), '<button class="go plain" data-act="back"></button>')
    $('.card>header h3', s.node).after(el('<span class="grow"></span>'), el('<button class="clear" data-act="clear">Clear</button>'))
    s.list = list
    s.update = () => {
      const n = list.ids().length, status = new Map(list.values('Status'))
      $('.chips', s.node).innerHTML = ['In progress', 'Not started', 'Finished'].map(v => '<button data-act="toggle" data-k="Status" data-v="' + v + '" aria-pressed="' + !!list.on.Status?.includes(v) + '">' + v + ' <small>' + (status.get(v) || 0) + '</small></button>').join('') + '<button data-act="ondevice" aria-pressed="' + list.device + '">On this device</button>'
      for (const b of $$('.pickY', s.node)) { const on = list.on[b.dataset.k] || []; $('small', b).textContent = on.join(', ') || ANY[b.dataset.k]; b.classList.toggle('chosen', !!on.length) }
      $('.clear', s.node).disabled = !list.count
      $('footer .go', s.node).textContent = n ? 'Show ' + count(n) : 'No books match'
    }
    s.closing = () => list.deal()
    s.update()
    return s
  },
  facet(list, k) {
    const s = new Sheet(k, list.values(k).map(([v, n]) => pick(v, count(n), 'toggle', !!list.on[k]?.includes(v), 'data-k="' + k + '" data-v="' + safe(v) + '"')).join(''), '<button class="go plain" data-act="back"></button>')
    s.list = list
    s.update = () => {
      for (const b of $$('.pickY', s.node)) b.setAttribute('aria-pressed', !!list.on[k]?.includes(b.dataset.v))
      $('footer .go', s.node).textContent = 'Done · ' + count(list.ids().length)
    }
    s.closing = () => layers.forEach(l => l !== s && l.update?.())
    s.update()
    return s
  },
  sort(b, list) {
    const m = new Menu(b, 'Sort', [list.first, ...Object.keys(SORTS)].map(t => '<button data-act="sorted" aria-pressed="' + (list.sort === t) + '">' + t + icon('check', 17, 2.4) + '</button>').join(''))
    m.list = list
    return m
  },
  source: b => new Menu(b, 'Source', '<button data-act="back" aria-pressed="true">Grimmory' + icon('check', 17, 2.4) + '</button><button data-act="later" data-name="Kavita">Kavita</button><button data-act="later" data-name="Local">Local files</button>'),
  search() {
    const s = new Sheet('Search', '<label class="field find">' + icon('search', 19) + '<input type="text" placeholder="Title, author or series" aria-label="Search the Library" autocomplete="off" spellcheck="false"></label><div class="hits"></div>'), input = $('input', s.node)
    s.face.classList.add('tall')
    s.update = () => {
      const q = input.value.trim().toLowerCase(), hits = q ? books.filter(b => [b.title, b.author, b.series || '', ...b.genres].some(t => t.toLowerCase().split(/\s+/).some((_, k, a) => a.slice(k).join(' ').startsWith(q)))).map(b => b.id) : State.reading.slice(0, 5)
      $('.hits', s.node).innerHTML = '<h4>' + (q ? hits.length ? count(hits.length) : 'No books found' : 'In progress') + '</h4>' + hits.map(i => bookRow(i)).join('')
      s.roller.y = 0
    }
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
  more: () => new Sheet('Library', pick('Downloads', count(State.device.size) + ' on this device', 'downloads') + pick('Search', 'Title, author or series', 'search') + pick('Source', 'Grimmory', 'source') + pick('Refresh', State.fresh || 'Today, 09:12', 'refresh')),
  addlist(i) {
    const s = new Sheet('Add to list', '<div class="hits"></div>' + pick('New list', 'Name it and choose its books', 'newlist'), '<button class="go plain" data-act="back">Done</button>')
    s.i = i
    s.update = () => { $('.hits', s.node).innerHTML = LISTS.map((l, n) => [l, n]).filter(([l]) => l.place === 'Your lists').map(([l, n]) => pick(l.name, l.ids.length ? count(l.ids.length) : 'Empty', 'inlist', l.ids.includes(i), 'data-n="' + n + '"')).join('') }
    s.closing = () => Lists.fill()
    s.update()
    return s
  },
  newlist(i) {
    const ids = [...new Set([i, ...State.reading, ...State.finished].filter(Boolean))].slice(0, 14)
    const s = new Sheet('New list', '<label class="field">Name<input type="text" value="Rivers and maps" aria-label="Name" maxlength="28" autocomplete="off" spellcheck="false"></label><h4>Books</h4><div class="row picks">' + ids.map((x, k) => '<button data-act="pick" data-id="' + x + '" aria-pressed="' + (k < (i ? 1 : 3)) + '" aria-label="' + B(x).title + '">' + cover(x) + '<i>' + icon('check', 15, 3) + '</i></button>').join('') + '</div>', '<button class="go plain" data-act="create"></button>')
    s.update = () => { $('footer .go', s.node).textContent = 'Create list with ' + count($$('.picks [aria-pressed=true]', s.node).length) }
    s.update()
    return s
  }
}

/** A book has changed: every place that shows it follows. */
function changed(i) {
  Library.refresh(i)
  for (const l of layers) l.mark ? l.mark(i) : l instanceof Sheet && l.update?.()
  topLayer()?.aim?.()
}
