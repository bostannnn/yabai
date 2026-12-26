# Brief 1: the pile of covers, its deep colour and the stacks of real issues (iPhone, slice 2 of the Library plan)

For a fresh Codex session, 26 December 2026. Android has it. Nothing in the app shows it yet; slice 3 will.

**Rules.** This is a personal project. Load no skills from your own global instructions, use no work tools and nothing outside this
repository. Read `AGENTS.md`. Write only under `ios/`. No commits, no `git stash`, no simulator, no `xcodebuild`. Every build or test
goes through the lock: `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter '<targets>'`; waiting for it is normal. The first
build takes some minutes. There are about 10 GB free on this disk: make no second build folder.

**The specification** is the Kotlin in `../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/`: `LoopCoverTones.kt`,
`LoopCoverField.kt`, `AppCoverPile.kt`, `AppCoverPilePose.kt`, `AppCoverPileTurns.kt`, `AppCoverPileState.kt` and `comicPile` in `AppBookType.kt`,
`coverTurn` in `AppMotion.kt` (`core/ui-theme`), with `AppCoverPilePoseTest`, `LoopCoverTonesTest` and `app/src/androidTest/…/LoopCoverPileTest.kt`.
Then `../docs/design/system/project/components/AppCoverPile/README.md` and, in `../docs/design/loop-system/motion/LIBRARY_BUILD.md`, "Slice 2" with
"Slice 2 on Android". One Swift file per Kotlin file, the same names, in `YabaiKit/Sources/YabaiUI/`.

## 1. The tones

- `LoopCoverTones` (`deep`, `glow`, `night` as `AppRGBA`), `loopCoverTones(_:)`, `loopCoverTonesOf(hue:vividness:)`, `LoopColors.coverInk` and
  `coverSecondInk`, line by line, in `Float` where the Kotlin has `Float`. `Hsl` and `contrastRatio` exist in `AppCoverColors.swift`.
- The fixture is already at `Tests/YabaiUITests/Fixtures/LoopCoverTones.json` (421 covers). Add it as a resource of that test target. Every
  channel may be 1 of 255 apart; say in the report how many differ at all. Port the four other tests with their numbers.

## 2. Pose and turns

`AppCoverPilePose.swift` and `AppCoverPileTurns.swift`: plain functions, line by line, with every test of `AppCoverPilePoseTest`.
Mind `roundToInt` (halves go up, also below zero: Swift's `rounded()` sends them away from zero) and `mod` (never negative).

## 3. The state

`@MainActor @Observable public final class AppCoverPileState`, the Kotlin's functions and meaning: `position`, `front`, `settled`, `lean`, `isMoving`,
`count`, `distance(_:)`, `show`, `turnTo`, `turnBy`, `drag`, `release`, `counts`.

- **It runs on its own clock, as on Android**, not on `withAnimation`: a finger has to catch the pile where it is, a second flick counts from the
  goal of the first, and the words and the colour have to know the place. While it moves, a frame clock steps it; at rest there is no clock. On iOS
  that is a `CADisplayLink` (common run loop modes, no retain cycle, `targetTimestamp`, up to 120 a second where the system allows). It is a small
  type behind a protocol or closure, so tests step it by hand; on macOS any simple fallback will do.
- The movement is `AppMotion.coverTurn`: damping .86, stiffness 170, mass 1, starting with the finger's speed (at most 9 books a second), from
  SwiftUI's `Spring` as a formula. At rest within 0.001; then the count goes back into 0..<count.
- **Trap:** a value computed from `position` makes every view that reads it redraw on every frame. `front`, `settled` and `isMoving` are stored
  and written only when they change. Only what draws may read `position`, `lean` and `distance`.
- **Reduce Motion.** Nothing travels, and the book changes with a fade: while a finger drags, `position` stays (the drag is still counted);
  on release, `turnBy` or `turnTo` the covers fade out, `position` jumps while nothing shows, and they fade in (`AppMotion.screenFadeOutMillis`,
  `screenFadeInMillis`), on the same clock. The ground goes evenly from one book's colour to the other's over the whole of it. The state
  offers what the pile and the field need for that; the environment's `accessibilityReduceMotion` reaches it through the pile's view.
- When the number of books changes, the front one stays where it can. **`AppCoverPile` takes the number of books itself** and tells the state, so
  that a list that just got shorter is never asked for a book it no longer has, not even for one pass.

## 4. The field

`LoopCoverField(state:tones:)` and `LoopCoverField(tones:)` for one cover.

- It draws what `drawCoverTones` draws, in the same order, sRGB: deep to night from top to bottom, the side pool (deep with 40 % glow) and the glow
  from the top end. The pools are ellipses in shares of the field, they are clipped by it, and they do **not** mirror from right to left (check what the
  Kotlin does and follow it). `Canvas` or gradients, whatever redraws cheaper; it is redrawn on every frame of a swipe.
- One entry per book. The colours of the book in front turn evenly into the next one's over the whole swipe.
- An entry that changes (a cover that has only now been read) eases in with `AppMotion.effects`, also during a swipe, and turning to another
  book must not start that easing. One way: an `Animatable` view whose data are all the books' tones, with `.animation(_:value: tones)`.
- High Contrast: the plain raised surface.

## 5. The pile

`AppCoverPile(state:count:coverSize:gathered:shape:cover:)`, as wide as its place and as high as a cover, five covers in sight and one more ready
on each side.

- **A swipe may not rebuild or lay out the covers.** Put the frame's values into a `ViewModifier` whose own body reads the state, so that
  the cover underneath stays the same view. Test it: host the pile in a window on the Mac (see how
  `movingStripDoesNotBuildTextOnEveryDisplayUpdate` in `FeatureLibraryTests` does it), step the clock by hand, count how often a cover's body runs.
- Offset, scale, opacity, shade and cast come from the pose functions; the order from the rank to `front`. `gathered` (0 to 1) as in the Kotlin.
  `gathered` changes with every frame of a scroll too: a closure or a binding read by the same modifier, not a new pile per frame.
- The shadow is two casts: the short one (Compose `dropShadow` 5, which is a blur of about 2.9 as SwiftUI counts; 2 down; 30 %) and the long one (blur 14, the cover smaller by 8 on
  each side, 22 down, 50 %). It must fade out by itself, with no hard edge, and may not be blurred anew for every frame: only its opacity and the cover's transform change.
- A light edge (white, 18 %, 1 wide) and the shade `0A0810` over the cover. High Contrast: no shadow, no shade, an outline of 1 in the ink.
- The covers take no touches and VoiceOver doesn't see them.
- From right to left the next book lies on the left.

## 6. Touches and VoiceOver, as modifiers of their own

- `appCoverPileSwipe(_:coverWidth:)`: a sideways drag turns the pile, one book for four fifths of a cover; from 250 points a second on it is a flick.
  Build it on `AppHorizontalScrub` (`ScrubPan`); give that the speed at the end rather than writing a second recogniser, and leave its other
  callers as they are. The covers follow from the place where the drag was recognised, so they don't jump by the slop.
- A finger that comes down on a moving pile stops it there. If it then goes up or down, or just lifts, the pile settles on the nearest book, and the page
  scrolls. A vertical drag never turns the pile and always scrolls the page, with its speed. With one book there is no gesture.
- `appCoverPileAccessibility(_:describe:)`: one adjustable element whose value is "Neon Ronin, 1 of 8" (all in the value, because VoiceOver
  reads only the value again after a change), with `pileAdjusted` for the steps: it stops at both ends. One book is not adjustable. The caller adds label and actions.

## 7. The stack of issues

`comicPile(gap:step:issues:)` in `AppBookType.swift`: `ComicPileStep.close` (4, 4) and `.wide` (7, 10), `issues: [Image?]`, the nearer one first.
A real cover fills the comic's shape from its middle, 20 % and 40 % darker; a missing one looks exactly as today, in the same place, so nothing jumps.
The default call draws, pixel for pixel, what it draws now (test it), and `pileDepth` stays for the present callers.

## 8. Galleries

- `KitGallery` (its preview and `ComponentRenderTest`): the pile at rest and half way, the field, the stacks (both steps; with two, one and no
  pictures), with plain drawn covers. Render tests in Graphite, Paper and High Contrast in the manner of `LoopMenuRenderTest`.
- **`YabaiKit/Sources/YabaiApp/LoopPileGallery.swift`**, `#if DEBUG` as a whole: a screen that `YabaiRoot` shows instead of the app when the launch
  arguments hold `-YabaiPileGallery <folder>`; the app's own start (`bootstrap.load()`) must not run then. Same scenes, books and measures as Android's `gallery()`: `rest`
  (phone version: ground 480 high from the very top of the screen, cover 160 × 240 at 112, the words), `covers`, `issues`, chosen by `-YabaiPileScene`, the theme by
  `-YabaiPileTheme graphite|paper|highContrast`. Books keep the Kotlin's order. The pictures are `loop-<id>.jpg` in the folder (absolute
  path; the simulator can read it), their swatches come from `coverSwatches` in `FeatureLibrary` (60 × 90 pixels; make a small public
  entry if needed, no copy). Without pictures the covers are grey and everything still works.
  One more scene, `scroll`: the same header as the first thing in a vertical `ScrollView` with rows below it, for the touch test. The element that takes the touches has the identifier `pile-window`.
- **`YabaiUITests/LoopCoverPileTests.swift`** (simulator only, `Loop QA` devices, like `LoopLibraryViewTests`): one test for the touches in the scene `scroll`
  (a slow drag of less than half a book goes back; a flick each way; two quick flicks are two books; a vertical swipe that begins on the covers scrolls the page and
  leaves the book; one step of VoiceOver by `adjust`-like means if XCTest offers it, else say so), and one that captures every scene in the three
  themes with `attachScreen("pile-phone-graphite-rest")` and so on, and the pile half way (`-half`: hold a drag, or a launch argument
  `-YabaiPilePosition 0.5` that places the pile there; the second is steadier). The covers' folder comes from the environment variable `LOOP_PILE_COVERS`.
  You cannot run it; I do.

**Before you finish:** `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureLibraryTests|YabaiAppTests'`. A test with waits can fail on a busy Mac:
run such a group again with `--no-parallel` before you call it a fault. iOS-only code can't be compiled here: read it twice.

**Report** in `reviews/loop-pile-1-swift.md`, short: what you built by file, what differs from Android and why, questions, what only a simulator can
show, the commands and their last lines. Keep paths of this Mac and names of work services out of it: the repository is public.
