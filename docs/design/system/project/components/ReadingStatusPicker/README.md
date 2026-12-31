# Reading status · Direction B

Chosen 31 December 2026. [Family and Book](../../../../sketches/reading-status/family.html) show the control at both sizes.

- **ReadingStatusGlyph** uses the empty ring for Not started, Book for In progress, Pause for On hold, StopY for Dropped and Finish for Finished. Use the same line drawing in the cover mark, byline, control, choices and filter bands. Keep selection checks separate.
- **ReadingStatusPicker** shows the current value and down arrow. In every menu and sheet row, lead with its glyph at the neighbouring icons' size and inset. For Mixed use Book as the family icon and leave all choices unchecked.
- Open a [LoopMenu](../LoopMenu/README.md) at the control. Each 48-unit row has a leading glyph, name, changed count for a group and a trailing check for the current state. Focus the checked choice when available. Dismiss without changes on Back, Escape or an outside tap. Apply once on selection.
- BookOrbit and Grimmory offer all five states. In progress only resumes books set aside. Hold and Drop preserve the place. Kavita and local files show measured progress and offer only Not started and Finished. Not started resets the place.
- Wait for server acceptance for Hold, Drop and Resume. Keep the old value and show a short error on failure. Set-aside titles leave the pile and its count. Find them in the Library heading menu or Filters.
