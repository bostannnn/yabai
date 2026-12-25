# Shared look: visual and UX review

25 December 2026. Review of the uncommitted redesign in `charming-tesla-8f7002`, before the Journal rework.

- **Android:** `app-debug.apk` on my own emulator, a 2560 x 1600 tablet (1280 x 800 dp, Android 13). Landscape first, then portrait.
- **iPhone:** the review build on the iPhone 17 simulator.
- **Screenshots:** `output/captures/review-shared-look/` (ignored by git). File names below are relative to that folder.
- Every finding was seen on screen unless it says "code only". Causes marked "code" come from reading the source and were not tested by changing it.

## 1. Verdict

**Good to build on. Fix the four must-fix items before the next screens.**

The shared look works. Type, icons, rows, panels and themes now read as one product. Library, the reading card, book details and the reading settings have their own character, and nobody would call those screens generic.

It is not finished everywhere. The right side of tablet Settings, dialogs, empty states, the iPhone sign-in form and the list pages still look like a template. An older blue-grey accent also shows up next to the new violet one. As for "too flat": covers and the reading card have depth, while the pages around them are still flat. That is what the motion step should address.

The four must-fix items are behaviour problems, not looks. At least one of them (the overlapping toolbars) comes from code this step did not touch.

## State of the findings

25 December 2026, after the owner asked for the fixes. "Seen" means looked at in the running app on an emulator or simulator, not on a real device.

| Finding | Android | iPhone |
|---|---|---|
| 1 · ✓ finishes the book | Fixed. ✓ shows only on the book's last page. Earlier, a book is marked finished from its details. Seen. | Fixed the same way. No ✓ in the middle of a book: seen. The last page was not looked at. |
| 2 · Search scope | Fixed. Search looks in the whole source. "Show all" opens All books with the filters set aside until the search is cleared. Seen. | Fixed the same way. Seen. |
| 3 · Two toolbars | Fixed, with a test that switches source. Seen. | Does not apply |
| 4 · Books picked for a list | Fixed. The picks and the count survive a change of source, and the bar has Search. Seen. | Fixed. Search picks books in place and marks them. Seen with one source; the change of source is covered by tests only. |
| 5 · ⋯ over titles | Fixed. ⋯ and the rating are in the caption, and the small shelf has no ⋯. Seen. | Did not have it |
| 6 · Blue-grey accent | Fixed in the theme, so every bar, tile, dialog and underline follows. Seen in Graphite. | Fixed in the theme. Seen in Paper and Graphite. |
| 7 · Settings pages | Fixed. Page titles, a divider, one left edge, plain words for an unreachable server with the raw error behind Details. Seen. | Fixed. The sign-in form, the plain message and Details were seen with a dead address. |
| 8 · Comic bars in Paper | Fixed here too: the bars turned tan on Android as well. All three readers now share Loop's reader glass. Seen. | Fixed, status bar and page strip included. Seen. |
| 9 · Search panel moves | Fixed. Seen. | Does not apply |
| 10 · Floating panels | Fixed. A panel opens under its bar, on its button's side. Seen. | Does not apply |
| 11 · Offline library | Fixed. Books that can't be opened fade to 60%, downloaded ones keep their colour. Seen. | Fixed, 60% as on Android. Needs a server, so covered by tests only. |
| 12 · Selecting moves the book | Fixed on the landscape tablet: the toolbar changes in place. Seen. | Does not apply |
| 13 · Two menus in portrait | Fixed. The dock is the only menu. Seen. | Does not apply |
| 14 · A–Z strip | Fixed. It shows once the titles do, and stands in the gutter from 600 dp. Seen. | Did not have it |
| 15 · Larger text | Seen at font scale 1.3 | Fixed. The reading card, Lists, list captions and check rows grow. Library, Lists and Settings seen at the first accessibility size. |
| 16 · Two title faces | Fixed. A title is in the book serif everywhere. Seen. | Fixed. Seen. |
| 17 · Chapter said twice | Fixed, with a test. Seen. | Fixed with the same rule. Seen. |
| 18 · Private addresses | Fixed. The fields are empty with an example. Saved connections do not depend on the old defaults. Seen. | Fixed. Seen. |
| 19 · Follow device | Fixed. Seen. | Fixed. Both themes say "by day" or "by night". Seen. |
| 20 · Sort direction | Fixed. A second tap reverses, and the panel stays open. Seen. | Fixed. Seen. |
| 21 · New list | Fixed. One invitation, one button, cover outlines; buttons are at most 360 dp wide. Seen. | Fixed. Seen. |
| 22 · Filters | Fixed. Names instead of codes; values and sections keep their place and dim, and a pick no longer reorders them. Seen before that last change. | Fixed. Seen. |
| 23 · iPhone mismatches | Two fields side by side share an underline | Fixed: search ground, one field style, readable disabled button, clear comic tabs, stronger dock selection. Seen. |
| 24 · Tablet mismatches | Fixed: the shelf switch, the rail with the keyboard, the card's colour. Not ours: Android 13 repaints the launch screen's status icons late, although the launch theme asks for dark ones. | Does not apply |
| 25 · Journal | Rebuilt in the session that owns the Journal, see [STATUS](../STATUS.md#journal) | The same session |

**Found while fixing, and fixed on Android.** On a phone the Library bar squeezed ⋯ to a sliver beside "Offline"; now the buttons keep their size and the word gives way. Downloads' button sat on the panel's edge. Text buttons under a column of text start on the text's edge.

**Found while fixing, and fixed on the iPhone.** After a filter changed, the Library parked the results' heading and chips behind the top bar; they now rest under it. Selecting or adding books from there opened further down the grid; it now opens at the top. Three sliders blocked vertical scrolling. The page range panel hid its last row under the button. "Show 12 books" wrapped beside "Save as list".

**Left open.** On a two-page spread the EPUB page line counts from the left page, so "1–2 / 2" still says "1 left". A test asserts it, so it is the owner's choice. The five ideas for beauty and depth in section 4 belong to step 4 of the finishing plan.

## 2. Findings

### Must fix

**1. One tap on ✓ in the reader finishes the book.** Android and iPhone, EPUB reader.
- **Experience:** the ✓ at the right end of the bottom bar has no visible label. One tap at 40% marks the book finished, moves it to Finished and removes it from Continue reading. Closing the card does not undo it. On the tablet, In progress went from 8 to 7 and Finished from 12 to 13. The iPhone did the same at 25%.
- **Screenshots:** `c08-epub-finish.jpg`, `c10-library-after-finish.jpg`, `i14-epub-tick.jpg`, `i17-library-after.jpg`
- **Fix:** take ✓ out of the bar until the last page. "Mark finished" already exists in book details. If it stays, ask first ("Finish at 40%?") and put Undo on the finished card, restoring the old position.
- **Scope:** EPUB reader, both apps. `EpubDock.kt:57`, `finishBook` in `EpubReaderEntry.kt:423`; `EpubReaderChrome+Views.swift:34`, `EpubReaderScreenEffects.swift:90`.

**2. Search says "No matches" for books you own.** Android and iPhone, Library search.
- **Experience:** with a filter on, search only looks inside the filtered books and does not say so. With Fantasy on, "salt" finds nothing while *The Salt Orchard* is visible on the shelf beside it. With CBZ on, the iPhone cannot find *Harbour Lights*. The advice ("Try part of a title") points the wrong way, and "Show all 3 in All books" is not all books. "Recently read" is filtered too.
- **Screenshots:** `b14-search-results.jpg`, `b22-search-keyboard.jpg`, `i39-search-filtered.jpg`
- **Fix:** search the whole source. If the filter should count, show its chip under the field and offer "Search all books" when nothing matches.
- **Scope:** Library search, both apps. Android passes `uiState.visibleItems` as the results in `LibrarySearchPanelHost.kt` (code).

**3. Two toolbars overlap after switching source.** Android tablet, landscape.
- **Experience:** tap Local, then Grimmory. A second bar with a Search field draws over Filter, Sort and the "Continue reading" heading. It stays until you visit another page. It happens on empty and full libraries.
- **Screenshots:** `f01-toolbar-overlap-grimmory.jpg`, `f02-toolbar-overlap-local.jpg`
- **Fix:** probable cause (code): both pages share one `tools` object during the change. The outgoing page's `onDispose` sees `header.joined === tools` and clears it after the incoming page has set it (`TabletLibraryTools.kt:82-85`). Give each page its own token, or count owners. Add a test that switches source.
- **Scope:** Library on wide tablets. The file is unchanged in this diff, so the bug is older than this step.

**4. Books picked for a list disappear when you change source.** Android tablet.
- **Experience:** choose "Add books", pick two in Grimmory, tap Local. The bar vanishes, nothing is said, and the list is still empty. The next tap opens a book instead of picking it. The form promises "Books from every source, in your order". This mode also has no search, which will hurt in a large library.
- **Screenshots:** `e08-two-picked.jpg`, `e09-after-source-switch.jpg`, `e10-list-after.jpg`, `e11-adding-no-search.jpg`
- **Fix:** keep the mode and the picks across sources, with one running count. At the least, save the picks or ask before leaving. Add the search button.
- **Scope:** lists and Library. The mode is tied to one source in `UnifiedReaderScaffold.kt:176`. Not tested on iPhone.

### Should fix

**5. ⋯ covers the titles on covers.** Android tablet, Library and shelves.
- **Experience:** the dark circle hides the end of most cover titles and the rating badge hides the start ("he Lanter"). On the small shelf the 48 dp button takes a large part of an 81 dp cover, so it is easy to hit by mistake. It only opens book details.
- **Screenshots:** `b02-library-graphite.jpg`, `a03-library-paper.jpg`, `k04-cover-menu.jpg`
- **Fix:** the mockup has the same weakness, so improve on it. Move ⋯ to the caption line beside the title, drop it from the small shelf, and move the rating to the caption or the bottom edge. The iPhone Library has no ⋯ on covers and looks better for it.
- **Scope:** shared cover component, and Loop.

**6. The old blue-grey accent is still in use.** Mostly Android.
- **Experience:** violet and orange are the Graphite accents, but these are still blue-grey: the "Adding to" and "1 selected" bars with a pale blue Done, the selected drawer row, the "New smart list" dialog, the finished card, the underline on the Lists tabs, and the dot and "Aa" on the Graphite theme tile, which preview a colour the app no longer uses.
- **Screenshots:** `e11-adding-no-search.jpg`, `k05-select.jpg`, `h02-portrait-drawer.jpg`, `k02-smart-editor.jpg`, `g02-lists-graphite.jpg`
- **Fix:** point these at Loop's accent wash and panel surface. `surfaceSelected = primaryContainer` in `UnifiedReaderTheme.kt:595` feeds the bars (code). Draw theme tiles from the real accent. The Lists underline and theme tile apply to iPhone too.
- **Scope:** shared theme and kit. The best value for the effort in this list.

**7. Settings pages on the tablet look unfinished.** Android tablet, landscape.
- **Experience:** the right side has no title, about 90 dp of empty space at the top and no divider. On the ground, the different insets now show: text starts at several left edges on Translation, Tags and Version, and hairlines start at different points. Grimmory shows "Failed to connect to localhost/127.0.0.1:8820" in red, and "Retry now" is green, a colour used nowhere else on the page.
- **Screenshots:** `a07-set-grimmory.jpg`, `a13-set-translation.jpg`, `a11-set-tags.jpg`, `a09-set-sync.jpg`
- **Fix:** add the page title and divider as in Loop, align the title with "Settings", and use one left edge for text and one for hairlines. Say "Can't reach Grimmory. Showing what's on this device." and keep the raw error behind Details. Use the accent for Retry.
- **Scope:** row insets in the kit; title and errors in Settings.

**8. Comic controls look wrong in Paper on the iPhone.**
- **Experience:** the bars turn a muddy orange-tan (#ddb68e) over the dark page background. The clock is black on near-black, 1.2:1, so it cannot be read.
- **Screenshot:** `i40-paper-comic-controls.jpg`
- **Fix:** use the dark reader material for comics in every theme, as the background is always dark, and light status bar text. Probable cause: translucent Paper glass over near-black.
- **Scope:** iPhone comic reader.

**9. The search panel moves while you type.** Android tablet.
- **Experience:** it opens on the right, then jumps towards the middle at the first letters. A second search field with the same text shows behind it. When nothing matches there are two messages and two "Clear search" buttons.
- **Screenshots:** `b13-search-empty.jpg`, `b14-search-results.jpg`, `b23-search-back1.jpg`
- **Fix:** keep the panel where it opened and leave the page behind unchanged until "Show all". Also stop highlighting the first result, which looks already selected on a touch screen.
- **Scope:** Library search on tablets. The panel follows the field's position (`controller.anchor`), and the field moves when results replace the page (code).

**10. Pop-up panels float away from their buttons.** Android tablet.
- **Experience:** Downloads, Library options and New open halfway down the right edge, far from the button at the top. Each has a different top edge.
- **Screenshots:** `b12-downloads.jpg`, `b11-options.jpg`, `e01-new-list.jpg`
- **Fix:** open short panels just under their button, aligned right. Keep tall ones (Sort, book details) as full-height side panels, as Loop draws Sort. The kit has a `TopEnd` placement; `End` centres vertically (`AppFloatingPanel.kt:61`).
- **Scope:** shared kit. The motion step needs this first.

**11. Offline, the library does not show what you can open.** Android tablet.
- **Experience:** every cover looks the same, but only one book was on the device. The rest open "Server unavailable". Tapping "Offline · Retry" showed no change at all.
- **Screenshots:** `l02-retry-after.jpg`, `c11-second-epub.jpg`
- **Fix:** mark books on the device with Loop's small ↓ and fade the others slightly while offline, or offer an "On this device" filter. Let Retry show "Checking…" for at least half a second and then the result.
- **Scope:** Library.

**12. Selecting a book moves it.** Android tablet.
- **Experience:** a long press hides the left side and changes the grid from 4 to 6 columns, so the book you pressed is no longer under your finger.
- **Screenshot:** `k05-select.jpg`
- **Fix:** keep the layout and columns in selection mode and dim the left side.
- **Scope:** Library on tablets.

**13. Portrait has two menus with different icons.** Android tablet, portrait.
- **Experience:** ☰ opens a drawer with Lists, Journal and Settings, which the dock already has. Lists and Journal have one icon in the drawer and another in the dock, both visible at once.
- **Screenshots:** `h01-portrait-settings.jpg`, `h02-portrait-drawer.jpg`
- **Fix:** remove ☰ where the dock shows; the source name in Library already chooses the source. Use one icon each for Lists and Journal everywhere. I would keep the rail's book for Journal, because the clock reads as history.
- **Scope:** shared navigation, both apps for the icons.

**14. The A–Z strip covers the reading card.** Android tablet, portrait.
- **Experience:** the strip runs from the top of the page over the edge of the card and the shelf, although it only applies to All titles.
- **Screenshot:** `h03-portrait-library.jpg`
- **Fix:** show it once All titles reaches the top, or start it at that heading.
- **Scope:** Library.

**15. Larger text breaks the reading card and skips the lists.** iPhone, accessibility-medium.
- **Experience:** "Signal Flags" runs into "Page 12 of 40". On Lists, the tabs grow but the section heading, list names, counts and search text do not, so the heading ends up smaller than the tabs.
- **Screenshots:** `i26-large-library.jpg`, `i28-large-lists.jpg`
- **Fix:** let the card grow and keep the 12-unit gap at every size. Use scaling text styles for list captions and headings.
- **Scope:** reading card and shared list tiles.

**16. The same book has two title faces on one page.** iPhone Library; Android search against its grid.
- **Experience:** "Harbour Lights" is serif on the shelf and sans in the grid below it. In search, the comic is sans between two serif books. The rule (books serif, comics sans) reads as a mistake when they sit together. On Android the bold serif is also so tight that letters touch.
- **Screenshots:** `i02-library-scrolled.jpg`, `i32-search.jpg`, `b14-search-results.jpg`
- **Fix:** use serif for all titles under covers and in rows, sans for the app's own words. On Android do not carry Manrope's tight spacing into the serif (`AppBookType.kt`, `letterSpacing = style.letterSpacing`); the iPhone already avoids this.
- **Scope:** shared type.

**17. The reader's top bar repeats the chapter.** Android EPUB.
- **Experience:** "Chapter 5 · Chapter 5 · What the Ferrymen Said".
- **Screenshot:** `c02-epub-chrome.jpg`
- **Fix:** leave out the number when the title already starts with it. `epubReaderSubtitle` in `EpubReaderChrome.kt:102` only removes exact duplicates.
- **Scope:** EPUB reader. A small fix that shows on every page.

**18. The sign-in form is prefilled with someone's private addresses.** Android and iPhone.
- **Experience:** a fresh install shows two private server addresses under Kavita. A new user has to delete them, and anyone with the app can read them. The defaults for Grimmory are there too (code only).
- **Screenshots:** `a08-set-kavita.jpg`, `i38-account.jpg`
- **Fix:** empty fields with an example as placeholder. Keep personal defaults out of the source. Check that the owner's saved connections do not depend on them.
- **Scope:** `core/model/.../SourceProfiles.kt:50-53` and `CoreModel/SourceProfiles.swift`.

**19. "Follow device" does not say what it does.** Android and iPhone, Theme.
- **Experience:** with it on, no theme is marked and the Settings row says "System". Nothing says it means Paper by day and Graphite by night.
- **Screenshots:** `a05-settings-paper.jpg`, `i21-theme.jpg`
- **Fix:** add a line under the switch, "Paper by day, Graphite by night", mark both tiles, and call the row "Follow device".
- **Scope:** Theme page, both apps.

**20. Sort has no direction.** Android and iPhone.
- **Experience:** "Author ✓" does not say A–Z or Z–A. On the tablet, choosing it again closed the panel and changed nothing. I did not try that on the iPhone, which shows no direction either.
- **Screenshots:** `b09-sort-again.jpg`, `i04-sort.jpg`
- **Fix:** show the order beside the choice ("A–Z", "Newest first") and reverse it on a second tap.
- **Scope:** Sort, both apps.

**21. A new list looks broken instead of inviting.** Android tablet, and less so on iPhone.
- **Experience:** "No books yet" and "Add books" each appear twice, the main button is 1,096 dp wide, and "Keep the next 3 downloaded" is offered for an empty list. This is the most generic page in the app.
- **Screenshots:** `e03-list-created.jpg`, `i43-list-created.jpg`
- **Fix:** one message and one button, at most 360 dp wide, beside an empty pile drawn as cover outlines. Show Edit, Order and the download switch once there is a book. Limit full-width buttons to 360 dp on tablets in the kit; Edit list and Save list have the same problem.
- **Scope:** list page, plus the button width in the kit.

### Nice to have

**22. Filters use codes and rearrange themselves.** Android tablet. Language lists "en" and "ru" while book details says "English". Choosing Fantasy removes Language and Format, so the page jumps under your finger. Use names, and keep the sections in place with the unavailable choices dimmed. `b03-filters.jpg`, `b06-filter-genre.jpg`. Scope: Filters.

**23. Small mismatches on the iPhone.** Search has a darker ground than other pages in Paper (#f7ebde against #fff8f0, `LibrarySearchPanel+Views.swift:42`). The server form uses outlined boxes while New list uses clean underlines. The disabled Connect label is 1.3:1. Comic settings show a flat box behind the tabs. In Paper, the selected dock tab is fainter (4.3:1) than the others. `i32-search.jpg`, `i38-account.jpg`, `i10b-comic-tabs-box.jpg`, `i30-paper-library.jpg`. Scope: mostly kit.

**24. Small mismatches on the tablet.** At font scale 1.3 the In progress and Finished switch splits onto two lines. At normal size its selected pill sits well inside the edge of its track. The keyboard squeezes the rail and hides labels. The reading card for *The Salt Orchard* was bright pink at first and green later, so a wrong colour can show before the cover's colour is ready. Paper's launch screen has white status icons on cream. `j01-large-library.jpg`, `b02-library-graphite.jpg`, `e02-list-form.jpg`, `c10-library-after-finish.jpg`, `e05-after-switch.jpg`. Scope: Library, rail and launch.

**25. Journal, for the rework in progress.** In Paper the light on Reading time is a grey smear that looks like dirt; use a warm tint or none. On the tablet the top has the same empty space as Settings, and Pages per day squeezes its bars to the left. In Graphite and Terminal 95 the Journal already looks special. `a04-journal-paper.jpg`, `i31-paper-journal.jpg`, `g01-journal-graphite.jpg`, `i25-t95-journal.jpg`. Scope: Journal.

## 3. Leave alone

- **The reading card.** Large title, colour from the cover, clear progress. The strongest thing in the app.
- **Book details** on both apps: cover, serif title, three actions and one main button that stays in reach.
- **Reading settings and Contents.** Changing text size is quick and the page updates behind the panel.
- **The comic page strip and page picker.**
- **The new line icons, text weights and selected row.** Consistent and calm in every theme I opened.
- **Themes.** Terminal 95 and Crimson Court have real character. High Contrast is properly plain.
- **Filters on the tablet**, beside the results, with small covers for genres.
- **"Server unavailable"** in the reader: says what happened, what to try and how to leave.
- **Reopening the last book** on launch.

## 4. Five changes for beauty and depth

All need a speed check on the real tablet and a Reduce Motion version. None needs blur behind sheets.

1. **The cover becomes the book.** Opening from the card or grid lifts the cover, grows it into the page and returns it to the same place on Back. It replaces the black "Opening…" screen and gives the app its signature.
2. **Let covers stand on something.** Remove ⋯ from the art, add a contact shadow and a thin shelf edge under each row, and tilt a cover slightly when pressed. This does the most against "flat" and works without animation.
3. **Carry the book's light further.** Use the reading card's colours, much quieter, at the top of book details and list pages. The cover would then light the page instead of sitting on a black one.
4. **Panels come out of their button** and go back into it, while the page behind steps back slightly. Needs finding 10 first.
5. **Lists fan open and Journal bars grow in.** Opening a list spreads its pile into the grid. Bars rise once per visit, in under half a second.

## 5. Not checked

- Real devices, speed, animation quality and page turns. I judged still screenshots from a debug build.
- TalkBack, VoiceOver, Increase Contrast and Reduce Motion. I measured contrast in a few places only.
- Anything that needs a server: sync, downloads in progress, sign-in, Kavita and slow loading. The test server was off.
- Android phones, and the iPhone in landscape.
- Android with larger text beyond Library, Settings and Lists. iPhone with larger text in readers and sheets.
- Themes other than Paper, Graphite, OLED, High Contrast, Terminal 95 and Crimson Court (one page).
- iPhone: most pages inside Settings, adding books to a list, editing a list, and Kavita or Grimmory libraries.
- The smart-rule editor beyond its first page, saving list edits, deleting, importing a reading order, and Android PDF.
- Test data limits: few real covers on the iPhone, and its Stalled list counted about 50 books while Library showed 3. That is probably the sample data, but worth a look.
