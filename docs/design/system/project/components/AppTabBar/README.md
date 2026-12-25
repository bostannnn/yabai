# AppTabBar · phone navigation

Use a floating glass capsule with labelled Library, Lists, Journal and Settings tabs. Place a separate circular Search button beside it, with a spoken label. Show the selected tab with a tinted inset and stronger type. Preserve the active destination when resuming the app.

- **Library scroll.** Hide both surfaces completely when scrolling down through the catalogue. Reveal both on upward scroll and at the top. Ignore small changes of direction. Loop uses 24 px down and 8 px up as review thresholds. Avoid a sudden jump when the dock returns.
- **Interaction.** Keep the dock visible for High Contrast, reduced motion and keyboard navigation. Restore it when focus returns, when switching tabs and when returning to the top. Hide it in the reader and during first launch. Selection actions replace the dock.
- **Glass.** Use native glass where supported, with a legible opaque surface for high contrast and reduced transparency. Content scrolls under the glass. Leave at least 24 units above the expanded dock at the end of the list and keep the last title clear of Back to top.
- **Search.** Preserve each platform’s existing search scope and return path. On iPhone the search-role tab opens the field above the keyboard. On Android Search opens the Library search panel.
- **Where on Android.** Every window under 840 wide and tall enough for it, a tablet held upright included. There is no ☰ beside it.
- **Sources.** Keep source switching in the Library toolbar on both platforms, at the start of the bar. On expanded tablets keep the fixed navigation rail and its original source order. The phone scroll behaviour applies only to the dock.
- **Examples.** See the [interactive Library](../../../../loop-system/screens/Yabai.html?view=library&mode=graphite&os=iOS&size=0) and [Small iPhone grid](../../../../loop-system/screens/Yabai.html?view=small&mode=graphite&os=iOS&size=0).
