import CoreModel

func epubReaderSubtitle(chapterTitle: String?, author: String?) -> String? {
    let text = [chapterTitle, author].compactMap { $0.map(trimmed) }.filter { !$0.isEmpty }.joined(separator: " · ")
    return text.isEmpty ? nil : text
}
