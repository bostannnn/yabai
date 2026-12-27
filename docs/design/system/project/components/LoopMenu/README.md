# LoopMenu

A small menu of choices, one of them picked, under the heading or button that opened it. The library's heading uses it: All books, In progress, Not started, On this device, then the server's own libraries. Loop's scene is [Books that lie on each other](../../../../loop-system/motion/index.html?idea=over) (tap the heading).

- Kit: `LoopMenu(expanded, onDismissRequest)` with `LoopMenuChoice(text, count, selected, enabled)` and `LoopMenuDivider()`; sizes in `LoopMenuDefaults`. After a divider `LoopMenuCheck` is something of its own that is on or off (Hide finished), and `LoopMenuMore` the way to a sheet with more (Cover size and look).
- Sort on a tablet is this menu (decided 2026-12-27): the direction of the picked order stands where a count would ("Last read, Most recent first"), and a second pick turns it round. Under a command its words begin where the command's icon does (`underCommand`), 10 before the button.
- 214 to 320 wide, radius 20, 8 around the rows, 4 under what opened it. The raised surface with a hair edge and a soft shadow; black and High Contrast use their raised ground, a stronger edge and no shadow.
- A row is 48 high with radius 14 and 14 inside: the name at 15 (weight 680), how many it holds in 13 `on-surface-variant` after it, and a check at the end in the action colour for the picked one. The check keeps its place in every row. A long name wraps to two lines, larger text makes the row higher, and a long menu scrolls.
- A choice that holds nothing is at 40% and can't be picked. The picked one always can.
- A hairline separates two kinds of choices.
- TalkBack reads a row as a radio button: "In progress, 8, selected". Back or a tap outside closes the menu and changes nothing.
- iPhone: `LoopMenu(isPresented:choices:)`, the same rows in a system popover, which stays a popover on the phone, finds its own place and adds a small arrow to what opened it. The system's own `Menu` is for actions: it sets its own type and has no place for a count beside a name. VoiceOver reads a row as a button: "In progress, 8, selected" (decided 2026-12-26).
- For actions use `AppMenu`; for more than about ten choices use a sheet.
