package com.example.unifiedreader.ui.components

import androidx.compose.ui.graphics.vector.ImageVector

/**
 * The app's icon set by what an icon means, drawn with Loop's glyphs ([LoopIcons]): one rounded
 * stroke on a 24 unit box. Feature code uses these instead of the Material Icons artifacts, so
 * every icon shares one weight and hand. A meaning Loop never draws gets a companion glyph in
 * `docs/design/loop-system/implementation/native-glyphs.cjs`. The iPhone app generates its own set
 * from this file, so a few names here are only drawn there.
 */
object AppIcons {
    val Add: ImageVector get() = LoopIcons.Plus
    val ArrowBack: ImageVector get() = LoopIcons.Left
    val ArrowDownward: ImageVector get() = LoopIcons.DescendN
    val ArrowForward: ImageVector get() = LoopIcons.Next
    val ArrowUpward: ImageVector get() = LoopIcons.RiseN
    val Author: ImageVector get() = LoopIcons.AuthorY
    val Check: ImageVector get() = LoopIcons.Check
    val Checklist: ImageVector get() = LoopIcons.ListsY
    val Clock: ImageVector get() = LoopIcons.ClockY
    val Close: ImageVector get() = LoopIcons.Close
    val Cloud: ImageVector get() = LoopIcons.Cloud
    val CollectionsBookmark: ImageVector get() = LoopIcons.StacksY
    val Date: ImageVector get() = LoopIcons.DateY
    val Delete: ImageVector get() = LoopIcons.TrashN
    val Description: ImageVector get() = LoopIcons.PageY
    val Download: ImageVector get() = LoopIcons.Download
    val DownloadDone: ImageVector get() = LoopIcons.Saved
    val DragHandle: ImageVector get() = LoopIcons.DragN
    val Edit: ImageVector get() = LoopIcons.Pencil
    val ErrorOutline: ImageVector get() = LoopIcons.AlertN
    val FilterList: ImageVector get() = LoopIcons.Filter
    val Folder: ImageVector get() = LoopIcons.LocalY
    val FormatSize: ImageVector get() = LoopIcons.TitleY
    val GridView: ImageVector get() = LoopIcons.Grid
    val HideShelves: ImageVector get() = LoopIcons.HideShelves
    val Highlights: ImageVector get() = LoopIcons.QuoteY
    val History: ImageVector get() = LoopIcons.History
    val Info: ImageVector get() = LoopIcons.InfoN
    val Issues: ImageVector get() = LoopIcons.LayerY
    val Journal: ImageVector get() = LoopIcons.LogY
    val Keep: ImageVector get() = LoopIcons.PinN
    val KeepOff: ImageVector get() = LoopIcons.UnpinN
    val KeyboardArrowDown: ImageVector get() = LoopIcons.Down
    val KeyboardArrowLeft: ImageVector get() = LoopIcons.Left
    val KeyboardArrowRight: ImageVector get() = LoopIcons.Right
    val Lock: ImageVector get() = LoopIcons.LockN
    val Menu: ImageVector get() = LoopIcons.MenuN
    val NotStarted: ImageVector get() = LoopIcons.EmptyRing
    val OnHold: ImageVector get() = LoopIcons.Pause
    val Finished: ImageVector get() = LoopIcons.Finish
    val MenuBook: ImageVector get() = LoopIcons.Book
    val MoreHoriz: ImageVector get() = LoopIcons.ToolbarMore
    val MoreVert: ImageVector get() = LoopIcons.ToolbarMore
    val NavigateBefore: ImageVector get() = LoopIcons.Left
    val NavigateNext: ImageVector get() = LoopIcons.Right
    val OpenInNew: ImageVector get() = LoopIcons.Diagonal
    val Palette: ImageVector get() = LoopIcons.Palette
    val Public: ImageVector get() = LoopIcons.GlobeN
    val Refresh: ImageVector get() = LoopIcons.SyncY
    val Remove: ImageVector get() = LoopIcons.MinusY
    val Search: ImageVector get() = LoopIcons.Search
    val SelectAll: ImageVector get() = LoopIcons.SelectN
    val Sell: ImageVector get() = LoopIcons.TagY
    val Settings: ImageVector get() = LoopIcons.Gear
    val Shelf: ImageVector get() = LoopIcons.ShelfY
    val ShowShelves: ImageVector get() = LoopIcons.ShowShelves
    val Star: ImageVector get() = LoopIcons.FilledStar
    val StarBorder: ImageVector get() = LoopIcons.Star
    val StarHalf: ImageVector get() = LoopIcons.HalfStar
    val Stop: ImageVector get() = LoopIcons.StopY
    val SwapHoriz: ImageVector get() = LoopIcons.Swap
    val SwapVert: ImageVector get() = LoopIcons.Sort
    val TabletAndroid: ImageVector get() = LoopIcons.TabletN
    val Toc: ImageVector get() = LoopIcons.List
    val Translate: ImageVector get() = LoopIcons.TranslateY
    val Tune: ImageVector get() = LoopIcons.RefineY
    val VerticalAlignTop: ImageVector get() = LoopIcons.TopN
    val ViewList: ImageVector get() = LoopIcons.List
    val VisibilityOff: ImageVector get() = LoopIcons.HiddenY
}
