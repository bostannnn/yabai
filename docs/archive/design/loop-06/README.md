# Yabai · Loop 06

**Design handoff · 13 December 2026**  
The owner chose to stop iterating at this version. Use it as the visual baseline for the rest of the app. It is an interactive HTML study. The native app is unchanged.

[Open the gallery](index.html) · [Library / Parallel](Parallel-06.html) · [Journal / Aurora](Aurora-06.html) · [15-second motion comparison](previews/Loop-06.mp4) · [Screen inventory and continuation brief](NEXT.md)

## Start here

1. Open both HTML files locally. They work offline. Everything above the simulated device is a prototype control. It does not belong inside the app.
2. In Parallel, change Large to Small. The left pane must stay exactly still. Tap the panel icon beside Search, switch the shelf and try filters and sorting. Repeat on Phone and Portrait. Try another current book and Missing cover.
3. Aurora opens on the phone in Year so both rating treatments have enough data. Try Signal and Stacks, then Overview, Month and the hourly bars. Compare Landscape and Portrait. Watch for 10 seconds without interacting. Toggle Pause motion.
4. Look at the [current app screenshots](reference/current-app/) for actual content and task flow, and inspect the owning code. Use [NEXT.md](NEXT.md) for what to design. Keep the approved baseline here intact and create the next study alongside this folder.

## What the owner chose

**Purpose.** An expressive, cozy personal reader that is very easy to use. Big type, bold color, distinctive details and ambient motion should make opening the app enjoyable. Books stay central. Preserve the existing tasks, entry points and reading logic. Each proposal should be a complete screen with a purpose and working interactions. The owner disliked generic Material-style chips and repeated rounded cards, oversized phone layouts on tablets and changes limited to a single hero card.

**Library.** The most recently read active book comes first. Tap to resume. Keep other active and finished books within reach, with See all if needed. Avoid duplicating the current book in its preview shelf. All titles retains browsing, density, filters and sorting. Discovery belongs in its existing flow. Keep covers upright. Use no decorative illustrations, generated artwork, mascots, tilted books or genre inference. Actual cover artwork and abstract motion are welcome.

**Color.** Start in Graphite dark mode and support light mode and other selected themes. Only the animated Continue reading background samples cover colors. Extend that same field behind the phone's top controls and clip it cleanly. Missing art uses the theme. Keep other chrome, navigation, controls and content in the selected theme. Aurora uses an intentional set of vivid chart colors, independent of the current book. Test each on light, dark and high contrast. Do not copy its saturated cards into every utility screen.

**Layouts.** The compact phone tab bar keeps Library, Lists, Journal, Settings and Search. On tablets, use the source and navigation rail, in-place search and docked tools. Avoid a phone tab bar or a separate Search destination there. Parallel landscape pins Continue reading and its independently scrollable shelf on the left. The right pane scrolls and resizes independently. Align headings and first covers. Lower rows can diverge. Never resize the reading pane to match changing grid rows. Portrait is vertically composed. The panel button and More menu hide or restore the reading area. The source, filter, sort and shelf choices stay available. Persistence across launches is a proposal.

**Density.** At the 1280 × 800 study size, Tiny through Huge show 9 / 7 / 5 / 4 / 3 columns beside the pane and 13 / 10 / 7 / 6 / 4 when hidden. These are examples. Use the actual adaptive sizing rules in LibraryGridConfiguration.kt. The 390-wide mock shows Medium and Large with two columns and different captions. The production selector can merge sizes with identical column counts. Preserve user settings when changing size class.

**Journal.** Keep Aurora's animated light, the segmented period switcher, interactive calendar, time, pages, finishes, books, ratings, reviews and deeper detail. Show hourly bars from 00:00 to 24:00 with units, a peak, exact values on tap or drag and a full list for accessibility. Avoid a confusing noon-to-noon curve. Ratings should be saturated and graphic with sharp geometry. Signal uses orange/yellow bars with half-star precision. Stacks uses cobalt/lime and actual jackets by rating. A single rating gives the book prominent space. The owner accepted this round without picking a final winner between Signal and Stacks. Preserve both. The tablet pairs related information across the width, with ratings beside the calendar.

## How to extend the design

| Scope | Rule |
| --- | --- |
| App navigation | Compact icons on phone, labeled rail on tablet. Support accessible names, clear selected states and larger text. |
| Source or screen action | Circular toolbar controls over a busy field. Name the source in words. Keep plain icons on quiet surfaces. |
| One book | Local menu beside the book. Separate its scope from the screen's More menu. |
| One region | Segmented control for mutually exclusive peer views, e.g. In progress / Finished or Month / Year. |
| A collection | Plain Filter and Sort icons near its heading. Show applied state and let people remove filters. Preserve a clear route back to the full collection. |
| Browsing and editing | Large, cover-led shelves for recognition. Use readable rows for ordered items, form choices, dates, status and durations. One clear primary commit action in a sheet. |
| Type and shape | Manrope for UI and strong numerals, Crimson Pro for selected editorial titles. Use a hierarchy of scale and weight. Keep the reader's own text, fonts and preferences. Use color, spacing and alignment before adding a container. |
| Motion | Give a visible screen one leading motion and quiet secondary details. Keep labels and data stable. Use local, reversible feedback, pause hidden work and provide a still reduced-motion composition. Preserve stillness while reading. |
| Platform checks | Check both narrow and wide layouts, safe areas, localization, larger text, keyboard, touch and contrast. Aim for platform-appropriate hit areas. Validate on native devices before declaring parity. |

**Open design work.** Exact cross-theme tokens, native materials, reader chrome, secondary surfaces and corner cases can be resolved through the next screens. These are not blockers. The owner likes the warmth of Waterllama and the individuality of Timepage, Guitar Wiz, Structured and The Outsiders. Use these as taste references. The 06 studies take priority over old concept names, the existing Shelf direction and archived briefs. Retain the actual product requirements you find in code.

## Files and verification

- [Editable source](source/) includes the single shared layout, CSS, JS, icon helpers, theme data, sample catalog, 36 project fixture covers, fonts and licenses. No package install is required. Run `node source/build.cjs` from this folder to create both standalone files in `rebuilt/`. An optional first argument specifies an output directory. Both outputs were checked byte for byte against the accepted originals.
- [app.js](source/app.js) contains earlier experimental helpers too. Follow the active functions `init`, `shell`, `go`, `size`, `setGeometry`, `density`, `toggle6`, `catalog`, `renderJournal`, `hourPanel`, `ratingPanel` and `starlight`. Later CSS rules override exploratory styles. The control panel outside the device is defined in [layout.html](source/layout.html).
- [checks.js](source/checks.js) is a browser test helper. On a freshly opened Parallel-06 at desktop size, evaluate it in the page and run `await qa6()`. Expect an empty err array. It changes synthetic state and disables motion during measurement. Reload afterward. This is browser validation only.
- [Six stills and video](previews/) show Large, Small, focused browsing, December activity and both Year ratings layouts. The 15-second clip uses staged interactions.
- [31 original screenshots](reference/current-app/) were copied from the local trusting-roentgen-80cb02 worktree. They show iOS phone and Android tablet, mainly in light mode. An archive of earlier chat outputs is in `archive/earlier-rounds.tar.xz`. These two local-only directories are gitignored. Copy the whole folder to retain them on another machine.
- The two prototypes share a synthetic 2026 dataset. Changes last only until reload. Connections, downloads, several destinations and the reader are stubs or partial examples. The native code defines real behavior. Do not infer missing features from the mock.
