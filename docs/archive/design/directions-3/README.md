# Yabai · Material studies

Open [index.html](index.html) locally. The self-contained version is [Materials.html](../../../output/directions/Materials.html). The source uses the first gallery’s shared frame styles and data together with Loop’s covers and typefaces. No external services are required.

## Directions

- **Chrome** uses a Y2K wordmark, reflective jacket flow, blue light and polished transport controls. Tap a neighbouring jacket to bring it forward.
- **Liquid** uses a blurred copy of the active cover behind dark glass. The edges of the floating controls displace the background where SVG backdrop filters are supported. Move the pointer to shift the highlights. Other browsers may render a simpler blur.
- **Alloy** uses graphite surfaces, orange progress segments, a recessed readout and a compact title index. Use the grid button to change the catalogue layout.

The desktop comparison starts with three portrait iPhones. Pick a heading to focus or switch to Android tablet for the landscape layouts. Compare keeps the same selected book, month and session across the designs. Use actual size to inspect the surfaces at 1:1.

Swipe the featured book or use the arrows. Tap the central jacket to open details, tap again to see the back, or follow a log entry into the Journal. Drag across the bars to inspect recorded sessions. The bars show one recorded session each, ordered by date. The metrics selector switches between reading time and pages.

## Limits and checks

This is a browser study, using 390 × 844 and 1280 × 800 viewports. It uses Loop's 36 fictional titles with two sample months. The two alternating reader passages are placeholders. Changes stay in memory and do not update a server or device.

- Build the portable file with `node docs/archive/design/directions-3/build.cjs`.
- Run `node docs/archive/design/directions-3/verify.cjs` with Google Chrome installed and `playwright-core` on Node's module path. It checks both versions, layout geometry, cover selection, filters, ratings, navigation, motion and Journal interactions. The CSS filter check tests browser activation, without judging pixel output or native performance.
