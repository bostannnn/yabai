# AppSwitchRow

A setting with an on/off switch at the end. Use `AppSwitchRow` for the whole row. Supply the title, checked state and row action, with an optional supporting line and leading icon.

- `AppSettingsRow` keeps the surrounding group's or sheet's insets, text styles and minimum height. The trailing slot holds just `AppSwitch`. There is no chevron.
- The row is a button. Leave `onCheckedChange` null when the row handles all taps, as in Check for updates daily. The switch then has no separate touch target or TalkBack action.
- For Hide finished and Keep the next 3 downloaded, pass the switch handler too. The switch keeps its own touch target and announces its checked state. Tapping it calls only that handler. Tapping elsewhere calls `onClick`.
- `enabled` applies to both the row and the switch. The caller supplies the displayed state even when disabled.
