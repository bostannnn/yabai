// Check the English empty-queue screenshots using pixels alone. The XCTest
// walk checks geometry and actions, and the raw clipping audit runs separately.
import Foundation
import Vision

let labels = [
  "Downloads", "Nothing in the queue",
  "Download a book from its details to read it offline.", "Browse library",
]
func missingLabels(in url: URL, level: VNRequestTextRecognitionLevel) throws -> [String] {
  let request = VNRecognizeTextRequest()
  request.recognitionLevel = level
  request.usesLanguageCorrection = false
  request.recognitionLanguages = ["en-US"]
  try VNImageRequestHandler(url: url).perform([request])
  let text = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: " ")
  return labels.filter { !text.contains($0) }
}

var failed = false
for path in CommandLine.arguments.dropFirst() {
  let url = URL(fileURLWithPath: path)
  let missing = try missingLabels(in: url, level: .accurate)
  if missing.isEmpty {
    print(url.lastPathComponent, "All four labels readable")
  } else if try missingLabels(in: url, level: .fast).isEmpty {
    // The alternate recognizer can disambiguate i/l in the word "offline".
    // Require one pass to match all four complete labels without corrections.
    print(url.lastPathComponent, "All four labels readable with alternate recognizer")
  } else {
    print(url.lastPathComponent, "Check manually: \(missing)")
    failed = true
  }
}
if failed || CommandLine.arguments.count == 1 { exit(1) }
