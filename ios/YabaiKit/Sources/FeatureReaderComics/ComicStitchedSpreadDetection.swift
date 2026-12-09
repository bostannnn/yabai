import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public let ComicStitchedSpreadOverlap: Float = 1
extension ComicPageSpread {
  public func isLikelyStitchedSpread(loadedImagesByPageId: ModelStringMap<ComicImage>) -> Bool {
    guard pages.count == 2, pages.allSatisfy({ $0.segment == .Full }),
      let l = loadedImagesByPageId[pages[0].spec.id]?.image,
      let r = loadedImagesByPageId[pages[1].spec.id]?.image
    else { return false }
    if Float(abs(l.height - r.height)) > Float(max(l.height, r.height)) * 0.05
      || Float(abs(l.width - r.width)) > Float(max(l.width, r.width)) * 0.05
    {
      return false
    }
    guard let lp = comicPixels(l), let rp = comicPixels(r) else { return false }
    let count = min(24, l.height, r.height)
    if count <= 0 { return false }
    var total: Float = 0
    for i in 0..<count {
      let y = count == 1 ? 0 : Int(Float(i) / Float(count - 1) * Float(min(l.height, r.height) - 1))
      let li = (y * l.width + l.width - 1) * 4
      let ri = y * r.width * 4
      var distance: Float = 0
      for channel in 0..<3 {
        let lv: Float = lp[li + 3] == 0 ? 0 : Float(lp[li + channel]) / Float(lp[li + 3])
        let rv: Float = rp[ri + 3] == 0 ? 0 : Float(rp[ri + channel]) / Float(rp[ri + 3])
        let delta = lv - rv
        distance += delta * delta
      }
      total += sqrt(distance)
    }
    return total / Float(count) <= 0.08
  }
}
func comicPixels(_ image: CGImage) -> [UInt8]? {
  guard let c = comicBitmapContext(width: image.width, height: image.height) else { return nil }
  c.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
  guard let data = c.data else { return nil }
  return Array(
    UnsafeBufferPointer(
      start: data.assumingMemoryBound(to: UInt8.self), count: c.bytesPerRow * c.height))
}
