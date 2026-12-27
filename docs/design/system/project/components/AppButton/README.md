# AppButton

Use the [Loop actions example](../../../../loop-system/screens/Yabai.html?view=actionsKit&mode=graphite) for action hierarchy and spacing. A primary action has a 52-unit minimum height, pill ends, action fill and matching foreground. Set Manrope at 16 with weight 800. Allow the label and height to grow with text size.

- Among the commands over a tablet's covers (Read, Done) it is as low as they are, 38, with no space of its own above and below the label, and 48 for a finger.
- In a dialog, a panel or a form on a wide window an action is at most 360 wide (`appActionWidth()`) and starts on the text's edge. It fills the width only on Compact.
- A text button under a column of text starts on the text's edge (`appTextButtonOnEdge()`): its words line up, its touch area hangs past them.
- Use one primary action per surface. Place the quiet secondary action directly beneath it in a sheet footer, with a transparent background. A standalone secondary button uses a soft fill.
- Use danger ink for a destructive link and a danger fill for its confirmation. Keep disabled actions visible when their unavailability matters. Preserve the label and announce progress during work.
- The prototype scales a pressed action to 0.962. Respect reduced motion and leave the hit area in place.
