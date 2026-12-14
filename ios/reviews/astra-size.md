# EPUB text size on iPhone

In Reading settings → Text → Custom, one tap now changes text size by five percentage points. The existing `AppStepperRow` can reach 105% from either 100% or 110%. The range stays at 80–240%. A second control for single-point adjustments would take room from the page preview on Compact, so this change keeps the current layout.

## Implementation

- `FeatureReaderEPUB/EpubReaderPreferencesModel.swift` computes the step and button availability in whole percentages. Values stored between steps retain their offset. For example, increasing 114% gives 119%. Line height still uses tenths.
- `FeatureReaderEPUB/EpubReaderSessionCodec.swift` uses the same bounds when restoring a book. The key stays `epub.fontSize`, and 105% is stored as the scale `1.05`. Missing, malformed and NaN sizes fall back to 100%. Valid older values keep their precision until a tap.
- The pane already calls the model for both buttons. The Readium adapter takes the custom scale directly, and the WebKit surface script receives the corresponding percentage. Book’s own suppresses the custom font size and retains it for switching back. No edits to the pane, navigator, dependencies or design tokens were needed.

The iOS step deliberately differs from Android `EpubReaderPreferencesModel.kt` lines 40–51, which step by ten percentage points. `EpubReaderSessionCodec.kt` and `ReadiumEpubNavigatorHost.kt` are the references for the stored scale and typography modes. Android code is unchanged.

## Checks

The Android EPUB module has 110 unit tests and six instrumentation tests. This change adapts the step expectations in `EpubReaderPreferencesModelTest.test3`, keeps the other seven model cases, and adds three Swift tests. No tests were removed or disabled.

- `EpubReaderPreferencesModelTest.fullSizeRange` traverses all 33 settings in both directions and checks labels and button limits.
- `EpubFontSizeTests` checks old and invalid values, 100 → 105 → 110 → 105, session writes, a new screen reading the same store, rotation, footnote sizing, the generated scale script and switching typography modes. The Readium preference assertion is conditional on the toolkit being available.

`git diff --check` reported no whitespace issues for the tracked size changes. Kit builds and UI tests run centrally. The screen test uses an in-memory store and a fake navigator. It cannot verify WebKit layout or disk persistence.

The port plan should record the five-point iOS step. On a reflowable book, compare rendered text and line breaks at 100%, 105% and 110%. Return to 105%, rotate, cross a resource boundary, close and reopen. Check both the saved setting and the visible passage. Repeat in Book’s own to check the publisher’s styling.
