# Yabai · Full Loop study

[Review the gallery](index.html) · [Compare secondary screens](compare.html) · [Open book details](Yabai.html?view=book) · [Visual checks](verification.html) · [Coverage CSV](coverage.csv)

A design proposal following the accepted [Loop 06](../loop-06/README.md). Open the gallery from disk, or copy **Yabai.html** alone to run the interactive app without a server. It embeds the fonts, cover catalog, notices and controls. Keep the whole folder for the review tools, references and captures. The only persisted data is the gallery’s optional local review checklist. Reloading a prototype restores its fixtures.

## Where to start

Choose a title in the gallery or the selector above the device. Follow the controls inside the device from there. A gallery link resets the data and platform to the selected example. The jump selector identifies the starting scenario for the session. Change size or theme without leaving a flow. Press Escape to step back. Pull down from a phone sheet’s header to close it. Android update examples force Android. Enter only fictitious credentials, with `demo` for the successful key preview.

| Review | Starting points | What to try |
| --- | --- | --- |
| 01 · Book and series | [Detail](Yabai.html?view=book) · [Related stack](Yabai.html?view=related) · [Series](Yabai.html?view=series&size=2) | Scroll past the action row. Follow a related title and step back. Apply a tag, add a book to a list, remove an imported item or continue reading. |
| 02 · Parallel | [Library](Yabai.html?view=library&size=2) · [Filters](Yabai.html?view=filters&size=2) · [Reading shelves](Yabai.html?view=shelf) | Change cover size in Sort and display. Hide the reading pane. Try a genre and a page interval, then save them as a smart list. Long-press a cover to enter selection or open the iOS menu. |
| 03 · Aurora | [Signal](Yabai.html?view=journal) · [Stacks](Yabai.html?view=stacks) · [December](Yabai.html?view=month&size=2) | Drag across the hourly bars or open Details. Pick December 7, open the book, change a half-star and write a review. Repeat a star to clear it. |
| 04 · Reading | [Reading settings](Yabai.html?view=text&size=2) · [Comic settings](Yabai.html?view=comicprefs) · [PDF](Yabai.html?view=pdf) | Change spacing, fit and colour. Close settings, then use the edges or arrow keys to turn. Tap the centre to toggle controls. Open [chapter five](Yabai.html?view=epub) to translate “ferryman” or follow note 12. Try the translation fallback. Double-click a fixed page to zoom. The checkmark previews completion. |
| 05 · Lists | [Browse](Yabai.html?view=lists) · [Smart rules](Yabai.html?view=smart&size=2) · [Ordered finish](Yabai.html?view=orderend) | Create a list, add titles, move one and discard the draft. Open an ordered list and finish a book. Compare the next title with a series finish. Try the incomplete CBL sample. |
| 06 · Sources and offline | [First launch](Yabai.html?view=start) · [Downloads](Yabai.html?view=downloads) · [Sync](Yabai.html?view=sync) | Choose a local file or use Fill example to connect to Kavita. Stop the active download, retry a failed one and clear history. Inspect the missing-book sync decision. |
| 07 · Settings | [Settings](Yabai.html?view=settings&size=2) · [Tag classification](Yabai.html?view=tag) · [Update](Yabai.html?view=update) | Compare themes, reorder sources, hide a filter, examine a failed cover preload and follow the simulated Android update. |

## Decisions

**Accepted.** Parallel’s fixed landscape reading pane and independently sized grid, vertically composed portrait layout, compact phone tabs, tablet rail and Aurora’s vivid period charts carry forward. Signal and Stacks remain alternatives. Continue reading remains the only cover-sampled ambient field. The catalog uses the supplied 36 upright jackets, including a simulated CBR variant of Night Ferry. The text and sequential panels inside the readers are original samples.

**Recommended for review.** Each recommendation is implemented in the study.

- Keep title, byline and series beside an upright jacket. Keep the reading action pinned at the bottom of the sheet. Use an end panel on tablets so the originating shelf stays visible. Back steps through related titles. Close leaves the detail stack. A source label scopes the controls.
- Use the same theme for the book page, reader controls and finish sheet. The cover carries the identity. Group manual status, file and membership actions under progress with small circular icons and explicit labels. Reserve confirmations for losing a local item, list or journal history. Offer Undo for reversible removal.
- A cover tap in the study opens details for inspection, following the accepted prototype. Tap the hero or a list title to read directly. Keep a distinct item menu on Android and long-press actions on iOS. This differs from native direct-open grid taps and needs a usability decision.
- Keep filters beside the results on tablets. Phone sheets have a pinned count and action. Values in one section combine with OR and sections combine with AND. Preserve a list’s own narrowing separately. The five sizing stops follow the 70 / 96 / 140 / 176 / 240 grid minima with the approved two-column Large phone treatment.
- A mosaic identifies a list. A number indicates user-defined order. Keep rule matches visible beside the editor on tablets. Separate invisible, read-only and unavailable entries. Keep a missing issue’s position in an imported reading order.
- Use a half-step rating and a private review in both Journal and Finished. Keep a visible shortcut to finish in the prototype for review. Native completion remains governed by reader progress. A journal entry shows recorded sessions. A separate planned reading log is outside the current routes.
- Keep account editing close to its server, device-wide translation in Settings, and book-specific reading choices within the reader. A series can override defaults. Use explicit retry, re-import or redownload wording according to the failure. No manual sync conflict resolver was evident in the inspected hosts. The missing-item branch offers Keep on this device.

## Secondary screens

[Compare 42 screens](compare.html) in Graphite. Switch between phone and landscape or open the running example. The first four groups compare 30 screens from the previous build in `pass-three/` with the current renders in `proofs/`. Filters & Lists retains the 12 earlier comparisons against `pass-two/`. First study switches to `previous/` on six phone screens, including [Themes](compare.html#themes).

### Recommendations for this pass

- **[Reading settings](compare.html#text)** keep the open chapter visible. Drag the scales for text size and line height or step them with the adjacent buttons. The tablet page reflows beside the panel. The page samples pair ink and paper. Turn styles apply to paged layouts. [Comics](compare.html#comicprefs) separate reading order and spreads from display options such as fit and page numbers.
- **[Downloads](compare.html#downloads)** give the active book the most space. The ring combines progress and stop. Failed and completed rows have their own Retry and Read actions. Clear history keeps files, has Undo and leaves active jobs running. The direct Queue example holds progress at 46% for inspection. Try [Retry on a waiting download](Yabai.html?view=waiting) or [replace a damaged file](Yabai.html?view=broken) to see a complete transfer.
- **[Source setup](compare.html#start)** introduces Grimmory, Kavita and local files with the same marks used in source order. The [server form](Yabai.html?view=connect) validates fields inline and offers a backup address. Fill example supplies fictitious credentials for this offline preview. Confirm the synced books by their jackets or choose an import by title and format.
- **[Account and sync](compare.html#account)** show the library beside its connection details. Saved cover counts and failed preloads live together. A [missing Journal item](Yabai.html?view=sync) remains a separate decision after retrying progress sync.
- **[Other screens](compare.html#quick)** use book jackets to identify a menu target, a recent search and a result category. Time and pages lead the [daily Journal](compare.html#day). The [hourly breakdown](compare.html#hours) uses the chart’s peak colour again on the matching interval. Translation, language management and Android release recovery retain their own actions and status.

### Earlier control decisions

- **List headers** put the next title in one row below the cover mosaic and description. On tablet the row fills the information column. Its two sides align with the controls underneath.
- **Smart lists** read as a sentence. Start with [Genre is Mystery](Yabai.html?view=smart), open the value, then find another genre. Selected values open first. Each option shows the size of that genre. The count by the jackets is the combined result after applying the limit. Add another rule to expose All and Any, or open [nested groups](Yabai.html?view=group).
- **Filtering** starts with reading status and genre. Each coloured line expresses the share of the current selection in that state, ignoring the status constraint itself. Genre jackets come from the matching set. [Fantasy](Yabai.html?view=refined) shows active criteria and [page range](Yabai.html?view=pages) uses a shared interval over a 50-page histogram. Drag the handles or enter exact values. The count uses individual page lengths.
- **Library tools** share a compact row. The filter count and current tablet sort order stay visible. The five cover sizes use the current book. Moving the active tablet marker to the edge of the [sidebar](compare.html#library) leaves source labels and destination icons unobstructed.
- **Theme samples** pair each palette’s accent with its own paper and one swatch. The active sample has an inset border and a check beside the name. The device appearance switch is separate.
- **Motion** follows a changed selection, with shorter taps and 215–245 ms transitions for switches and choices. Paused and reduced motion modes show the end state immediately. The reading cover and Aurora remain the only ambient animations.

## Component and motion guide

| Element | Behaviour |
| --- | --- |
| Canvas and type | Graphite opens first. Paper and High Contrast are first-class review modes. Use theme foreground and primary pairs. Manrope carries controls and numbers, Crimson Pro the selected title and synopsis. EPUB body uses its own palette and type settings. |
| Navigation | Five phone actions. A labelled tablet rail for sources, Lists, Journal and Settings. Tablet search opens over the source in place. Settings uses a persistent master list on tablet. A pushed view retains the previous scroll position where available. |
| Density | Wide shelves and cover grids for recognition. Divided rows for choices and time data. Use a segment when exactly one view is active. The primary action stays in reach outside long sheet content. Use explicit labels for icon actions. |
| Motion | Inherit the cover field and Aurora ribbons. Pause them behind other destinations. A new surface settles over 190 ms, progress fills over 450 ms, opening uses a 1.25 s moving mark. No looping effect on a reading page. Pause motion or system reduced motion keeps static colour, bar heights and feedback. |
| Recovery | Explain what is unavailable, identify the affected source or title, and keep the way out visible. File removal and clearing download history are separate actions. Failure scenes stay available as stable entry points. |

## Scope and evidence

[Source map and limits](SOURCES.md) describes the native routes checked and the fixture boundaries. [Visual checks](verification.html) links every tested combination and includes selected full-size captures. The CSV tracks the browser checks. A checked box in the gallery means the reviewer has looked at that item. It is independent of test status.

The study tests screen design and navigation with local data. No server, personal library, OS file picker, account, keychain, translation engine, system share, installer, native renderer or production code is accessed by the prototype. Some direct links hold transient states for inspection. Enter through their parent screen to see the simulated transition. The language and sort examples use a small fixture vocabulary. The ten reader positions condense a book, and the chapter text, PDF and comic content demonstrate layout rather than faithfully rendering a document. Fonts unavailable in the browser fall back locally. Slide and curl expose the preference and share a simplified turn transition. System prompts, gestures, safe areas, accessible focus and large type require device testing.

**Open decisions.** Keep both ratings treatments through review. Compare cover-tap inspection with native direct reading on a real phone. Decide whether hiding Continue reading should persist per size class. Confirm reader typography, selection menus, motion and materials on physical hardware before implementation.

## Rebuild and verify

Run from this directory. The offline app build uses Node’s standard library. The gallery reads `inventory.js` locally. The build reuses the sibling editable baseline and copies the iOS notices from the walkthrough worktree when present. A copy is included for rebuilds without the worktree.

```sh
node build.cjs
# Browser checks require Playwright and local Google Chrome.
node walk.cjs
PROOFS=/private/tmp/yabai-checks THEMES=072 node verify.cjs
node report.cjs /private/tmp/yabai-checks
node gallery-check.cjs
```

The check runner also accepts individual scene keys, for example `node verify.cjs book manual chrome`. The report script expects all three themes and sizes. It copies a representative selection into `proofs/`. No server or package install is required to open the result.
