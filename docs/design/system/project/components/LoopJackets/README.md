# LoopJackets

Books as a small group of covers that overlap, so a choice can be told by what is in it. The Library's [pile](../AppCoverPile/README.md) and Loop's [Filters](../../../../loop-system/screens/Yabai.html?view=filters&mode=graphite) share the idea: the covers are the interface.

- Kit: `LoopJackets(count, width, slots, picked, cover)`; `LoopJacketChoice` for a grid of values, `LoopJacketRow` for a way on. Widths in `LoopJacketDefaults`: 22 in a header and a grid, 26 in a list, 31 in search results.
- The first cover is whole and in front; each next one shows a strip of 44% of the width at its side. Covers are 2:3 with corners of 3. `slots` keeps the room of a full group, so names line up and nothing moves when covers arrive. No book: one soft empty cover.
- Picked, the group gets a 2 ring in the action colour, 2 away from it.
- **`LoopJacketChoice`**: two covers, the name in 14 Bold and the count in 13 at the end, at least 50 tall, two to a row (one at large text). Picked, the count becomes a check and the name takes the action colour.
- **`LoopJacketRow`**: three covers, the name in 16 Bold, a line under it ("Genre · 38 books") and a diagonal arrow: it leaves the list you are in. At least 62 tall.
- They only illustrate: the name beside them is what TalkBack reads. Which books a value shows is worked out once per library, away from the main thread, and never blocks a sheet from opening. A cover the Library has not shown yet is fetched when its group comes into view.
