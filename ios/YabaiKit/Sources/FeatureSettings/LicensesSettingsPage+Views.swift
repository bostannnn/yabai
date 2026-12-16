import CoreModel
import Foundation
import SwiftUI
import YabaiUI

@MainActor @Observable final class NoticesOwner {
  private(set) var notices: ThirdPartyNotices?
  private(set) var blocks: [NoticeBlock] = []

  @concurrent private static func read(_ asset: String) async -> ThirdPartyNotices {
    guard let url = Bundle.module.url(forResource: asset, withExtension: nil),
      let text = try? String(contentsOf: url, encoding: .utf8)
    else { return ThirdPartyNotices(components: [], fullText: []) }
    return parseThirdPartyNotices(text)
  }

  func load(name: String? = nil, asset: String = ThirdPartyNoticesAssetName) async {
    let loaded = await Self.read(asset)
    guard !Task.isCancelled else { return }
    notices = loaded
    if let name { blocks = Self.notice(name, in: loaded) }
  }

  static func notice(_ name: String, in loaded: ThirdPartyNotices) -> [NoticeBlock] {
    guard let component = loaded.components.first(where: { textEquals($0.name, name) })
    else { return [.paragraph("This notice is not bundled in this build.")] }
    // Like the Kotlin page, append the entire shared full-text section.
    return component.paragraphs.map(NoticeBlock.paragraph)
      + (component.includesFullText ? [.rule] + loaded.fullText : [])
  }
}

struct LicensesSettingsPage: View {
  let open: (String) -> Void
  @State private var owner = NoticesOwner()
  var body: some View {
    VStack(spacing: .zero) {
      if let notices = owner.notices {
        ForEach(Array(notices.components.enumerated()), id: \.offset) { index, component in
          if index > 0 { AppDivider() }
          let title = [component.name, component.about.map { "(\($0))" }].compactMap { $0 }.joined(separator: " ")
          AppSettingsRow(title, onClick: { open(component.name) })
        }
        if notices.components.isEmpty { SettingsPageLine("No notices bundled in this build.") }
      }
    }.task { await owner.load() }
  }
}

struct LicenseNoticePage: View {
  let name: String
  @State private var owner = NoticesOwner()
  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.controlInset) {
      if owner.notices != nil {
        LazyVStack(alignment: .leading, spacing: AppLayout.controlInset) {
          ForEach(Array(owner.blocks.enumerated()), id: \.offset) { _, block in
            switch block {
            case .heading(let text): Text(text).loopText(LoopType.synopsis).accessibilityAddTraits(.isHeader)
            case .paragraph(let text): Text(text).loopText(LoopType.body).fixedSize(horizontal: false, vertical: true)
            case .rule: AppDivider().padding(.vertical, AppLayout.smallGap)
            }
          }
        }.padding(.horizontal, AppLayout.headingGap).textSelection(.enabled)
      }
    }.task(id: textKey(name)) { await owner.load(name: name) }
  }
}
