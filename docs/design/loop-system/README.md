# Yabai · Loop 1.0

> **Loop 1.0 is out of date for the frame, the Library, Lists and the Journal** (29 December 2026). The look both apps ship is
> described in [docs/design/README.md](../README.md): start there. This folder still holds what the current look is built from:
> the palettes and tokens (`foundations/`), the covers, fonts and fixtures (`screens/base/`), the icon and palette generators and the
> acceptance fixtures (`implementation/`), the current prototype ([motion/](motion/index.html)) and the owner's mockups (`polish/`,
> `search/`). The 1.0 prototype `screens/Yabai.html` remains the drawing for the readers, book details, Settings, Filters and the
> sheets only. Everything below this note describes 1.0 as it was written.

[Open the system](index.html) · [Try the offline app](screens/Yabai.html) · [Appearance](foundations/THEMES.md) · [Implementation plan](implementation/ROADMAP.md) · [Delivery log](implementation/STATUS.md) · [Verification](checks/README.md)

Loop is the working design reference for the Yabai redesign. This directory contains the editable design, fixtures, covers, fonts, notices, build tool and a runnable prototype. Open index.html from disk. No server, app checkout, account or network is needed for review. Both sets of native source links resolve from this checkout. See the [native review](implementation/native/acceptance/index.html) for comparison images and outstanding checks.

## Use it

- Start in [Themes](index.html#themes). Pick a fixed palette or follow your device. Choose a reading paper and change the surrounding app. The buttons above the preview change layout, pause motion and reload the current example. On narrow windows use Preview to reach the running example.
- [Foundations](index.html#foundations) shows type specimens, dimensions, motion and adaptive layout. [Components](index.html#components) includes 15 entries. Four dedicated specimens exercise actions, selections, fields and icons. The others demonstrate their use in a real setting.
- [Patterns](index.html#patterns) connects eight journeys. [Screens](index.html#screens) searches the 192 fixture states. Select a row to start fresh. The caption and Open link identify that starting state. Inside the standalone app use the selector and platform controls. Escape steps back. Rotate there to preserve the current journey. A size change in the system preview reloads the example.
- [Roadmap](index.html#roadmap) groups every starting state into one delivery step. Keep implementation evidence in the shared log, separately from visual checks. Use links such as [phone theme setup](screens/Yabai.html?view=themes), [tablet details](screens/Yabai.html?view=book&size=2&mode=paper), [comic controls](screens/Yabai.html?view=comicprefs) or [a waiting download](screens/Yabai.html?view=waiting).
- [The current prototype](motion/index.html), once "Depth and motion": two layers on every screen, piles, folders and a book that opens. The owner confirmed it on 26 December 2026 and both apps are built from it. Its [notes](motion/README.md) say how it is made.

## Design rules

The book leads. Keep jackets upright and identifiable, allow long names to wrap and anchor the next reading action. Use Crimson Pro for book titles and reading context. Use Manrope for controls, status and numbers. Preserve the document’s chosen typography. Keep navigation, names and copy concise. Never add decorative artwork to fill an empty state.

Parallel keeps a reading pane beside the grid in landscape. Aurora uses expressive charts with exact values in secondary views. Keep Signal and Stacks available for review. Use cover-derived ambient colour only for Continue reading. Reduce or stop motion when content is hidden and when the reader requests it. Keep body text still.

Make action, preference and navigation affordances distinct. Choose an underline for a view, a check for inclusion, a switch for a durable binary choice, a diagram for a spatial setting and a filled action for a single next step. Present an error beside the affected book, account or input. Preserve the way back and the user’s work.

## Change a design

| Change | Edit here | Check next |
| --- | --- | --- |
| Palette or semantic role | [tokens.json](foundations/tokens.json), [resolve.cjs](foundations/resolve.cjs) | Rebuild, check contrast and inspect the same title in dark, light and high contrast |
| Shared control | [shell.js](screens/flows/shell.js), [controls.js](components/controls.js), [secondary.js](components/secondary.js) and matching styles | Exercise [specimens](components/specimens.js), then affected screens |
| Library or Journal | [base](screens/base/) and [flows](screens/flows/) | Inspect both orientations, alternate display and empty or sparse cases |
| A route or example | [inventory](screens/inventory.js), [flows](screens/flows/), [catalog](patterns/catalog.js) | Assign exactly one roadmap step and add a walkthrough |
| Delivery order | [plan](implementation/plan.js), [intro](implementation/intro.md) | Rebuild and review generated Markdown and CSV |
| Review interface | [studio](studio/) and [index](index.html) | Verify both review widths and all theme switches |

Run `node build.cjs` here after editing. Only Node’s standard library is needed. The command writes screens/Yabai.html, studio/tokens.js, checks/contrast.csv, implementation/ROADMAP.md and implementation/coverage.csv. Run `node build.cjs --owners` to validate the local owner paths. Keep generated files with their sources. The build rejects duplicated or missing scene assignments, forward or missing dependencies, missing specimen routes and reference pairs below the chosen contrast thresholds. Browser evidence requires a separate run.

## Phone navigation

In [Library](screens/Yabai.html?view=library&mode=graphite&size=0), scroll down to hide the whole glass dock and Search. Scroll up or return to the top to reveal both. Keyboard focus, High Contrast and reduced motion keep the controls available. The [landscape tablet](screens/Yabai.html?view=library&mode=graphite&size=2&os=Android) retains its rail. Use the [Small fixture](screens/Yabai.html?view=small&size=0&os=iOS) for iPhone default density and the original Large scene for comparisons. See [the dock rules](../system/project/components/AppTabBar/README.md) and [Library layout](../system/project/components/LibraryHome/README.md).

From `screens/`, run `node dock.cjs` with Playwright and local Chrome to check phone navigation, final-row clearance, keyboard access, reduced motion and tablet rails.

## Migration and limits

Loop 06 and the final full study remain frozen references. Their editable content has been copied into this system and adapted to use shared values. No runtime import points to either study. The earlier [before and after gallery](../../archive/design/loop-full/compare.html), [native survey](../../archive/design/loop-full/SOURCES.md) and [original captures](../../archive/design/loop-06/reference/current-app/) are kept as history in `docs/archive/design/`. The older Shelf system remains intact for existing tooling. Loop is the new visual direction.

The fixed palettes retain their original base roles and order. The selected controls, status, typography, dimensions, motion and reading papers now use shared values. Specialist chart colours, cover sampling and some local spacing remain in the screen styles. Changing a token affects its consumers only. The reader uses the native paper and ink pairs. Contrast corrections and System behavior are described in [the theme contract](foundations/THEMES.md).

This is a local interactive design. Use fictional credentials only. Books, account state, sync, transfers, reader pagination, translations, native prompts and Android releases are simulated. Reload resets the examples. The queue entry holds an active item for inspection. Start at Waiting to see progress. The production apps still own access control, data, rendering and platform behavior. No release or native parity claim follows from a browser check.
