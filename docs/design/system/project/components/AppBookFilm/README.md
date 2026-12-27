# AppBookFilm

A book opens out of the cover you touched and closes back into it. Loop's scene is "The book opens" in the [motion prototype](../../../../loop-system/motion/index.html?idea=open). Android has it since December 2026; the iPhone follows. It is on trial: `BookFilmEnabled` switches it off, and then every book opens with the fade it had before.

- Kit: `AppBookPlaces` knows the covers on the screen (`Modifier` of `rememberBookJacket` in the Library), `AppBookFilm` is one opening or closing, `AppBookFilmStage` draws it around the reader. `AppScreenHost` runs it in place of its fade.
- **Four parts that overlap.** The cover rises from its place to the middle; the cover board turns round its spine; the title page and two leaves follow; the right-hand page grows until it is the reader. 0.9 seconds to open, 0.6 to close.
- **The page is the reader itself,** drawn small and turned, not a picture of it. So it shows the first page as soon as there is one. Until then the page is blank paper in the reader's own colour. The film runs beside the loading and never holds it up.
- **Paper is drawn:** the title and author on the first leaf, grey lines on the second, nothing on the third. No bitmaps besides the cover. On a black page the leaves are a little lighter than the page, because a shadow can't be seen on black.
- **Two pages side by side** grow into a real spread: the left page's words come in as it gets to its place.
- **A comic and a PDF have no spine.** The cover turns once and the page grows. On the first page nothing turns, because the cover is that page: it dissolves while it grows, in 0.7 of the time.
- **A book read from right to left** opens from the other side. It goes by the direction set in the reader.
- **Back** closes the book into the cover it came from. The shelf may have sorted itself meanwhile, then it goes to where the cover is now; if the cover is gone, it fades in 0.2 seconds.
- **It can be turned round at any moment.** Back while it opens closes it, a tap on a closing book opens it again, a swipe back moves it with the finger. A change of direction is eased, never a jump. A tap beside a closing book does nothing.
- **The cover leaves its place empty** while it is in the air, with its shadow, and the page behind gets darker by 60%.
- The reader's bars come when the page has arrived, not on the way.
- **No film,** but the plain fade: High Contrast, animations off, and an opening without a cover on the screen (a link, Recents, a notification).
- **TalkBack** reads nothing of the film; the reader is there as soon as it was before.

The numbers are `bookFilm` in tokens.json.
