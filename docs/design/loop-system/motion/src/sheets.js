// ---- Sheets and menus --------------------------------------------------------------------------
const pick = (name, note, act = 'pick', on = false) => '<button class="pickY" data-act="' + act + '" aria-pressed="' + on + '"><span><b>' + name + '</b>' + (note ? '<small>' + note + '</small>' : '') + '</span>' + (act === 'pick' ? icon('check', 19, 2.4) : icon('right', 17)) + '</button>'
const SHEETS = {
  filter: () => new Sheet('Filters', '<div class="chips">' + ['In progress', 'Unread', 'Finished', 'On this device'].map((t, k) => '<button data-act="pick" aria-pressed="' + (k === 0) + '">' + t + '</button>').join('') + '</div>'
    + pick('Genre', 'Any', 'genre') + pick('Author', 'Any', 'none') + pick('Series', 'Any', 'none') + pick('Language', 'Any', 'none') + pick('Pages', 'Any length', 'none'), '<button class="go plain" data-act="back">Show 36 books</button>'),
  genre: () => new Sheet('Genre', ['Adventure', 'Crime', 'Fantasy', 'Historical', 'Literary Fiction', 'Mystery', 'Science Fiction'].map((t, k) => pick(t, [4, 3, 9, 5, 11, 4, 7][k] + ' books', 'pick', k === 2)).join('')),
  more: () => new Sheet('Library', pick('Next up', 'What to read after this one', 'none') + pick('Select books', 'Mark, download or add to a list', 'none') + pick('Change source', 'Grimmory', 'none') + pick('Refresh', 'Today, 09:41', 'none')),
  addlist: () => new Sheet('Add to list', ['Want to read', 'Across the meridian', 'Winter reading'].map((t, k) => pick(t, ['5 books', '6 books', 'Empty'][k], 'pick', k === 1)).join('') + pick('New list', 'Name it and add this book', 'newlist'), '<button class="go plain" data-act="back">Done</button>'),
  newlist: () => new Sheet('New list', '<label class="field">Name<input value="Rivers and maps" aria-label="Name"></label>' + pick('Keep on this device', 'Downloads new books', 'pick') + pick('Reading order', 'Your order', 'none'), '<button class="go plain" data-act="back">Create list</button>'),
  sort: b => new Menu(b, 'Sort', ['Last read', 'Title', 'Author', 'Date added', 'Pages'].map((t, k) => '<button data-act="sorted" aria-pressed="' + ($('.sortname').textContent === t) + '">' + t + icon('check', 17, 2.4) + '</button>').join(''))
}
