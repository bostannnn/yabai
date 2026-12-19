// Label, live specimen, intent, usage in scenes and implementation files.
const components=[
 ['Actions','actionsKit','Give one action the filled pill. Pair its verb with a direction or completion mark. Reserve confirmation for losing data.','book quick manual remove downloads','shell.js · primary, act, menuLink'],
 ['Single and multiple choice','choicesKit','Use an underline to switch views, diagrams for layout, a check for membership and a switch for a persistent setting. Try changing each independently.','filters facet smart membership comicprefs','controls.js · settingControl / shell.js · check, toggle, seg'],
 ['Fields and search','inputsKit','Keep labels outside values. Type a title, then select matching books. Field errors belong beside the input that can fix them.','create edit search connect badkey','shell.js · field, area'],
 ['Icons','iconsKit','Inspect the actual vector paths at 24 units. Use labels for unfamiliar actions and accessible names for icon-only buttons.','quick bulk options settings','base/helpers.js · I / controls.js · icons'],
 ['Book identity','book','Use an upright jacket and a serif title. Let the title wrap. Keep a strong action pinned within reach.','long missing comic series related','book.js · views.detail'],
 ['Chapters and rows','chapters','Align chapter numbers, label and active book mark. Make the whole row actionable.','fonts files hours shelfSort','reader.js · views.chapters'],
 ['Range selection','pages','Keep exact inputs, histogram and selected range together. Move either thumb and inspect the resulting count.','filters refined applied none','library.js · range values'],
 ['Scale and ordering','sort','Use one jacket to demonstrate all five scales. A change must leave the panel open for comparison.','small alpha rows shelfSort','controls.js · densityScale'],
 ['Reading controls','text','Adjust size on the open passage. Use steps for precision, dragging for exploration and Done to return.','spacing paper layout comicprefs','reader.js · typeSlider, diagramChoices'],
 ['Transfer progress','downloads','Keep bytes, percentage and stop in one row. Give retry and read their own book-specific actions.','waiting stopping canceled downloaded clear','settings.js · queueRow'],
 ['Sources','start','Repeat the source symbol from the first choice through account and order. Keep optional backup details collapsed.','switcher order account connect files','secondary.js · sourceMark'],
 ['Rating and review','review','Offer half steps, a numeric summary and a second tap to clear. Separate the private note from public metadata.','unrated ratings end history','journal.js · starsY, reviewBox'],
 ['Selection on covers','select','Keep jacket edges intact. Show a mark and a count with actions near the grid. Try selecting by keyboard.','listpick bulk several add','shell.js · grid'],
 ['Navigation','library','Four labelled tabs share a glass capsule beside Search. Scroll down in Library to hide both, up to reveal them. Tablet navigation stays fixed.','options switcher lists journal settings','start.js · mountPhoneDock / shell.js · rebuildRail'],
 ['Theme samples','themes','Show each palette on its own surface. The label and check identify a fixed selection. System follows device appearance.','paper settings defaults','controls.js · themeOption']
]
const patterns=[
 ['Inspect and resume','book','Read the jacket, then the metadata. Open a related title and return one level. Keep the original reading position when closing.','about related membership quick unread complete missing'],
 ['Narrow a library','filters','Show the count where the user commits. Combine values inside one facet with OR and separate facets with AND. Preserve the selection during search.','facet pages refined applied none saved'],
 ['Build a reading order','manual','Anchor the next title below the mosaic. Number only manual order. Keep rules readable as a sentence until editing.','create edit listpick smart group rule partial'],
 ['Explore a period','journal','Start with the year. Keep colour and period stable through time, title and session detail. Signal and Stacks remain alternatives.','stacks month hours day review quiet'],
 ['Read and translate','text','Keep the passage legible while adjusting it. Return to the same locator after translation, a note or an interruption.','paper layout chapters translate fallback endnote end'],
 ['Connect and recover','start','Show each source by name. Preserve the fields after a failure, distinguish sync from sign-in and verify the resulting shelf.','connect failed syncfailed connected files invalid'],
 ['Read offline','downloads','Separate transfer history from stored files. Try an interrupted download, retry, read and clear the history.','waiting broken downloaded clear offline sync'],
 ['Respond to failures','lost','Name the affected title and explain the next action. Re-import a moved file, download damaged data again or renew the session.','broken signedout locked timeout coverfail checksum']
]
