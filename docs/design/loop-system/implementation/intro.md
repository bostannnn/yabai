# Yabai · Native implementation roadmap

[Design system](../index.html) · [Theme contract](../foundations/THEMES.md) · [Scene ledger](coverage.csv) · [Delivery log](STATUS.md) · [Native review](native/acceptance/index.html)

This is the recommended sequence for the native apps. The inventory describes review states, including error fixtures. It does not imply 192 distinct native screens. A design check never marks a native task complete.

## First delivery

Take 0.1 and 0.2 only as far as the first book flow needs, then implement 1.1 through 1.3. Keep the existing app running between steps. Build a thin, opt-in set of Loop roles within the shared UI layers. Use a single entry boundary for each migrated feature so rollback restores its previous view without changing preferences or data. Extend the shared pieces as later screens need them.

1. Capture the existing detail route and tests on each available platform. Record the current commits, local edits and exact emulator or simulator sizes in the log. Inspect the host, state and navigation contracts before editing.
2. Connect semantic roles and the bundled typefaces, with platform fallback for unsupported scripts. Implement an upright cover, aligned title/byline and a pill action in the shared kits. Add a preview for absent art, disabled action and expanded text.
3. Replace the presentation inside the existing book host. On phone start with a 40-unit title, 40% jacket and 21-unit gap. On tablet use a trailing sheet up to 540 units and a 50-unit title. Preserve the 52-unit minimum action outside scrolling metadata, expand for larger text and safe areas. Let the title wrap and reflow before truncating actions.
4. Bind real progress, permission and availability from the existing feature. Preserve native direct-open gestures until the cover-tap decision. Inspect [phone](../screens/Yabai.html?view=book), [portrait](../screens/Yabai.html?view=book&size=1&mode=paper), [landscape](../screens/Yabai.html?view=book&size=2), [long](../screens/Yabai.html?view=long), [missing](../screens/Yabai.html?view=missing) and [finished](../screens/Yabai.html?view=complete). Never copy the fixture titles, credentials, completion thresholds or timings into native logic.
5. Check back, close, related-title history, list membership, queued and offline books, a local PDF and a partial series. Add focused behavioral tests before moving to Library. Record what worked, what was blocked and the next step for each platform separately.

## Delivery rules

- Both apps now live in this checkout. The ledger records Android paths relative to the repository and Swift paths relative to `ios/YabaiKit/Sources`. Each entry identifies where to start reading the code.
- Respect the architecture and separate iOS checkout rules. Keep data, navigation and credentials in their owners. Use the existing shared kits. Do not copy Android Material widgets into feature code, increase design baselines or hand-edit generated Swift tokens.
- The accepted Loop direction supersedes Shelf visuals. Preserve product behavior unless a change is agreed. Keep today's native cover gesture, current default rating display, startup preference and download semantics as fallbacks. Signal and Stacks remain alternatives. Validate proposed additions such as transfer history Undo before exposing them.
- Use one coherent, reviewable group at a time. At each step exercise normal, empty, long text, offline and recovery states where relevant. Check the original route back, cancellation, retained selection, keyboard focus, large text, screen reader labels, touch size, reduced motion and both orientations. Capture equivalent before/after screenshots with test data. Evaluate Graphite, Paper and High Contrast, then check every palette at each shared-control milestone.
- On Android run the owning module’s unit tests, `./gradlew :core:ui-theme:testDebugUnitTest :core:ui-components:testDebugUnitTest :feature:library:testDebugUnitTest :app:assembleDebug` for the first group, and repository lint and architecture gates as applicable. Run Swift kit tests with `ios/scripts/kit-test.sh` from its checkout, plus the relevant app scheme on available simulators. Record precise limitations if no device runtime is available. Update the log only with actual evidence.
- After each group, compare navigation, page location, sync, account and accessibility behavior against the previous native build. Roll back the view binding if a regression cannot be isolated. Preserve user data throughout. Shipping, signing and publication are separate decisions.

## Steps and owners

The dependencies indicate the earliest safe start. Follow phase order for review. Each link opens an offline design fixture. Edit `plan.js` or `intro.md` and rebuild to change this document.

