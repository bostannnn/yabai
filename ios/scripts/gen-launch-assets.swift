#!/usr/bin/env swift
// Run from ios/ with swift scripts/gen-launch-assets.swift [--check]. Requires macOS.
import CoreGraphics
import Foundation
import ImageIO

let ios = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let res = ios.deletingLastPathComponent().appendingPathComponent("app/src/main/res")
let assets = ios.appendingPathComponent("Yabai/Assets.xcassets")
let check = CommandLine.arguments.contains("--check")

struct AssetError: Error, CustomStringConvertible {
  let description: String
  init(_ message: String) { description = message }
}

func xml(_ path: String) throws -> XMLElement {
  let doc = try XMLDocument(contentsOf: res.appendingPathComponent(path))
  guard let root = doc.rootElement() else { throw AssetError("Missing root in \(path)") }
  return root
}

func palette(_ path: String) throws -> [String: String] {
  var colors = [String: String]()
  for color in try xml(path).elements(forName: "color") {
    if let name = color.attribute(forName: "name")?.stringValue { colors[name] = color.stringValue }
  }
  return colors
}

struct RGB {
  let red, green, blue: Int
  init(_ name: String, in colors: [String: String]) throws {
    let value = colors[name] ?? ""
    let hex = value.hasPrefix("@color/") ? colors[String(value.dropFirst(7))] ?? "" : value
    guard hex.count == 7, hex.first == "#", let n = Int(hex.dropFirst(), radix: 16) else {
      throw AssetError("Expected #RRGGBB for \(name)")
    }
    red = n >> 16
    green = (n >> 8) & 255
    blue = n & 255
  }
  func color(_ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(red)/255, green: CGFloat(green)/255, blue: CGFloat(blue)/255, alpha: alpha)
  }
  var components: [String: String] {
    ["red": String(format: "0x%02X", red), "green": String(format: "0x%02X", green),
     "blue": String(format: "0x%02X", blue), "alpha": "1.000"]
  }
}

// Only the commands emitted by gen_launch_splash.py. Fail on new geometry instead of dropping it.
func path(_ data: String) throws -> CGPath {
  let scanner = Scanner(string: data)
  scanner.charactersToBeSkipped = CharacterSet(charactersIn: ", \t\r\n")
  func number() throws -> CGFloat {
    guard let n = scanner.scanDouble() else { throw AssetError("Missing path coordinate") }
    return CGFloat(n)
  }
  func point() throws -> CGPoint { try CGPoint(x: number(), y: number()) }
  let p = CGMutablePath()
  while !scanner.isAtEnd {
    switch scanner.scanCharacter() {
    case "M": try p.move(to: point())
    case "L": try p.addLine(to: point())
    case "Q":
      let control = try point()
      try p.addQuadCurve(to: point(), control: control)
    case "C":
      let first = try point(), second = try point()
      try p.addCurve(to: point(), control1: first, control2: second)
    case "H": try p.addLine(to: CGPoint(x: number(), y: p.currentPoint.y))
    case "V": try p.addLine(to: CGPoint(x: p.currentPoint.x, y: number()))
    case "h": try p.addLine(to: CGPoint(x: p.currentPoint.x + number(), y: p.currentPoint.y))
    case "v": try p.addLine(to: CGPoint(x: p.currentPoint.x, y: p.currentPoint.y + number()))
    case "Z": p.closeSubpath()
    default: throw AssetError("Unsupported path command near \(data[scanner.currentIndex...].prefix(24))")
    }
  }
  return p
}

extension XMLElement {
  func attr(_ key: String) -> String? { attribute(forName: "android:" + key)?.stringValue }
  func number(_ key: String, _ fallback: CGFloat = 0) throws -> CGFloat {
    guard let value = attr(key) else { return fallback }
    guard let n = Double(value) else { throw AssetError("Invalid \(key)") }
    return CGFloat(n)
  }

  func draw(in ctx: CGContext, paper: RGB, mark: RGB) throws {
    func paint(_ kind: String) throws -> CGColor {
      let alpha = try number(kind + "Alpha", 1)
      switch attr(kind + "Color") {
      case "?attr/launchMarkColor": return mark.color(alpha)
      case "?attr/launchPaperColor": return paper.color(alpha)
      case "#00000000": return .clear
      default: throw AssetError("Unknown \(kind) color")
      }
    }
    switch name {
    case "vector", "group":
      ctx.saveGState()
      defer { ctx.restoreGState() }
      let x = try number("pivotX"), y = try number("pivotY")
      try ctx.translateBy(x: x + number("translateX"), y: y + number("translateY"))
      try ctx.rotate(by: number("rotation") * .pi / 180)
      try ctx.scaleBy(x: number("scaleX", 1), y: number("scaleY", 1))
      ctx.translateBy(x: -x, y: -y)
      for case let child as XMLElement in children ?? [] {
        try child.draw(in: ctx, paper: paper, mark: mark)
      }
    case "path", "clip-path":
      guard let data = attr("pathData") else { throw AssetError("Missing pathData") }
      ctx.addPath(try path(data))
      if name == "clip-path" { ctx.clip(); return }
      try ctx.setFillColor(paint("fill"))
      if attr("strokeColor") != nil {
        try ctx.setStrokeColor(paint("stroke"))
        try ctx.setLineWidth(number("strokeWidth"))
        ctx.setLineCap(attr("strokeLineCap") == "round" ? .round : .butt)
        ctx.setLineJoin(attr("strokeLineJoin") == "round" ? .round : .miter)
        ctx.drawPath(using: .fillStroke)
      } else {
        ctx.fillPath()
      }
    default: throw AssetError("Unsupported vector element \(name ?? "?")")
    }
  }
}

func emit(_ file: String, _ data: Data) throws {
  let url = assets.appendingPathComponent(file)
  if check {
    guard try Data(contentsOf: url) == data else { throw AssetError("Stale \(file)") }
  } else {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try data.write(to: url, options: .atomic)
  }
}

func contents(_ folder: String, _ entries: [String: Any] = [:]) throws {
  var json = entries
  json["info"] = ["author": "xcode", "version": 1]
  let data = try JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys])
  try emit(folder + "Contents.json", data + Data([10]))
}

func png(_ file: String, size: Int, opaque: Bool = false, draw: (CGContext) throws -> Void) throws {
  let alpha: CGImageAlphaInfo = opaque ? .noneSkipLast : .premultipliedLast
  let bytes = NSMutableData()
  guard let space = CGColorSpace(name: CGColorSpace.sRGB),
        let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                            space: space, bitmapInfo: alpha.rawValue),
        let dest = CGImageDestinationCreateWithData(bytes, "public.png" as CFString, 1, nil)
  else { throw AssetError("Cannot create \(file)") }
  try draw(ctx)
  guard let image = ctx.makeImage() else { throw AssetError("Cannot render \(file)") }
  CGImageDestinationAddImage(dest, image, nil)
  guard CGImageDestinationFinalize(dest) else { throw AssetError("Cannot encode \(file)") }
  try emit(file, bytes as Data)
}

func launch() throws {
  let vector = try xml("drawable/launch_mark.xml")
  guard vector.attr("viewportWidth") == "288", vector.attr("viewportHeight") == "288" else {
    throw AssetError("Expected a 288 × 288 vector")
  }
  let day = try palette("values/launch_colors.xml")
  let night = try day.merging(palette("values-night/launch_colors.xml")) { _, override in override }
  var images = [[String: Any]](), colors = [[String: Any]]()
  for dark in [false, true] {
    let paper = try RGB("launch_device_background", in: dark ? night : day)
    let mark = try RGB("launch_device_mark", in: dark ? night : day)
    var entry: [String: Any] = ["idiom": "universal"]
    if dark { entry["appearances"] = [["appearance": "luminosity", "value": "dark"]] }
    var color = entry
    color["color"] = ["color-space": "srgb", "components": paper.components]
    colors.append(color)
    for scale in [2, 3] {
      let file = "LaunchMark\(dark ? "-dark" : "")@\(scale)x.png"
      entry["filename"] = file
      entry["scale"] = "\(scale)x"
      images.append(entry)
      try png("LaunchMark.imageset/" + file, size: 288 * scale) { ctx in
        ctx.translateBy(x: 0, y: CGFloat(ctx.height))
        ctx.scaleBy(x: CGFloat(scale), y: -CGFloat(scale))
        ctx.setMiterLimit(4)
        try vector.draw(in: ctx, paper: paper, mark: mark)
      }
    }
  }
  try contents("LaunchMark.imageset/", ["images": images])
  try contents("LaunchBackground.colorset/", ["colors": colors])
}

func icon() throws {
  let url = res.appendingPathComponent("drawable/ic_launcher_foreground.png")
  guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
        let image = CGImageSourceCreateImageAtIndex(source, 0, nil), image.width == 432, image.height == 432
  else { throw AssetError("Expected the 432 × 432 Android foreground") }
  let background = try RGB("ic_launcher_background", in: palette("values/colors.xml"))
  try png("AppIcon.appiconset/AppIcon.png", size: 1024, opaque: true) { ctx in
    ctx.setFillColor(background.color())
    ctx.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))
    // The usual 288 crop cuts off the horns and base (rows 60...371). Allow two pixels for filtering.
    let side: CGFloat = 432 * 1024 / 316
    let inset = (1024 - side) / 2
    ctx.interpolationQuality = .high
    ctx.draw(image, in: CGRect(x: inset, y: inset, width: side, height: side))
  }
  try contents("AppIcon.appiconset/", ["images": [
    ["filename": "AppIcon.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"]
  ]])
}

func verify() throws {
  let file = assets.appendingPathComponent("AppIcon.appiconset/AppIcon.png")
  guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
        let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
        image.width == 1024, image.height == 1024,
        [.none, .noneSkipLast, .noneSkipFirst].contains(image.alphaInfo)
  else { throw AssetError("Expected an opaque 1024 × 1024 icon") }
  let plist = try Data(contentsOf: ios.appendingPathComponent("Yabai/Info.plist"))
  let info = try PropertyListSerialization.propertyList(from: plist, format: nil) as? [String: Any]
  let project = try Data(contentsOf: ios.appendingPathComponent("Yabai.xcodeproj/project.pbxproj"))
  let pbx = try PropertyListSerialization.propertyList(from: project, format: nil) as? [String: Any]
  let objects = pbx?["objects"] as? [String: [String: Any]] ?? [:]
  let configured = objects.values.compactMap { object -> String? in
    guard let settings = object["buildSettings"] as? [String: Any],
          settings["INFOPLIST_FILE"] as? String == "Yabai/Info.plist",
          settings["ASSETCATALOG_COMPILER_APPICON_NAME"] as? String == "AppIcon",
          settings["INFOPLIST_KEY_UILaunchScreen_Generation"] == nil else { return nil }
    return object["name"] as? String
  }
  guard let launch = info?["UILaunchScreen"] as? [String: Any],
        launch["UIColorName"] as? String == "LaunchBackground", launch["UIImageName"] as? String == "LaunchMark",
        launch["UIImageRespectsSafeAreaInsets"] as? Bool == false,
        configured.sorted() == ["Debug", "Release"]
  else { throw AssetError("Check launch screen and icon settings") }
}

do {
  try contents("")
  try launch()
  try icon()
  try verify()
  print(check ? "Launch assets and app settings are current." : "Generated and verified launch assets and AppIcon.")
} catch {
  print("gen-launch-assets failed: \(error)")
  exit(1)
}
