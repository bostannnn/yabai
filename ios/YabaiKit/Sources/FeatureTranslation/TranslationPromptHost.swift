import SwiftUI
@preconcurrency import Translation

private struct TranslationPromptHost: ViewModifier {
  let preparer: SwiftUITranslationModelPreparer
  func body(content: Content) -> some View {
    content.background {
      ZStack {
        if let request = preparer.current {
          Rectangle().opacity(.zero).allowsHitTesting(false).accessibilityHidden(true)
            .translationTask(request.configuration) { session in
              await preparer.run(request.id, session: session)
            }.id(request.id)
        }
      }
      .onAppear { preparer.attach() }
      .onDisappear { preparer.detach() }
      .id(ObjectIdentifier(preparer))
    }
  }
}

extension View {
  public func translationModelPreparer(_ preparer: SwiftUITranslationModelPreparer) -> some View {
    modifier(TranslationPromptHost(preparer: preparer))
  }
}
