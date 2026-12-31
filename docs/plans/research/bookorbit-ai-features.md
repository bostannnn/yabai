# BookOrbit's AI features, and what yabai can do with them

Research, 31 December 2026. No code, no sketches. BookOrbit 3.14.0: its source, its own docs (`docs/AI_PROVIDERS.md`,
`docs/API_KEYS.md`, `docs/APP_ATTESTATION.md`) and the owner's server, asked with `GET` only through the API key yabai uses.
Nothing was generated and nothing was changed on the server.

## The short answer

BookOrbit has three features that call a language model: **story guides** (shown in its phone apps as Constellations),
**reading help** (Story Recap, "who is this", questions about the story so far) and **photo scans**. All three are closed to
yabai, on purpose: the routes that serve or make them answer only BookOrbit's own apps, proven by app attestation, and refuse
every API key. BookOrbit's docs say so in plain words and tell third parties who want these features to fork the server.

Two things remain within reach: **similar books** (not a language model, open to a key, works today) and the dashboard's
**"Where were we" recap** (three lines on the book last read; reachable in the source, not tried because a call spends the
owner's model credit).

## What the server has

| Feature | What it is | Made when | Scope | Spoilers |
|---|---|---|---|---|
| Story guides | The people, places, terms, the ties between them and a summary per chapter of one book. The official apps draw it as Constellations | A background job a person with the permission starts, per book or up to 50 at once; minutes per book, the whole text goes to the model | One book file (EPUB, MOBI, AZW); copies of the same text share it | The guide covers the whole book; hiding what lies past the reader's page is the app's work (read from the code's anchors and coverage, not seen running) |
| Reading help | Short answers while reading: a selected name or term, a description for a Constellations entry, Story Recap notes, where the reader stopped, a typed question | On demand, streamed; answers are cached and shared | A passage the app picks | Safe by design: the app sends only text from before the reader's page; the server never sees the rest |
| "Where were we" | Three lines on what happened last in the book you last read, on the web dashboard. It uses reading help | When the dashboard asks; kept afterwards | The one book last read | Written from text before the saved position |
| Photo scans | A photo of a cover or a shelf, read by a vision model and matched to the library | On demand | A photo | Not about a book's story |
| Similar books | 25 books like this one | On demand, at once | One book | None |
| Read-aloud EPUBs | An EPUB joined with an audiobook so text and voice run together | A job on a separate worker | One book | None |

Not model features, though they look like it: **similar books** compares books by a 256-number fingerprint of title, author,
series, genres, tags and description, counted on the server with no provider. **Read-aloud EPUBs** use a speech-alignment
model on a separate worker, not a language model. **Search**, the **year review** and the dashboard's "reading DNA" are plain
counting.

## Routes, and who may call them

"Key" is the owner's API key as yabai uses it (`X-Api-Key`). Status codes in the last column are from the owner's server.

| Feature | Route | Open to a key | Seen |
|---|---|---|---|
| What is switched on | `GET app-info` | yes | 200 |
| Story guide: status, build, cancel, delete | `books/:id/story-guide` | no: "interactive only" | 403 `API_KEY_ROUTE_FORBIDDEN` |
| Story guide: the content | `GET mobile/books/files/:fileId/story-guide` | no: interactive only and attested, release apps only | 403 |
| Corrections to a guide | `mobile/books/:id/story-edits`, `.../story-guide/fixes` | no: attested | not called |
| Reading help | `POST mobile/reading-help` (server-sent events) | no: attested | not called |
| AI jobs | `ai/jobs` | no | 403 |
| AI settings, providers, usage, cost | `admin/ai/...` | no | 403 |
| Photo scans | `POST mobile/vision-scan` | no: attested | not called |
| "Where were we" | `POST dashboard/widgets/batch` with `where-were-we` | by the source yes, if the key may write | not called: it writes a recap |
| Which books have a guide | the book filter field `storyGuide` (present / missing) | yes | not called |
| Similar books | `GET books/:id/recommendations` | yes | 200, 25 books |
| Read-aloud | `books/:id/read-aloud` | needs a permission the key lacks | 403 |

A password sign-in would not help: the guide's content and reading help need the attestation of BookOrbit's own release app,
whatever the credential. yabai signs in with a key only.

**Shapes.** `app-info` carries `storyGuides {building, served}`, `readingHelp {enabled, careful, passageTokens}` and
`visionScan {enabled}`. A recommendation is a book card: id, title, authors, cover flags, read status. "Where were we" answers
`status` (ready, writing, unavailable, off), the book, `lastReadAt` and up to three `beats`, each with a chapter title, a
chapter number and one line of text. A story guide's status holds counts (people, places, terms, ties, summaries), coverage
and the build's state; the content's own format was not read, since no route gives it to yabai.

## What the server needs, and the owner's server now

- A provider the administrator connects under Settings › Server › AI: OpenAI, Anthropic, Gemini, OpenRouter, Ollama, LM Studio
  or anything speaking the OpenAI API, with the administrator's own key. Three slots: Fast, Careful, Vision.
- A monthly budget for the server and per feature; reading help also has a share per reader ($1 a month, or 300 requests where
  the model has no price). Cost per call is shown only to people who manage app settings, so the key cannot see it.
- Off means: no new builds, no answers (`READING_HELP_OFF`, `VISION_SCAN_OFF`), and guides already built are still served.
- **On the owner's server:** story guides can be built and at least one exists; reading help is on, with the Careful model;
  photo scans are off; no read-aloud worker and no speech provider. Which provider and model, and what has been spent, the key
  may not read.

## What yabai has today

Nothing that touches these, on Android or iPhone: a search of `main` (0.65.3) for story guides, recaps, recommendations and
reading help finds no code, and no speech or read-aloud code either. yabai talks to BookOrbit with the API key alone.

## Proposal, by value for effort

1. **Similar books on the book page** ("More like this"). Open, free, instant, read-only. BookOrbit only; whether Grimmory or
   Kavita offer the like was not looked at. Small.
2. **"Where were we"**, three lines when you return to a book after a break. The only model-written text within reach. It
   costs the owner a little per recap, it exists only for the book last read, it sits on dashboard routes that BookOrbit
   reworks often, and it is untested. Small to build, uncertain to keep. Worth one paid trial before a decision.
3. **Skip: Constellations, Story Recap in the reader, questions, photo scans.** Closed by attestation. The only ways in are a
   forked server or pretending to be the official app; the second is out of the question.
4. **Skip: "has a story guide" as a badge or filter.** Reachable, but it points at something yabai cannot open.
5. **A separate idea, not BookOrbit's: yabai's own recap.** The reader already holds the text before your page; the app could
   send it to a model the owner chooses and show "the story so far" on every server. This is a larger decision: whose key,
   where it is kept, what leaves the device, and where the result lives so that a second device has it.

Where each would live, to be drawn first and shown to the owner: similar books at the foot of the book page; the recap on the
Library's front card beside Continue, or at the top of the book page. Both are new to `docs/design/system/`.

## For the owner to decide

1. Similar books on the book page: yes or no?
2. One paid trial of "Where were we": it recaps whichever book was read last, not the test book, and spends a few cents of the
   server's model budget. Allowed?
3. yabai's own recap with the owner's own model: worth a design round later, or not wanted?

## Not verified

- BookOrbit's web app and its phone apps were not opened: what a reader sees is taken from the source, the types and the docs.
- Nothing was generated, so no recap or guide text was seen, and the cost of one is unknown.
- Whether the owner's key may call the dashboard's `POST` (a read-only key may not) was not tried.
- How the official apps hide spoilers in Constellations is read from field names, not seen.
- The 3.14.0 source was read; later versions may have moved routes.
