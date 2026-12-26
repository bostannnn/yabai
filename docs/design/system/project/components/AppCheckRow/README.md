# AppCheckRow

One value of a list you can pick several of: its covers, its name, how many books it has, and a round check at the end. Follow Loop's [long section](../../../../loop-system/screens/Yabai.html?view=filter&mode=graphite) and its [selections](../../../../loop-system/screens/Yabai.html?view=choicesKit&mode=graphite). The whole row is one toggle, and TalkBack hears whether it is on.

- Kit: `AppCheckRow(label, checked, onClick, supporting, share, indent, enabled, found, jackets)`; sizes in `AppCheckRowDefaults`.
- At least 60 tall; the name 16 Bold, two lines at most, in the action colour once picked. The count is 13 `on-surface-variant` before the check. The check is a 24 circle with a 1.5 outline when empty (`emptyRing`: 3:1 on every ground) and an action fill with a 2.7 stroke when picked.
- `jackets` shows the value's own books with `LoopJackets`, 26 wide, three places wide in every row so the names line up. A picked row gets a ring around its covers.
- `share` (0 to 1) lays a soft bar behind the row: how big the value is next to the biggest one in its list. `indent` sets a city 26 in under its country, 52 tall.
- `found` marks the letters a search was after in the action colour.
- A choice that would leave nothing keeps its place at 38% (`AppChoiceDefaults.unavailableAlpha`) and can't be ticked. A ticked one always can be unticked.
