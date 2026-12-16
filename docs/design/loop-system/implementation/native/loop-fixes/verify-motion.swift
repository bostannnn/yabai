// Compare a same-route pair of full-window captures. These rectangles are for the
// phone sizes and test libraries recorded in checks.md. Run from this directory.
import CoreGraphics
import Foundation
import ImageIO

struct Sample {
    let name: String
    let x, y: Range<Int>
    let moving: Bool
}

func pixels(_ path: String, width: Int, height: Int) -> [UInt8] {
    guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
          image.width == width, image.height == height else {
        fatalError("Expected a \\(width) × \\(height) capture at \\(path)")
    }
    var data = [UInt8](repeating: 0, count: width * height * 4)
    data.withUnsafeMutableBytes { raw in
        let context = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    }
    return data
}

func compare(_ prefix: String, width: Int, height: Int, samples: [Sample]) -> Bool {
    let before = pixels(prefix + "-library.png", width: width, height: height)
    let after = pixels(prefix + "-library-later.png", width: width, height: height)
    var ok = true
    for sample in samples {
        var changed = 0, visible = 0
        for y in sample.y {
            for x in sample.x {
                let p = (y * width + x) * 4
                var delta = 0
                for c in 0..<3 {
                    delta = max(delta, abs(Int(before[p+c]) - Int(after[p+c])))
                }
                if delta > 0 { changed += 1 }
                if delta > 4 { visible += 1 }
            }
        }
        let total = sample.x.count * sample.y.count
        // A small isolated change (such as the clock) cannot pass as a moving header.
        let pass = sample.moving ? visible > total / 3 : changed == 0
        print(prefix, sample.name, changed, "of", total, "changed", pass ? "PASS" : "FAIL")
        ok = ok && pass
    }
    return ok
}

let phone = compare("iphone", width: 1206, height: 2622, samples: [
    Sample(name: "toolbar", x: 370..<842, y: 185..<310, moving: true),
    Sample(name: "reading", x: 80..<710, y: 420..<960, moving: true),
    Sample(name: "shelf", x: 148..<350, y: 1250..<1450, moving: false)
])
let android = compare("android", width: 1080, height: 2340, samples: [
    Sample(name: "toolbar", x: 65..<580, y: 220..<315, moving: true),
    Sample(name: "reading", x: 40..<600, y: 400..<805, moving: true),
    Sample(name: "shelf", x: 90..<300, y: 1350..<1500, moving: false)
])
if !phone || !android { exit(1) }
