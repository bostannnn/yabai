# EPUB completion on exit

The exit handler could mark a book finished while the last resource still had text below the viewport. It could also undo completion if the final visible screen began before the last publication position. Readium positions and screens can differ in both directions.

`FeatureReaderEPUB/EpubReaderScreenState.swift` now tracks completion for the resume point. `EpubReaderScreenEffects.swift` uses that result on exit. A confirmed finish reports the terminal page and 100% while preserving the original locator JSON for reopening. A pending seek preserves the last confirmed position. A temporary note visit retains the origin unless the reader explicitly finishes at the note.

This deliberately departs from the exit calculation in Android `EpubReaderEntry.kt` lines 269–296. Its location callback at lines 497–548 already uses the navigator's end flag. The Apple reader also ignores a repeated end event for the same untouched locator during restore. A different locator can still trigger completion without touch input.

`FeatureReaderEPUBTests/EpubCompletionPersistenceTests.swift` adds six functions covering eight cases, including the original scroll reproduction, its inverse, moving back, note visits, restore, navigation to the end and an unresolved seek. The 110 Kotlin unit tests and six instrumentation tests retain their existing mappings. The only prior disabled case concerns Android FragmentActivity restoration. No Kotlin code, UI or dependencies changed.

`git diff --check` reported no whitespace issues. Kit tests run centrally for this checkout. The new cases use the screen owner and fake navigator. They do not exercise native WebKit or VoiceOver. The port plan should record the intentional difference in completion behavior and leave device verification open.
