// ---- Build notes -------------------------------------------------------------------------------
// One note per idea: what to try, the values, what it takes on each platform, the risk, the size.
const NOTES = {
  all: {
    what: 'One evening on a normal path: choose a book, open it, read, come back, look through the Library, a list and the Journal. Everything follows one rule. The book’s colour lies at the back, a sheet of content lies in front, and the sheet slides over it or away from it.',
    try: 'Press Play it, or do it yourself: swipe the big cover, tap it, tap the middle of a page for the bars, pull from the left edge to go back, then scroll the Library.'
  },
  over: {
    what: 'Scroll, and the list comes up over your book. The book does not disappear: it gets small and becomes the bar, so the way back to reading is always there. On the tablet the Library slides sideways over the reading pane, which stays as a narrow strip.',
    try: 'Phone: scroll the list slowly and stop half way, then throw it as fast as you can. Tablet: drag the sheet by its left edge, or press the first button beside All titles.',
    values: 'Phone: header 480 → bar 106 units, cover 160 → 34 wide. The words are gone after a third of the way, the small title comes in the last third. It never stops half way: from 42 % it goes on, a critically damped spring, stiffness 190. Tablet: pane 496 → 196, 4 → 6 columns, stiffness 110. Colour, the same in Graphite and Paper: the strongest hue of the cover at 22 % lightness with a glow of 40 %, both made darker until white text has a contrast of 8 and 5.8, and 13 % at the lower edge. Yellow and orange turn 12° towards copper.',
    android: 'The colour, cover and words become one layer behind the grid in <code>LibraryScreen.kt</code>, moved by the grid’s own scroll position inside <code>graphicsLayer</code>, so nothing recomposes while you scroll and the header is drawn in the same frame as the grid. The bar must never follow a frame later: that is what tore this page apart in a fast scroll before. On the tablet <code>ParallelLibraryBody.kt</code> moves the sheet as a layer and changes the column count once, half way, while the lower rows are faded out.',
    ios: '<code>visualEffect</code> moves everything that touches the sheet’s edge, because it is drawn together with the scroll. <code>onScrollGeometryChange</code> is only for what switches on or off. <code>ReadingHeader.swift</code> already holds the parts.',
    risk: 'Low on the phone. Medium on the tablet: the change of columns lays the grid out again and needs a measurement with your real library.',
    size: 'Medium', verdict: 'Build first. You liked this one, and every other screen here stands on it.'
  },
  reel: {
    what: 'The books you are reading lie on each other like a small pile. A swipe slides the front one out and tucks it behind the next, and the colour of the whole screen changes with it. The small button with the number spreads the pile out, so you see all of them at once. Nothing else stands above the books. Finished ones have their own folder in Lists.',
    try: 'Swipe the big cover, slowly and fast. Tap the button with the 8. Then tap All titles and choose Not started.',
    values: 'The covers beside the front one are drawn at 80 %, the ones behind them at 67 %. The spring is a little loose (damping .86, stiffness 170) and keeps the finger’s speed. The two colours cross over in the last half of the swipe. Spreading out: stiffness 78, each cover starts 3 % after the one before it. Another view or order: every cover travels to its new place in 0.48 s, and on the phone the list comes up by itself.',
    android: 'A small custom layout with one <code>Animatable</code> for the position. <code>LibraryCoverPalette.kt</code> already reads the cover’s colours. Decode the neighbours’ covers before they are needed. Spreading out needs shared elements between the pile and a new grid page. The menu sets the same status as Filters. The steps are in <a href="LIBRARY_BUILD.md">the build plan for the Library</a>.',
    ios: 'One <code>DragGesture</code> and one position, drawn with <code>offset</code>, <code>scaleEffect</code> and <code>zIndex</code>. Spreading out uses <code>matchedGeometryEffect</code> for the covers in view. The heading is a system <code>Menu</code>.',
    risk: 'Low. Two full-size colour fields are blended during a swipe, nothing else is heavy. Spreading out moves five covers at once.',
    size: 'Medium', verdict: 'Build first, together with the Library: it is the same header.'
  },
  kavita: {
    what: 'Kavita is the same page with another pile. Its library is made of series, so a series lies in the grid as a small stack: the issue that comes next on top, the two after it below. Tap it and the stack opens into its issues, unread ones first. The big pile holds one issue per series you follow, and the line under it has one piece per issue. A comic opens like a thin booklet on a dark ground. A manga opens from the other side.',
    try: 'Tap Neon Ronin in the grid, then an issue. To change the library, tap its name at the top on the phone, or use the rail on the tablet. In the reader go to the last page: the next issue waits behind it. Swipe Kite Season to see a manga.',
    values: 'Changing the library: critically damped, stiffness 150; sideways on the phone, up and down on the tablet, like their places in the rail. The stack: two covers, 7 units to the side and 10 down each, 20 % and 40 % darker. Opening it: the same spring as details, stiffness 78. Issues stand in three columns on the phone, five or eight on the tablet. The booklet uses the time of the opening book; a volume of 180 pages is as thick as a book, an issue of 24 is not.',
    android: '<code>LibrarySeriesNext.kt</code> already knows which issue comes next, and <code>LibrarySeriesStack.kt</code> draws the edges of a stack; here they become the real covers of the next two issues, so two more pictures load per tile. The series page uses the same two layers as the Library. The end page belongs beside <code>ComicReaderCompletion.kt</code>.',
    ios: '<code>LibrarySeriesNext.swift</code>, <code>LibrarySeriesStack.swift</code> and <code>LibrarySeriesPage.swift</code> hold the same parts.',
    risk: 'Low to medium. A grid of stacks draws up to three covers per tile: load the two lower ones small, and only for tiles in view. A comic is the easy case for the opening book, because its page is already a picture.',
    size: 'Medium', verdict: 'Build it with the Library, not after it: both sources share one header, one grid and one page for lists and series.'
  },
  open: {
    what: 'The Library slides away and the book comes to you. The cover swings open round its spine, the title page and two leaves turn, and the page you stopped on grows until you are reading. On the tablet it opens into a real spread. Going back closes the same book and puts it where it was.',
    try: 'Tap the big cover. In the book, pull from the left edge and hold it half open, then let go or change your mind.',
    values: '1.6 s to open, 1.1 s to close. Three beats that overlap: the book rises (0–38 %), the cover and leaves turn (20–82 %), the page grows (56–100 %). The page takes your reading colours from the spine outwards, so the text stays readable.',
    android: 'An overlay above <code>AppScreenHost.kt</code>, which already lets a back gesture hold a screen change half way. Covers turn with <code>rotationY</code> and <code>cameraDistance</code>. The last page has to be a picture of the real page. If the book needs longer than about a second, the title page stays open until it is ready, in place of <code>ReaderOpeningLayer.kt</code>. The leaves would carry grey lines, not text.',
    ios: '<code>rotation3DEffect</code> with the spine as anchor, above the reader, and a snapshot of its first page. <code>LibraryBookZoom.swift</code> already knows which cover the book came from.',
    risk: 'Medium to high. A big EPUB loads at the same moment and may drop frames. It needs a small test on your tablet before the full build. Comics and PDF are simpler: their first page is already a picture.',
    size: 'Large', verdict: 'Build it, but only after that test. It is the moment people will remember, and the one that must not stutter.', tempo: true
  },
  detail: {
    what: 'The cover you touch leaves the grid and slips into a pocket: the sheet with the text comes up over its lower edge. The page opens out of the cover itself. Close it, or pull it down, and the book goes back to its own place in the grid.',
    try: 'Scroll the Library, tap any book, scroll its details, then drag the page down.',
    values: 'Critically damped spring, stiffness 78, about 0.7 s. The cover rises 22 units on its way. 38 units of it stay in the pocket. Dimming stays at the approved 22 %, without blur.',
    android: '<code>LibraryBookOrigin</code> and <code>SheetZoom.kt</code> already pass the cover’s place to the phone sheet. What is new is the flying cover and the pocket in <code>LoopBookControls.kt</code>. On the tablet <code>AppEdgeSheet</code> is a window of its own, so the cover has to fly inside that window.',
    ios: 'The system zoom already opens details from the cover. The pocket is a change of layout. A cover that flies on its own replaces the system zoom.',
    risk: 'Low on the phone, medium on the tablet because of the separate window.',
    size: 'Medium', verdict: 'Build it third. The path is short because both apps already know where the cover was.'
  },
  sheets: {
    what: 'A sheet comes from the edge it belongs to: the bottom on the phone, the right side on the tablet. The page steps back a little, a second sheet pushes the first one back, and the rows arrive just after the sheet that carries them. A short choice opens as a small menu at its own button. Filters count the books as you choose, and the grid is dealt again when the sheet leaves.',
    try: 'Open Filter, then Genre, choose one and close both. Then change the order. Search, the first of the three joined buttons, Downloads and New list work too.',
    values: 'Damping .94, stiffness 112, about 0.55 s. The page goes to 92.5 % on the phone and 95.5 % on the tablet. Each row starts 26 units further away than the one before it. Menus: stiffness 420.',
    android: '<code>AppSideSheet.kt</code> and <code>AppSheetStack.kt</code> already know the edge and the nesting. The page behind needs the sheet’s progress to step back. The tablet panel then travels its full width; today it moves 12 dp and fades.',
    ios: 'The system sheet already does most of this on the phone. The iPhone app needs only the rows and the menu.',
    risk: 'Low. One layer is scaled. Rows move only while the sheet opens.',
    size: 'Small', verdict: 'Build it second. Small, and you meet it on every screen. It replaces the panel that came out of a button.'
  },
  lists: {
    what: 'Lists are folders in a drawer, each in the colour of its first book. Scrolling pushes them behind each other. The one you touch comes out and becomes the page, and its covers go to their places. The last folder, Finished, fills itself: every book you finish lands there, the newest on top, with its stars.',
    try: 'Phone: scroll the drawer, then open a folder. Tablet: open one and swipe its covers. Then mark a book finished in its details and look into the last folder.',
    values: 'Cards 196 high, 112 apart. Eight units of each covered card stay in view. Covered cards sink back by 3.4 % each. Opening uses the same spring as details, stiffness 78, and the three covers start 5 % apart.',
    android: '<code>ListsScreen.kt</code> is a lazy grid. The drawer needs a simple scrolling column, which is fine for a few dozen lists. <code>ListJackets.kt</code> already draws the three covers. The list page uses the same two layers as the Library.',
    ios: 'A <code>ScrollView</code> with <code>visualEffect</code> per card, and the same two-layer page.',
    risk: 'Low to medium: opening moves a card, three covers and a title at once.',
    size: 'Medium', verdict: 'Decide now. Lists is the next screen in the plan, and it is cheaper to build it this way once.'
  },
  journal: {
    what: 'The Journal’s panels are cards. Scrolling lays the next one over the last, until the last one lies on top of the pile. Below it waits the month before. Months do the same sideways: a newer month lies on top of an older one. The charts grow once, when you first see them.',
    try: 'Scroll to the very end, then press the month below the last card. Swipe a month sideways and hold it half way.',
    values: 'Each covered card keeps 10 units in view and gets 3.4 % smaller. Months: critically damped, stiffness 150. The month below moves 24 % of the way. The column ends one screen below the last card’s place, so that card can come all the way up. Bars take 0.7 s, once per month and visit.',
    android: '<code>JournalStatsContent.kt</code> is a <code>LazyColumn</code>. A pile needs a plain scrolling column with the offset undone per card. There are few cards, so that is safe.',
    ios: '<code>visualEffect</code> per card. Months in a paging scroll view.',
    risk: 'Low. Draw each chart once and move it as a layer.',
    size: 'Medium', verdict: 'Later. The Journal waits for your look first, and it reads well without this.'
  }
}
const choose = (set, name, now, list) => '<div class="pickms"><span>' + name + '</span>' + list.map(([v, t]) => '<button data-set="' + set + ':' + v + '" aria-pressed="' + (now === v) + '">' + t + '</button>').join('') + '</div>'

function noteFor(key) {
  if (key === 'build') return BUILD
  const n = NOTES[key], row = (name, text) => text ? '<tr><td>' + name + '</td><td>' + text + '</td></tr>' : ''
  return '<h2>' + ideaNow().name + '</h2><p>' + n.what + '</p><p><b>Try it.</b> ' + n.try + '</p>'
    + (n.tempo ? choose('tempo', 'Opening', String(TEMPO.ms), [['1200', '1.2 s'], ['1600', '1.6 s'], ['2200', '2.2 s']]) : '')
    + (n.values ? '<table>' + row('Values', n.values) + row('Android', n.android) + row('iPhone', n.ios) + row('Risk', n.risk) + row('Size', n.size) + row('My advice', n.verdict) + '</table>' : '')
}

const BUILD = '<h2>Where this stands</h2><p>This page shows the look both apps ship, Android 0.64.2 and iPhone build 41. The rules and the numbers are in <code>docs/design/system/</code>. Where this page and the system disagree, the system is right and this page gets corrected. Start at <code>docs/design/README.md</code>.</p>'
  + '<table><tr><th>Part of the look</th><th>Android</th><th>iPhone and iPad</th></tr>'
  + [['Two layers: the book’s deep colour behind, a sheet of content in front', 'Yes', 'Yes'], ['The pile of the books you are reading, no In progress and Finished shelves', 'Yes', 'Yes'], ['Kavita’s series as stacks, lists as folders in a drawer, the Journal as piles of cards', 'Yes', 'Yes; on a wide iPad only one column piles'], ['Search without a tab: three joined buttons in the Library, a field in Lists', 'Yes', 'Yes'], ['The sheet alone for a filter, a search, a series and a list’s page; Read as a pill on a phone', 'Yes', 'To do: a series still shows its pile, the iPad keeps the pile beside a filter'], ['On a tablet the colour runs behind the clock and the rail', 'Yes', 'To do: on the iPad it begins below the clock'], ['The tablet Library: four widths, Sort as a menu, title bars with only the name, the slimmer row', 'Yes', 'To do on the iPad'], ['The book opens, the pile spreads, the cover slips into its details', 'Yes, with a switch each', 'To do']].map(r => '<tr>' + r.map(x => '<td>' + x + '</td>').join('') + '</tr>').join('') + '</table>'
  + '<h3>Decided by the owner on 29 December 2026</h3><ul><li>Where the two apps differed, Android’s way is the look, and the iPhone’s difference is work to do: the sheet alone, the colour behind the clock, the tablet Library, piles in every column.</li><li>The three movements belong to the look: the book that opens, the pile that spreads, the cover that slips into its details.</li><li>This page is the prototype for the frame, the Library, Lists and the Journal. Loop 1.0 (<code>screens/Yabai.html</code>) stays the drawing only for the readers, book details, Settings, Filters and the sheets.</li></ul>'
  + '<h3>Not drawn here yet</h3><p>Built in the app and written down in the system, but this page still shows less. Follow the system page named.</p><ul><li>The Library’s fourth width, the full window, and its status bar band (<code>LibraryHome</code>, Four widths).</li><li>Search and Filter in the heading of a series and of a list on a tablet, and Download inside the ••• menu there (<code>LibraryHome</code>, The issue browser).</li><li>Sort as a menu at its button on a tablet (<code>LibraryHome</code>, <code>LoopMenu</code>).</li><li>Search’s “Filter by” pills, the marked letters and “Show all” (<code>AppSearchPanel</code>).</li><li>Lists’ row of places and its menu (<code>ListsScreen</code>).</li><li>The Journal’s period row with Month and Year (<code>JournalScreen</code>), and how a pile ends with its last card on top (<code>AppCardPile</code>).</li><li>The Journal’s lit panels: each with its own colour of light that drifts slowly and stands still with Reduce Motion, and the deck of cards they lie in. No mockup exists; the system page and the code are the record (<code>JournalScreen</code>).</li><li>The Read pill 12 above the dock: a series’ page here has no dock, so the pill stands at the foot (<code>AppReadPill</code>).</li><li>Settings, the readers, Filters and book details in full: see Loop 1.0.</li></ul>'
  + '<h3>What this page cannot show</h3><ul><li>If a tablet keeps up with a library of real size and real covers. The comics here are drawn for this page, except Star Courier and Night Ferry.</li><li>How the drags feel under a finger. Speed and feel are judged on the owner’s devices.</li></ul>'
