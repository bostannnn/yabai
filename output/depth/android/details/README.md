# Android cover to details and Back

Captured on 17 December 2026 in a disposable API 33 Android emulator at 390 × 844 dp. The native Compose test host used twelve fictional books, the real Library, the real details host and local placeholder artwork. Each run opened The Salt Orchard from Continue reading, used Android Back, scrolled the grid, and opened and closed the same book there. The small final scroll shows that control returned to the grid.

[Side-by-side slow replay](comparison.mp4) · [Selected frames](comparison.png) · [Before at normal speed](before.mp4) · [After at normal speed](after.mp4) · [After with animator duration scale 3](slow.mp4)

The replay aligns the four movements separately. It plays the original baseline at ¼ speed and the longer animator-scale-3 capture at ¾ speed to expose more intermediate frames. No synthetic in-between frames. The original recordings include pauses, variable frame rates and some dropped frames, particularly on the first opening. Use them to judge the path and placement. They do not measure device performance.

The previous sheet rose from below. Now the page opens around the selected jacket, with the title and controls fading into view. System Back retraces the reveal to that copy of the book. The grid retains its position. Material still owns dragging and dismissal. The zoom is limited to compact windows with an attached origin and is disabled in high contrast or when system animators are off. Wider windows retain their side panel.

## Checks

- [Build and test counts](build.log) include 27 focused JVM tests, three Detekt tasks and both debug APKs.
- [Baseline](baseline.log) and [13 phone tests](final-phone.log) cover Back, unchanged source bounds, direct reading after dismissal, book actions, related titles and the existing Library checks. The [disabled animator rerun](final-off.log) covers the banner and grid routes.
- A landscape tablet test initially waited for an offscreen related book. The test now scrolls the unmerged list first. [Tablet rerun at 1280 × 800 dp](tablet-check.log) and [final phone rerun](phone-check.log) passed. The tablet case opens a related title, returns with the previous-book control and closes the panel.

Back was exercised with Android KEYCODE_BACK and Espresso. Interactive predictive Back on newer Android versions, physical devices, network artwork and performance profiling remain unverified.
