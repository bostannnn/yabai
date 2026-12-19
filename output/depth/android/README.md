# Android Library depth check

Captured on 16 December 2026 in an ephemeral read-only Android API 33 emulator. These are native Compose instrumentation hosts with twelve fictional titles. The viewing window was 390 × 844 dp at 240 dpi. The screenshots exclude the system bars. Videos include them. The emulator was running on a busy Mac, so these captures establish appearance and behavior only.

| Stage | Rest | Press | Partway | Catalog | Lower rows |
| --- | --- | --- | --- | --- | --- |
| [Before](before.mp4) | [Start](old-start.png) | [Press](old-press.png) | [Partial](old-partial.png) | [Grid](old-grid.png) | [Fling](old-end.png) |
| [First pass](v1.mp4) | [Start](v1-start.png) | [Press](v1-press.png) | [Partial](v1-partial.png) | [Grid](v1-grid.png) | [End](v1-end.png) |
| [Second pass](after.mp4) | [Start](v2-start.png) | [Press](v2-press.png) | [Partial](v2-partial.png) | [Grid](v2-grid.png) | [End](v2-end.png) |
| Animator scale zero | [Start](reduced-start.png) | [Press](reduced-press.png) | [Partial](reduced-partial.png) | [Grid](reduced-grid.png) | [End](reduced-end.png) |

The old run ended after a fling that only partly exposed the last row. Both new runs used a deterministic jump to the last row. The second pass corrected a polygonal shadow inside the three toolbar buttons, dimmed the jacket rims, and reserved clearance before Back to top enters. The test checks the final card against the dock and Back to top, then activates it. Inspect the [black PNG](black-cover.png) for silver and ivory lighting.

[Measured jacket edges](measurements.txt) use the red jacket’s horizontal span at y = 165 and its lower edge at x = 539 in device pixels. With motion enabled, the 193 px jacket narrows to 185 px under pressure. The lower edge trails the same partial scroll by 10 px. At animator scale zero the width stays at 193 px and the lower edge matches the original scroll. The active, inactive and high-contrast field test compares pixels. The clips show the first and second visual passes before the final lint-only extractions.

[Build log](final-build.log) covers debug app and instrumentation builds, four module Detekt checks and 19 focused JVM tests. [Motion on](enabled.log) and [motion off](reduced.log) cover the component interactions and ambient state. All builds used offline Gradle with at most two workers.

No production data, real device, continuous performance profile or physical accessibility testing. The synthetic window does not verify a real edge-to-edge status bar. This Android pass keeps the existing details and predictive-back transitions.

[Final phone rerun](final-phone.log) passed eight checks after the lint-only extractions. Compare [rest](final-start.png), [press](final-press.png), [partial scroll](final-partial.png) and the [last row](final-end.png). The [1280 × 800 dp Paper tablet](tablet-paper.png) passed the [Parallel and docked filters walkthrough](final-tablet.log). The emulator was shut down after the tests.
