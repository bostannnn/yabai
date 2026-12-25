// ---- What each idea is, and what it takes to build -------------------------------------------------
// Springs are written as the apps write them: damping / stiffness. Times are to within 1% of rest.
const NOTES = {
  cover: {
    name: 'The cover becomes the book',
    line: 'It lifts off, opens, and goes back to its place',
    what: 'The cover you touch lifts off its shelf, comes to the middle and opens. On the tablet its back turns into the left page. Going back closes the book and puts it where it came from. In details, the same cover leads and the page opens around it.',
    try: ['Tap the reading card, then the back arrow.', 'Tap back while the book is still opening: it turns round where it is.', 'While reading, drag from the left edge. The book follows your finger, and stays if you let go early.', 'Tap a cover on the shelf for details, then close them.', '“Page not ready yet” shows how the closed book waits for a slow page.'],
    tryWide: ['Tap the reading card. The back of the cover becomes the left page.', 'Tap back while the book is still opening: it turns round where it is.', 'While reading, drag from the left edge.', 'Tap a cover in the grid. Details open from it, not from the side.', '“Page not ready yet” shows how the closed book waits for a slow page.'],
    verdict: 'Build first, in two steps.', why: 'This is the strongest idea, and the one only a reading app can have. Start with tablet details, which today ignore the cover you touched. The reader comes second, because it needs the page to be ready in time. I prefer the opening cover to the fade: in the fade, cover and text lie over each other for a moment.',
    today: 'On both phones, details already grow out of the cover. On the tablet they slide in 12 dp from the side with a fade. The reader opens on its own waiting screen (small cover, title, a moving line) and fades into the page.',
    reduce: 'The reader fades in 210 ms and details in about 170 ms. Nothing travels or turns.',
    values: ['Open: spring .92 / 190, about 400 ms. Close: .9 / 230, about 340 ms.', 'The closed book rests at 42% of the way, 336 high on the phone and 430 on the tablet. A slow page waits there.', 'The cover turns 100° on the phone and 180° on the tablet, around its spine.', 'Details: the app’s spatial spring .8 / 380, corners from 6 to 34 (29 on the tablet).', 'The page behind darkens 22% and shrinks 5% (2.2% on the tablet). Bars fade in over 160 ms once the page lies still.'],
    compose: 'Library and reader are two states of one AppScreenHost (UnifiedReaderRoute), so one layer above both can carry the cover. SheetZoom and LibraryBookOrigin already pass a cover’s rectangle to the phone sheet; the tablet’s AppEdgeSheet can use the same origin. It is a separate window, so a shared element cannot cross into it: pass the rectangle. ReaderOpeningLayer becomes the resting book. The turn is rotationY in graphicsLayer. The page under it must be a picture of the page, never the live EPUB view.',
    swift: 'Details already do this (LibraryBookZoom, LoopSheetOrigin). The reader needs its own overlay above the app: a snapshot of the page and rotation3DEffect around the leading edge. The system zoom cannot turn a cover.',
    risk: 'High for the reader. The first EPUB page can arrive after the cover, and a picture of a full tablet page costs memory: take it at half size while it moves. Low for details.',
    size: 'Tablet details: medium. Reader on both apps: large.'
  },
  over: {
    name: 'The Library slides over the card',
    line: 'Your books cover the reading card, which folds into a bar',
    what: 'The Library is a sheet with its own edge. On the phone it moves up over the reading card while you scroll, and the card folds into a bar with title, progress and cover. On the tablet the grid slides over the reading pane, and the cover moves up into the title bar.',
    try: ['Scroll slowly up and down. The card follows the scroll and has no timing of its own.', 'Tap the folded bar to go on reading.'],
    tryWide: ['Tap the pane button to the right of “All titles”.', 'Drag the small grip on the edge between the halves, and let go halfway.', 'Tap the button twice quickly: it turns round where it is.', 'Tap the small cover in the title bar to go on reading.'],
    verdict: 'Build first.', why: 'This is the closest answer to “elements sliding on each other”, and you feel it on every scroll. It also earns its place: the book you are reading stays one tap away. The price on the phone: while the card is folded, the source name (Grimmory ▾) is hidden until you scroll back up.',
    today: 'On the phone the card scrolls away with the page. On the tablet the pane disappears at once and the grid jumps from four columns to six.',
    reduce: 'On the phone the bar replaces the card halfway, with a fade tied to the scroll. On the tablet the two layouts cross-fade in 150 ms.',
    values: ['Phone: tied to the scroll. The bar is 112 high, the sheet’s corners are 28.', 'The jacket goes to 35 × 53. Small texts are gone after 30% of the way.', 'Tablet: spring .92 / 260, about 340 ms. The sheet’s edge moves from 480 to 90.', 'The pane behind shrinks 6% and fades to half. Past the ends the drag gives 20%.'],
    compose: 'Phone: the card leaves the scrolling grid and sits behind it. Its parts move in graphicsLayer, reading the grid’s scroll offset while drawing, so nothing is laid out per frame. Tablet: ParallelLibraryBody with an anchored drag. The prototype draws both grids during the slide. In the app, slide the four-column grid and let the covers take their new places once, at the end.',
    swift: 'Phone only. Read the scroll offset and move the card’s parts with visualEffect, so nothing is laid out again.',
    risk: 'Medium. The phone part is cheap if it only draws. Changing the columns of a long grid during the slide is the expensive moment on the tablet: measure it there first.',
    size: 'Phone: medium on each app. Tablet: medium.'
  },
  panels: {
    name: 'Panels come out of their button',
    line: 'And go back into it; the page behind steps back',
    what: 'A panel grows out of the button you touched and goes back into it. The page behind steps back a little. A panel opened from a panel lies on top, and the first one moves back.',
    try: ['Tap ⋯ at the top, then “Sort and display”.', 'Go back, then close. The panel returns into ⋯.', 'Pull a sheet down by its head and let go early.', 'Tap Close while it is still growing.'],
    tryWide: ['Tap Filter, Sort or ⋯ in the title bar.', 'Tap a cover, then its series, and look at how the panels lie on each other.', 'Tap Close while it is still growing.'],
    verdict: 'Build later, and only on the tablet.', why: 'On the tablet the panel opens next to its button, so the movement is short and clear. On the phone it has to cross the whole screen to the bottom, which I notice as an effect. A sheet that rises from the bottom edge is calmer and near your thumb. Moving the page back for nested panels is worth taking on its own.',
    today: 'Phone sheets rise from the bottom. Tablet panels slide in 12 dp with a fade, 190 ms. Nested panels darken the one below.',
    reduce: 'Panels fade in about 170 ms. The page behind does not move.',
    values: ['Spring .8 / 380, about 320 ms.', 'Content appears between 30% and 85% of the way.', 'The page behind shrinks 5% (2.2% on the tablet), with the plain 22% dimming and no blur.', 'A covered panel moves back 15 and shrinks 5.5%. On the tablet it moves 34 to the left and shrinks 4%.'],
    compose: 'SheetZoom draws exactly this for covers; give it the button’s rectangle. AppSheetStack already knows which panel lies on which, so it can drive the step back. Every panel is its own window: the page behind has to read the progress from the stack.',
    swift: 'LoopSheetSource on the button gives the system’s version of this. Its curve and the page behind are then decided by iOS.',
    risk: 'Medium. Shrinking the whole Library behind a panel redraws the grid. Keep it in one layer and measure.',
    size: 'Tablet: medium. Step back for nested panels alone: small.'
  },
  ledge: {
    name: 'Books stand on a shelf',
    line: 'A thin board, a contact shadow, a tilt when pressed',
    what: 'Each row of covers stands on one thin board that runs to the edge of the page. The part of the board under a book lights up as far as you have read, so the separate progress line goes. A pressed cover tips back against the wall.',
    try: ['Compare New and Today in both themes. This idea works without any movement.', 'Press a cover and keep the pointer still for a moment.', 'Switch the shelf to Finished.'],
    verdict: 'Build first.', why: 'It takes the flatness away all the time, not only while something moves, and it is cheap. Lower corners become almost square, because a book with round corners floats.',
    today: 'Covers have round corners and a soft shadow, with a separate progress line below. A pressed cover shrinks a little.',
    reduce: 'The same picture. A pressed cover does not tilt.',
    values: ['Board 6 high: 13% of the text colour on the page colour (15% on Paper), with a 1 px lighter top edge.', 'Progress: the top 3 of the board in the accent colour. Finished books show their tick only.', 'Contact shadow 5 high under the cover, 62% black (50% warm brown on Paper).', 'Corners 3, 5, 1, 1. Press: back 7°, sideways up to 6°, spring .6 / 800.'],
    compose: 'LibraryGridCoverCard and the reading shelf: drawBehind for the board and a gradient for the contact shadow, no blur. Each cell draws its own piece out to the middle of the gap; the last cell of a short row draws on to the edge. The tilt goes into the press animation that is already there.',
    swift: 'A background on the grid cell and the shelf, and rotation3DEffect in the existing press style.',
    risk: 'Low. Nothing is animated while you scroll. With covers “As printed”, books of different heights must share a bottom edge. The sample covers are all one height, so I could not show that here.',
    size: 'Small on each app.'
  },
  light: {
    name: 'The book lights its page',
    line: 'A quiet light in the cover’s own colour',
    what: 'Book details and lists get a soft light behind the cover, in the cover’s own colour. It is much quieter than on the reading card, does not move, and fades out as you scroll down.',
    try: ['Close the book and open others from the shelf: green, red, grey.', 'Compare New and Today, in Graphite and in Paper.', 'Open Lists, then one list.'],
    verdict: 'Build first, if you agree to change one rule.', why: 'It makes each book’s page its own without a new colour in the palette. But Loop’s rules keep cover colour for Continue reading only, and this widens them to two more places. If you want the reading card to stay the only one, leave this out.',
    today: 'Details and lists are plain.',
    reduce: 'The same picture: it never moves.',
    values: ['A circle 3.1 times the cover’s height, centred on the cover, fading out over 520.', 'Graphite: 36% at its strongest, lightness kept between .42 and .62.', 'Paper: 64%, lightness kept between .84 and .92, and strong colours calmed.', 'Checked with all 36 covers: text keeps a contrast of at least 4.5, even at the strongest point.'],
    compose: 'One radial gradient behind the content of LoopDetailSheet and the list page. Its colour is the tone the reading card already takes from the cover.',
    swift: 'One RadialGradient behind the same two pages.',
    risk: 'Low. It is a still picture. Large soft gradients can show bands on some screens: look at it on the tablet in the dark.',
    size: 'Small on each app.'
  },
  journal: {
    name: 'Months are a deck of cards',
    line: 'Push a month away; bars grow once per visit',
    what: 'Newer months lie on top. Going back slides the current month away and shows the one below; going forward puts it back. When you open the Journal, its bars and curves grow in once.',
    try: ['Tap ‹ several times quickly. No tap waits for the one before.', 'Push the month sideways slowly, then let go early.', 'Go back two months, then forward while they still move.', 'Leave the Journal and come back: the bars grow again, once.', 'Turn “Figures roll” on and off.'],
    verdict: 'Build the deck and the growing bars first. Leave the rolling figures out.', why: 'The deck gives months an order you can feel, and swiping is easier than aiming at two small arrows. The rolling figures looked like an effect: for a moment they show a number that is not true.',
    today: 'Months change at once and there is no swipe. On the iPhone the light in the cards drifts; I left it alone.',
    reduce: 'Months cross-fade in 150 ms. Bars and figures are simply there.',
    values: ['Spring .9 / 300, about 300 ms, one spring for each month.', 'The month below starts at 94% with the 22% shade. The edge of the top one casts a shadow.', 'Let go past 28% of the width, or faster than 480 per second, and the month changes.', 'Bars: 260 ms each, 7 ms apart. Curves: 420 ms. Only blocks you can see.'],
    compose: 'A pager over the months gives the finger, the throw and quick taps for free; only the drawing of the page underneath is ours. JournalStatsContent is drawn twice while it moves. Growing: one progress value per block, read while drawing.',
    swift: 'A drag gesture over two month views, or a paging scroll view with a scroll transition. Stop the drifting light while the cards move.',
    risk: 'Medium. Two full months are on screen during the slide. Prepare the neighbour months before the gesture and measure.',
    size: 'Deck: medium on each app. Growing bars: small.'
  },
  fan: {
    name: 'A pile fans out; a finished book lands',
    line: 'Lists open from their covers; the last page ends on the shelf',
    what: 'Touch a list, and its pile moves to the top of the page while its books leave it one by one for their places. Back gathers them again. When you finish a book, it drops onto the Finished shelf and the others make room.',
    try: ['Open “Across the meridian”, then go back.', 'Tap back while the books are still flying.', '“Play it” also finishes a book and lets it land.'],
    verdict: 'Build later. The landing comes first, the fan after it.', why: 'The landing marks a moment worth marking, happens rarely, and is small once covers can fly. The fan is pretty and explains where the books come from, but it is a lot of movement for opening a page you open often.',
    today: 'A list page fades in. A finished book simply appears among the finished ones.',
    reduce: 'The list fades in. The finished book is on its shelf when you come back.',
    values: ['Fan: spring .88 / 210, about 340 ms. The books start at 30% of the way, each a little after the one before.', 'Each book turns from 5° to straight.', 'Landing: 44 high, spring .5 / 620, about 350 ms. It bounces off the board once and never goes through it.'],
    compose: 'Lists and the list page share one window, so SharedTransitionLayout can match each cover by its book. ListJackets is the pile. Only covers that are already loaded may fly. The landing is the end of the cover’s flight from idea 1.',
    swift: 'matchedGeometryEffect with the book’s id, in one namespace for both pages.',
    risk: 'Medium. Up to nine covers move at once, and covers from a server may still be missing.',
    size: 'Landing: small, after idea 1. Fan: medium.'
  },
  landed: {
    name: 'The card shows what you just read',
    line: 'My own idea: progress moves on when you come back',
    what: 'When you come back from a book, the reading card still shows where you started. Then its line, page and percentage move to where you are now.',
    try: ['Tap the reading card, turn two pages, go back.', 'Go back without turning a page: nothing moves.'],
    verdict: 'Build first.', why: 'It rewards reading with your own progress, in a place you look at anyway. It is the cheapest idea here, and it works without the flying cover.',
    today: 'The card shows the new numbers at once.',
    reduce: 'The new numbers are simply there.',
    values: ['Starts when the book lies in its place, or 160 ms after the reader fades.', 'Spring 1 / 130, about 580 ms, with no overshoot.', 'Only forward, and only once per return.'],
    compose: 'Keep the progress from the moment of opening, and animate one value on the reading card when the reader has gone.',
    swift: 'The same value with an animation, and a numeric text transition for the percentage.',
    risk: 'Low. A sync from another device must not start it: only the reader that was just closed may.',
    size: 'Small on each app.'
  },
  together: {
    name: 'All together',
    line: 'A normal evening with the ideas I would keep',
    what: 'The ideas I would build, on one path. Panels from their button start switched off and the figures do not roll. Switch single ideas on and off to feel what each one adds.',
    try: ['Walk the path below yourself, or play it.', 'Do it twice. The second time shows whether it gets in the way.', 'Switch to Today in the middle to see what is missing.'],
    verdict: 'It is not too much, with these limits.', why: 'Every movement answers a touch, there is one at a time, and nothing moves by itself. No tap waits: you can turn round in the middle of each of them. It would become too much with rolling figures, or with panels crossing the phone’s screen. If one thing has to go, take out the fan.'
  },
  ranking: {
    name: 'What I would build',
    line: 'Ranked, with size and risk',
    html: `<p>My order, best first. The number in brackets is the idea on the left. Early ones are cheap and visible all the time; the big one comes once the small ones have shown that the direction is right. Nothing here is decided yet.</p>
<h3>Build first</h3>
<table><tr><th>Idea</th><th>Size</th><th>Tablet risk</th><th>Why here</th></tr>
<tr><td><b>Books stand on a shelf</b> (4)</td><td>Small</td><td>Low</td><td>Takes the flatness away even when nothing moves.</td></tr>
<tr><td><b>The card shows what you just read</b> (8)</td><td>Small</td><td>Low</td><td>A small reward, every day.</td></tr>
<tr><td><b>The book lights its page</b> (5)</td><td>Small</td><td>Low</td><td>Only if you agree to use cover colour in two more places.</td></tr>
<tr><td><b>The Library slides over the card</b> (2)</td><td>Medium</td><td>Medium</td><td>The clearest answer to “sliding on each other”.</td></tr>
<tr><td><b>Months are a deck</b> (6), bars grow once</td><td>Medium</td><td>Medium</td><td>Swiping months is also easier to use.</td></tr>
<tr><td><b>The cover becomes the book</b> (1)</td><td>Tablet details medium, reader large</td><td>High for the reader</td><td>The strongest idea and the most work. Tablet details first, then the reader.</td></tr></table>
<h3>Build later</h3>
<table><tr><th>Idea</th><th>Size</th><th>Tablet risk</th><th>Why later</th></tr>
<tr><td><b>A finished book lands</b> (7)</td><td>Small, after idea 1</td><td>Low</td><td>Needs the flying cover.</td></tr>
<tr><td><b>Panels come out of their button</b> (3), tablet only</td><td>Medium</td><td>Medium</td><td>Nice, but nobody will miss it.</td></tr>
<tr><td><b>A list’s pile fans out</b> (7)</td><td>Medium</td><td>Medium</td><td>Pretty, but a lot of movement for a page you open often.</td></tr></table>
<h3>Leave out</h3>
<ul><li><b>Rolling figures</b> in the Journal: they show a wrong number for a moment.</li>
<li><b>Panels from their button on the phone</b>: the way to the bottom of the screen is too long.</li>
<li><b>The book that fades into the page</b>: cover and text lie over each other.</li>
<li><b>More drifting light</b>, for example in the Journal: it would move for attention. Not prototyped.</li></ul>
<h3>What you decide</h3>
<ol><li>Which of these get built, and whether the order is right.</li>
<li>Does a book open like a book, or fade into its page?</li>
<li>On the phone, may the source name hide while the card is folded?</li>
<li>May the cover’s colour also light details and lists?</li>
<li>May progress move from its own line onto the shelf, with nearly square lower corners?</li></ol>
<h3>What this page cannot show</h3>
<p>How smooth it is on your tablet with a real library, how soon a real EPUB page is ready, how the drags feel under a finger, and whether the light shows bands on that screen. Sizes: small is one or two files, medium is several files in one module, large crosses modules and needs rounds on the device.</p>`
  }
}
