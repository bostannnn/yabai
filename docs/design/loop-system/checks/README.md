# Loop 1.0 · Design evidence

[System](../index.html) · [Layout records](layouts.csv) · [Colour measurements](contrast.csv)

## First native comparison

Use the same starting data and content scale when available. Compare geometry, action hierarchy and navigation. Browser captures can be scaled by the preview frame.

| Reference | Graphite | Paper | High Contrast |
| --- | --- | --- | --- |
| Phone · 390 × 844 | [View](screenshots/book-0-0.jpg) | [View](screenshots/book-0-7.jpg) | [View](screenshots/book-0-2.jpg) |
| Portrait · 960 × 1280 | [View](screenshots/book-1-0.jpg) | [View](screenshots/book-1-7.jpg) | [View](screenshots/book-1-2.jpg) |
| Landscape · 1280 × 800 | [View](screenshots/book-2-0.jpg) | [View](screenshots/book-2-7.jpg) | [View](screenshots/book-2-2.jpg) |

The system review also includes [the opening page](screenshots/home1440.jpg), [mobile theme picker](screenshots/themes390.jpg), [Sepia under Graphite](screenshots/wide1440.jpg), [the actions specimen](screenshots/kit1440.jpg) and [the roadmap](screenshots/roadmap1440.jpg).

## Scope

- 192 scene URLs and four extra component specimens at three sizes in Graphite, Paper and High Contrast yielded 1,764 unique layouts. The runner waited for fonts, checked startup and missing labels, inspected selected containers for horizontal overflow above 4 px, and checked Library toolbar bounds. The matrix merges the full sweep and a second pass over affected reader scenes and new specimens.
- The system walkthrough exercises 390 and 1440 px review windows, theme changes across 11 fixed palettes, a device appearance change with Sepia retained, the three size controls, component navigation and scene search. The standalone app walkthrough exercises 32 flows including membership, reader settings, transfer recovery and source setup.
- 181 reference pairs are measured in sRGB. Each fixed palette checks seven roles on the canvas and raised surface plus two filled control pairs at 4.5 or better. The five reader bodies have a target of 10 or better. Labels on photos, alpha blending, progress indicators, native dynamic schemes and accessibility compliance need separate review.
- A browser does not verify physical devices, OS prompts, native pagination, larger accessibility sizes, VoiceOver or TalkBack. Only the design reference is assessed here.

## Repeat locally

Use Node with Playwright available and local Chrome. Start from the system root.

```sh
node build.cjs
node checks/studio.cjs
(
  cd screens
  node walk.cjs
  SAMPLES=book PROOFS=/private/tmp/loop-system-full node verify.cjs
  NO_IMAGES=1 PROOFS=/private/tmp/loop-system-kits node verify.cjs actionsKit choicesKit iconsKit inputsKit
)
node checks/report.cjs /private/tmp/loop-system-full /private/tmp/loop-system-kits
```

The report accepts additional check folders in chronological order. Replace reviewed captures in screenshots only after visual inspection. Keep native evidence separate from these reference images.
