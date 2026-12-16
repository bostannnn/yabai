# Continue the Yabai redesign

The owner wants every screen designed in the Loop 06 direction. This is a personal project. Do not use Stefania or work services. Use the current repo, the adjacent baseline and the provided local references. Work on visual design and runnable prototypes. Leave production code, existing design docs and the approved 06 folder unchanged.

## Recommended sequence

1. Read [the baseline](README.md), inspect the [visual comparison](index.html) and run the two studies. Review representative current screenshots. Check navigation and actual code on both platforms. Start a coverage checklist and add any routes, sheets or branches missing from this seed list.
2. Create the next study in a sibling folder under docs/design. Design complete, connected flows one screen at a time. Start with book details and item actions. This tests how Loop carries over to a dense, book-centered screen. Continue through the inventory without waiting for individual sign-off unless an actual blocker needs input. Keep work reviewable in small groups.
3. Give each screen a clear purpose, primary action, path back, phone and tablet compositions, appropriate motion and realistic states. Prototype interactions with the shared fixtures. Show the whole screen, including lower content. Check in both light and dark. Keep recurring decisions in a living component and motion guide, separating proposals from approved choices.
4. Deliver an offline gallery with working navigation, a coverage matrix linking to each design, visual evidence and a short list of unresolved questions. Check each page at representative phone, tablet portrait and landscape sizes. Include loading, empty, long text, offline, failure and recovery states where relevant. Report unverified or platform-specific cases honestly.

## Coverage to reconcile with the actual app

| Area | Inspect and cover |
| --- | --- |
| Shell and startup | First launch, source picker, connection, local files and import, connected and disconnected states, navigation, source switching, ordering and adding sources. |
| Library | Preserve Parallel. Fill in shelf See all, search and results, sort, display, filter overview and individual facets, applied filters, tags and pages. Include no books, missing cover, no active book, single active book, loading and no results. |
| Book and series | Detail header, description, series hierarchy, metadata and tags, list membership, actions, status changes, downloads, destructive confirmations and error recovery. Check what differs for comics and files. |
| Lists | Browse, open and manage lists, manual and smart creation, editing and rules, add to list, reordering, server shelves and visibility settings where supported. |
| Journal | Preserve Aurora. Complete date, month, hour, page and book drill-downs, finished collections, rating and review editing, unrated, mixed formats, sparse and empty periods. Keep proposed features separate from what exists. |
| Reader | Opening, reading, chrome, progress and seeking, chapters, page picker, selection, footnotes, translation and finish actions. Inspect EPUB, PDF, CBZ and CBR flows, paged and continuous modes, zoom, reading direction and actual preferences for each. |
| Offline and sync | Download queue and item states, cancellation, retry, removal, offline availability, progress sync, failure and any existing conflict handling. |
| Settings and supporting views | Hub, theme selection, source-specific setup, accounts, filter chips and tags, source order, sync status, translation and key entry, reader defaults, licenses and notices, app update flows on supported platforms. |

## Where to look

- The main checkout at handoff is `cbc663eb`. Start in `app/src/main/java/com/example/unifiedreader/` with UnifiedReaderRoute, LibraryRoute, ListsRoute, SourceStartRoute and the hosts. Inspect `feature/` modules, `source/` providers and `core/ui-components/`. Review SettingsPage.kt, LibraryGridConfiguration.kt and format-specific reader code.
- Main has no iOS source tree at handoff. The local iOS walkthrough worktree is `.claude/worktrees/ios-phone-walkthrough-e77ecf/ios/` at `220f4a1b`. Inspect `YabaiKit/Sources/`, `Yabai/` and `parity/` there for SwiftUI behavior. If absent, use `git worktree list` and the available `ios-port` branch to locate relevant files without switching the user's checkout. Check for changes since this handoff.
- The older system in `docs/design/system/project/`, Shelf prototypes, roadmap and parity notes help identify features and constraints. The user chose Loop 06 for visual direction. Reading log and other planned additions should be identified as planned until confirmed in code. The archived experiments are historical.
