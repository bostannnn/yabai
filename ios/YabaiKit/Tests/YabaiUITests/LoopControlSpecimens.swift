#if os(iOS) && targetEnvironment(simulator) && LOOP_CONTROL_SPECIMENS
import SwiftUI
import YabaiUI

/// Simulator catalog launched separately from Yabai. Uses the six local Loop
/// sample jackets and production YabaiUI objects. No database or account.
@main private struct LoopControlSpecimens: App {
    var body: some Scene {
        WindowGroup {
            ControlGallery().appTheme(DesignTokens.graphite).preferredColorScheme(.dark)
        }
    }
}

private struct ControlGallery: View {
    @Environment(\.loopColors) private var colors
    @State private var active = true
    @State private var books = true
    @State private var selection = 0
    @State private var genres: Set<String> = ["Mystery"]
    @State private var downloaded = true
    @State private var name = "Weekend reading"
    @State private var notes = ""
    @State private var query = ""
    @State private var added: Set<Int> = [5]
    @State private var presented = false
    private let mode = ProcessInfo.processInfo.arguments.last ?? ""

    var body: some View {
        library
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(colors.background.ignoresSafeArea())
            .blur(radius: presented ? 6 : 0)
            .onAppear { presented = ["actions", "choices", "inputs"].contains(mode) }
            .sheet(isPresented: $presented) {
                VStack(spacing: 0) {
                    let title = mode == "actions" ? "Actions" : mode == "choices" ? "Selections" : "List details"
                    AppPanelHeader(title, onClose: { presented = false })
                    ScrollView {
                        if mode == "actions" { actions }
                        else if mode == "choices" { choices }
                        else { inputs }
                    }
                    VStack(spacing: 0) {
                        if mode == "actions" {
                            primary("Continue reading", .ArrowForward)
                            AppTextButton("Book details") {}
                        } else if mode == "choices" {
                            LoopDoneButton { presented = false }
                        } else {
                            primary("Save changes", .Check)
                        }
                    }.environment(\.appButtonFullWidth, true).padding(.horizontal, 22)
                }
                .padding(.top, 6)
                .presentationDetents([.height(mode == "inputs" ? 730 : 625)])
                .presentationDragIndicator(.visible)
                .presentationBackground(colors.background)
                .appTheme(DesignTokens.graphite)
                .environment(\.loopSheet, true)
            }
    }

    private func primary(_ label: String, _ icon: AppIcons) -> some View {
        AppButton(height: 52, action: { presented = false }) {
            HStack {
                Text(label).loopText(LoopType.action)
                AppIcon(icon, size: AppLayout.fieldIcon)
            }
        }
    }

    private func jacket(_ id: Int) -> some View {
        let source = Bundle.main.url(forResource: "\(id)", withExtension: "jpg")!
        let art = UIImage(contentsOfFile: source.path)!
        return GeometryReader { proxy in
            Image(uiImage: art).resizable().scaledToFill()
                .frame(width: proxy.size.width, height: proxy.size.height).clipped()
                .coverSpine(comic: id == 6)
        }
    }

    private func sample(_ id: Int, _ caption: String) -> some View {
        VStack(spacing: 0) {
            Group {
                if id == 0 {
                    RoundedRectangle(cornerRadius: 8).fill(colors.raised).appSkeletonPulse()
                } else {
                    jacket(id).modifier(LoopJacketMarks(
                        comic: id == 6, downloaded: id == 6, finished: id == 31 || id == 1,
                        rating: id == 1 ? .rating("5", description: "Rated 5") : nil,
                        selection: caption == "Selected" ? true : nil))
                }
            }
            .aspectRatio(2 / 3, contentMode: .fit)
            .overlay(alignment: .bottom) {
                if caption == "Progress" {
                    AppProgressBar(fraction: 0.33, height: LoopReadingLayout.gridTrackHeight).offset(y: 9)
                }
            }
            Text(caption).loopText(LoopReadingLayout.gridTitle).padding(.top, 12)
        }
    }

    private var library: some View {
        VStack(spacing: 19) {
            HStack {
                Text("Library controls").loopText(LoopReadingLayout.catalogHeading)
                Spacer()
            }
            HStack(spacing: 8) {
                AppIconButton(.HideShelves, label: "Hide shelves") {}.modifier(ReadingAction())
                AppIconButton(.Search, label: "Search") {}
                LoopDownloadsButton(activeCount: 0, progress: nil, hasFailed: false) {}.modifier(ReadingAction())
                AppIconButton(.MoreHoriz, label: "More") {}.modifier(ReadingAction())
                AppTonalIconButton(.Close, label: "Close") {}
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 3), spacing: 20) {
                sample(6, "Downloaded")
                sample(31, "Finished")
                sample(5, "Selected")
                sample(1, "Rated")
                sample(5, "Progress")
                sample(0, "Loading")
            }
            HStack {
                AppSegmentedRow {
                    AppSegment("In progress 7", selected: active, loop: false) { active = true }
                    AppSegment("Finished 1", selected: !active, loop: false) { active = false }
                }
                AppTextButton("See all") {}
            }
            HStack {
                Text("All titles").loopText(LoopReadingLayout.catalogHeading)
                Text("36").loopText(LoopType.caption).foregroundStyle(colors.muted)
                Spacer()
                LoopCatalogCommand("Filters", icon: .Tune, count: 0) {}
                LoopCatalogCommand("Last read", icon: .SwapVert) {}
            }
            HStack(spacing: 12) {
                LoopDownloadsButton(activeCount: 2, progress: 0.33, hasFailed: false) {}.modifier(ReadingAction())
                Text("Downloading").loopText(LoopType.caption)
                Spacer()
                LoopDownloadsButton(activeCount: 0, progress: nil, hasFailed: true) {}.modifier(ReadingAction())
                Text("Failed").loopText(LoopType.caption)
            }
        }.padding(.horizontal, 18)
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 16) {
                jacket(5).modifier(LoopJacket(comic: false)).frame(width: 64, height: 96)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Glass Meridian").loopText(LoopType.compactTitle)
                    Text("33% read · EPUB").loopText(LoopType.caption).foregroundStyle(colors.muted)
                }
            }.padding(.vertical, 22)
            Divider()
            AppMenuItem("Add to list", leadingIcon: .ViewList, trailingIcon: .NavigateNext) {}
            Divider()
            AppMenuItem("Downloads", leadingIcon: .Download, trailingIcon: .NavigateNext) {}
            AppTextButton("Remove from device", destructive: true) {}
            Text("Unavailable").loopText(LoopType.section).padding(.top, 18).padding(.bottom, 8)
            AppButton("Sync offline", enabled: false, kind: .tonal, height: 52) {}
                .environment(\.appButtonFullWidth, true)
        }.padding(.horizontal, 22)
    }

    private func layout(_ title: String, _ icon: AppIcons, _ index: Int) -> some View {
        LoopGraphicChoice(title, selected: selection == index, action: { selection = index }) {
            AppIcon(icon, size: AppLayout.fieldIcon)
        }
    }

    private var choices: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 20) {
                LoopViewTab("Books", selected: books) { books = true }
                LoopViewTab("Comics", selected: !books) { books = false }
            }
            Divider()
            Text("Layout").loopText(LoopType.body).foregroundStyle(colors.muted).padding(.top, 18)
            HStack(spacing: 7) {
                layout("Auto", .FormatSize, 0)
                layout("Single", .TabletAndroid, 1)
                layout("Spread", .MenuBook, 2)
            }.padding(.top, 10)
            Text("Genres").loopText(LoopType.section).padding(.top, 20).padding(.bottom, 10)
            ForEach(["Mystery", "Fantasy", "Historical"], id: \.self) { genre in
                let checked = genres.contains(genre)
                HStack {
                    Text(genre).loopText(LoopType.body).foregroundStyle(checked ? colors.action : colors.onBackground)
                    Spacer()
                    LoopCheckButton(checked: checked, label: genre, enabled: true) {
                        if checked { genres.remove(genre) } else { genres.insert(genre) }
                    }
                }.frame(minHeight: 52)
            }
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Keep downloaded").loopText(LoopType.action)
                    Text("For offline reading").loopText(LoopType.caption).foregroundStyle(colors.muted)
                }
                Spacer()
                AppSwitch(checked: downloaded, label: "Keep downloaded") { downloaded = $0 }
            }.padding(.top, 10)
        }.padding(.horizontal, 22)
    }

    private var inputs: some View {
        VStack(alignment: .leading, spacing: 15) {
            LoopNameField("List name", value: $name)
            LoopDescriptionField("Description", value: $notes, placeholder: "Why these books belong together")
            AppSearchField(query: $query, placeholder: "Filter by title", height: 46)
            VStack(spacing: 0) {
                row(5, "Glass Meridian", "J. R. Okafor")
                row(3, "The Salt Orchard", "Ines Marlow")
                row(9, "A Field Guide to Fog", "Mae Blake")
            }.padding(.horizontal, -AppLayout.inset)
        }.padding(.horizontal, 22)
    }

    @ViewBuilder private func row(_ id: Int, _ title: String, _ author: String) -> some View {
        if query.isEmpty || title.localizedCaseInsensitiveContains(query) {
            LoopMembershipRow(title, supporting: author, checked: added.contains(id)) {
                jacket(id).modifier(LoopJacket(comic: false)).frame(width: 44, height: 66)
            } action: {
                if added.contains(id) { added.remove(id) } else { added.insert(id) }
            }
        }
    }
}
#endif
