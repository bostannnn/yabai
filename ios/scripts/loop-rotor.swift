// Read the temporary rotor title in a portrait QA iPhone screenshot.
import Foundation
import Vision

let request = VNRecognizeTextRequest()
request.recognitionLevel = .accurate
request.regionOfInterest = CGRect(x: 0.29, y: 0.53, width: 0.42, height: 0.09)
do {
  let url = URL(fileURLWithPath: CommandLine.arguments[1])
  try VNImageRequestHandler(url: url).perform([request])
  print(request.results?.compactMap { $0.topCandidates(1).first?.string }.joined(separator: " ") ?? "")
} catch {
  print("Vision could not read the rotor overlay. \(error)")
  exit(1)
}
