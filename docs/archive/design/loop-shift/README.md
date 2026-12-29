# Shift · Library

[Open Shift and Original Loop](../../../output/directions/Shift.html) · [Phone and tablet preview](../../../output/directions/Shift-preview.png)

Shift is an alternate visual identity for Loop's Library. The top review controls switch the same running demo between Original Loop and Shift, and between a 390 × 844 iPhone and a 1280 × 800 Android tablet. Reset starts a fresh session. The initial jacket is *How to Lose a Moon* in both views.

The reading area uses a silver surface, left-aligned jacket, tight grotesk title, numerical progress and a single orange position marker. The shelf moves to the darker catalogue on the phone and stays with the fixed reading column on the tablet. The phone shelf condenses the book information to its jacket and progress. Book details retain the full title and author.

- Swipe the reading area or use the arrows to change the featured book. Press V in Library to switch the visual treatment.
- Tap Continue to resume, or tap the book or its title for details.
- Use the shelf tabs, See all, search, filters, sorting, long press, source picker and navigation as in Loop.
- Switching looks preserves the current session. Reloading resets sample changes.

## Source and verification

Run `node docs/archive/design/loop-shift/build.cjs` to generate the standalone file from the existing offline Loop demo. The build inserts the review controls and a scoped Library treatment. It leaves the original files unchanged and fails on unexpected source anchors. No network or runtime dependencies are required to try it.

The other screens use Loop's existing flows. Books, page turns, downloads, accounts and sync use Loop's simulated data. The prototype does not connect to a real library.

With Playwright Core and Chrome available, run `node docs/archive/design/loop-shift/verify.cjs` for the two layouts. The checks cover title fit, control positions, comparing views, gestures, reading progress, switching shelves, catalogue tools, search, secondary navigation, device changes and dock behavior. `preview.cjs` renders the new design at both sizes. `inspect.cjs ../../../output/directions/Shift.html` reports DOM geometry.

