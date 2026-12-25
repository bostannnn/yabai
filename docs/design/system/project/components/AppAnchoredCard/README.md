# AppAnchoredCard

A small card that opens at something on the page rather than at an edge: a word you selected in a book (the translation card). The sheets' own surface (Loop's light from the top, the hair edge and the soft cast; a flat raised ground on black and high contrast themes), the theme's card radius, `inset` 20; at most 380 wide, never wider than the window less two gutters.

- Kit: `AppAnchoredCard(anchor, onDismissRequest)`; where it goes is the pure `placeAnchoredCard` (tested).
- **Under the thing, 12 below it**, centred on it; over it when there isn't room below; always inside the gutter. Without an anchor it sits in the middle.
- **Room for what hangs off the thing** (`clearance`): a text selection has handles under it and the system's toolbar over it, so its card opens 24 further from the words below them and 56 further above. The handles stay in reach. On the iPhone the system puts that toolbar on either side, so the card keeps 56 both ways.
- **Beside it on a short window.** A phone on its side has no room under or over a word (less than 240 both ways). There the card opens beside the word, 280 to 380 wide, on the side with more room. A card never covers what it is about.
- **No scrim**: what it points at stays readable. A tap anywhere else or Back closes it.
- **Pass-through** (`dismissOnOutsideTap = false`), for a card that follows something the page owns, like a text selection: touches outside the card go to the page, and the page's own tap closes it. A drag that misses a selection handle, or a long press on another word, then works as on a bare page instead of closing the card.
- Opens with a fade from 0.96 (`AppMotion.spatial`), closes the same way.
- For more than a glance (a passage, a long answer) use the side sheet or the reader's floating panel instead; a card is for a few lines.
