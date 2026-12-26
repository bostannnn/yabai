#if os(iOS) && targetEnvironment(simulator) && LOOP_CONTROL_SPECIMENS
import SwiftUI
import YabaiUI

/// The simulator-only control host links the same YabaiUI object as Yabai.
/// The mock data and sizing of these review panels never enter the application.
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
    @State private var name = ""
    @State private var notes = ""
    @State private var query = ""
    @State private var added: Set<Int> = [5]
    @State private var presented = true
    private let mode = ProcessInfo.processInfo.arguments.last ?? ""

    var body: some View {
        colors.background.ignoresSafeArea()
            .overlay(alignment: .top) {
                if mode == "marks" { marks } else { library.ignoresSafeArea() }
            }
            .overlay(alignment: .bottom) {
            if mode == "notice" {
                AppToast(message: .init(text: "Library up to date")).padding(.bottom, 110)
            } else if mode == "actions" {
                LoopFlowPanel("Actions", visible: presented, dismiss: close) {
                    actions.frame(minHeight: 426.5, alignment: .top)
                } footer: {
                    VStack(spacing: 0) {
                        LoopFooterButton("Continue reading", icon: "next", action: close)
                        AppButton("Book details", kind: .text, height: 52, action: close)
                    }
                }
            } else if mode.hasPrefix("choices") {
                LoopFlowPanel("Selections", visible: presented, dismiss: close) {
                    choices.frame(minHeight: 486, alignment: .top)
                } footer: { LoopDoneButton(action: close) }
            } else if mode.hasPrefix("inputs") {
                LoopFlowPanel("List details", visible: presented, dismiss: close) {
                    inputs.frame(minHeight: 578, alignment: .top)
                } footer: { LoopFooterButton("Save changes", action: close) }
            }
        }
        .ignoresSafeArea(.container, edges: [.top, .bottom])
        .onAppear {
            if mode == "choicesChanged" {
                books = false
                selection = 2
                downloaded = false
            }
            if mode == "inputsFilled" {
                name = "Weekend reading"
                notes = "Read on the train."
                query = "Glass"
            }
        }
    }

    private func close() { presented = false }

    @ViewBuilder private func jacket(_ id: Int) -> some View {
        if let source = Bundle.main.url(forResource: "\(id)", withExtension: "jpg"),
           let art = UIImage(contentsOfFile: source.path) {
            GeometryReader { proxy in
                Image(uiImage: art).resizable().scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height).clipped()
                    .coverSpine(comic: id == 6)
            }
        } else {
            Text("Missing cover \(id)")
        }
    }

    private func edge(_ artwork: Int, _ label: String, issues: Int? = nil, saved: Bool = false,
                      rated: Bool = true, selection: Bool? = nil) -> some View {
        VStack(spacing: 8) {
            jacket(artwork)
                .modifier(LoopJacketMarks(comic: artwork == 6, downloaded: saved, finished: true,
                                          rating: rated ? .rating("4", description: "Rated 4") : nil,
                                          selection: selection, issueCount: issues))
                .aspectRatio(2 / 3, contentMode: .fit)
            Text(label).loopText(LoopControlType.caption)
        }
    }

    private var marks: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Tiny covers").loopText(LoopControlType.heading)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 4), spacing: 20) {
                edge(6, "3 issues", issues: 3, saved: true)
                edge(5, "Saved", saved: true)
                edge(1, "Rated")
                edge(31, "Finished", rated: false)
                edge(6, "Selected", issues: 3, saved: true, selection: true)
                edge(5, "Available", saved: true, selection: false)
                edge(1, "Selected", selection: true)
                edge(31, "Available", rated: false, selection: false)
            }
            Text("Filter and sort").loopText(LoopControlType.heading)
            LoopCatalogGroup {
                LoopCatalogCommand("Filters", icon: .Tune, count: 2, active: true) {}
                LoopCatalogCommand("Title", icon: .SwapVert, active: true) {}
            }
            Text("Reading and downloads").loopText(LoopControlType.heading)
            AppProgressBar(fraction: 0.33, height: 3, isReadingProgress: true)
            AppProgressBar(fraction: 0.33)
            AppButton(height: 52, action: {}) {
                HStack { AppButtonSpinner(); Text("Syncing").loopText(LoopControlType.action) }
            }
            .environment(\.appButtonFullWidth, true)
            .disabled(true)
        }
        .padding(.horizontal, 18).padding(.top, 70)
    }

    private func sample(_ id: Int, _ caption: String) -> some View {
        VStack(spacing: 9) {
            Group {
                if id == 0 {
                    RoundedRectangle(cornerRadius: 8).fill(colors.soft).appSkeletonPulse()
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
                    AppProgressBar(fraction: 0.33, height: LoopReadingLayout.gridTrackHeight,
                                   isReadingProgress: true).offset(y: 9)
                }
            }
            Text(caption).loopText(LoopReadingLayout.gridTitle)
        }
    }

    private func queue(_ caption: String, _ count: Int, _ progress: Float?, _ failed: Bool) -> some View {
        VStack(spacing: 5) {
            LoopDownloadsButton(activeCount: count, progress: progress, hasFailed: failed) {}
                .modifier(ReadingAction())
            Text(caption).loopText(LoopControlType.caption)
        }.frame(maxWidth: .infinity)
    }

    private var library: some View {
        VStack(spacing: 0) {
            Text("Library controls").loopText(LoopControlType.heading)
                .frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
            HStack(spacing: 6) {
                AppIconButton(.HideShelves, label: "Hide shelves") {}.modifier(ReadingAction(shelf: true))
                AppIconButton(.Search, label: "Search", size: 44, iconSize: 21) {}
                LoopDownloadsButton(activeCount: 0, progress: nil, hasFailed: false) {}.modifier(ReadingAction())
                AppIconButton(.MoreHoriz, label: "More") {}.modifier(ReadingAction())
                LoopRoundButton("close", label: "Close") {}
            }.frame(height: 62)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 3), spacing: 22) {
                sample(6, "Downloaded")
                sample(31, "Finished")
                sample(5, "Selected")
                sample(1, "Rated")
                sample(5, "Progress")
                sample(0, "Loading")
            }.padding(.top, 24)
            HStack {
                LoopShelfSegments {
                    LoopShelfSegment("In progress", count: "7", selected: active) { active = true }
                    LoopShelfSegment("Finished", count: "1", selected: !active) { active = false }
                }
                Spacer()
                AppCoverButton("See all", action: {}) {
                    Text("See all").loopText(LoopReadingLayout.shelfTab).foregroundStyle(colors.muted)
                }
            }.frame(height: 45).padding(.top, 26)
            HStack {
                Text("All titles").loopText(LoopReadingLayout.catalogHeading)
                Text("36").loopText(LoopType.caption).foregroundStyle(colors.muted)
                Spacer()
                LoopCatalogGroup {
                    LoopCatalogCommand("Filters", icon: .Tune, count: 0) {}
                    LoopCatalogCommand("Last read", icon: .SwapVert) {}
                }
            }.frame(height: 45).padding(.top, 16)
            HStack(spacing: 0) {
                queue("Idle", 0, nil, false)
                queue("Active", 2, 0.33, false)
                queue("Unknown", 1, nil, false)
                queue("Failed", 0, nil, true)
                queue("Mixed", 2, 0.33, true)
            }.padding(.top, 6)
        }
        .padding(.horizontal, 18)
        .padding(.top, 38)
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 17) {
                jacket(5).modifier(LoopJacket(comic: false)).frame(width: 63, height: 94.5)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Glass Meridian").loopText(LoopType.compactTitle.adjusted(size: 28, lineHeight: 29.4, weight: 560))
                    Text("33% read · EPUB").loopText(LoopControlType.label.adjusted(weight: 510)).foregroundStyle(colors.muted)
                }
            }.padding(.top, 12).padding(.bottom, 20)
            AppDivider()
            LoopMenuLink("Add to list", key: "list") {}
            AppDivider()
            LoopMenuLink("Downloads", key: "download") {}
            AppButton("Remove from device", kind: .destructiveText, height: 44, horizontalPadding: 0,
                      contentColor: colors.danger) {}
            Text("Unavailable").loopText(LoopType.section).padding(.top, 24).padding(.bottom, 7)
            AppButton("Sync offline", enabled: false, kind: .tonal, height: 52) {}
                .environment(\.appButtonFullWidth, true)
        }
    }

    private var choices: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 20) {
                LoopViewTab("Books", selected: books) { books = true }
                LoopViewTab("Comics", selected: !books) { books = false }
            }.padding(.top, 9)
            Divider()
            Text("Layout").loopText(LoopControlType.hint).foregroundStyle(colors.muted)
                .frame(height: 25).padding(.top, 18)
            LoopPageLayoutChoices([0, 1, 2], selected: selection, label: { ["Auto", "Single", "Spread"][$0] },
                                  glyph: { ["autoY", "singleY", "spreadY"][$0] }) {
                selection = $0
            }.padding(.top, 8)
            Text("Genres").loopText(LoopType.section).padding(.top, 24).padding(.bottom, 7)
            ForEach(["Mystery", "Fantasy", "Historical"], id: \.self) { genre in
                let checked = genres.contains(genre)
                HStack {
                    Text(genre).loopText(LoopControlType.row).foregroundStyle(checked ? colors.action : colors.onBackground)
                    Spacer()
                    LoopCheckButton(checked: checked, label: genre, enabled: true) {
                        if checked { genres.remove(genre) } else { genres.insert(genre) }
                    }.padding(.trailing, -12)
                }.frame(minHeight: 52)
            }
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Keep downloaded").loopText(LoopControlType.row)
                    Text("For offline reading").loopText(LoopControlType.caption).foregroundStyle(colors.muted)
                }
                Spacer()
                AppSwitch(checked: downloaded, label: "Keep downloaded") { downloaded = $0 }
            }.frame(minHeight: 69)
        }
    }

    private var inputs: some View {
        VStack(alignment: .leading, spacing: 18) {
            LoopNameField("List name", value: $name, placeholder: "Weekend reading", focusRequest: mode == "inputsFocus")
            LoopDescriptionField("Description", value: $notes, placeholder: "Why these books belong together")
            AppSearchField(query: $query, placeholder: "Filter by title", contentDescription: "Title")
            VStack(spacing: 0) {
                row(5, "Glass Meridian", "J. R. Okafor")
                row(3, "The Salt Orchard", "Ines Marlow")
                row(9, "A Field Guide to Fog", "Mae Blake")
            }.padding(.horizontal, -AppLayout.inset)
        }.padding(.top, 18)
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
