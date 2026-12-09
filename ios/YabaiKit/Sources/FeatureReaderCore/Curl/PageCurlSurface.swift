import CoreGraphics
import Foundation
import MetalKit
import Observation
import SwiftUI

public struct PageCurlFrames: Hashable, Sendable {
  public let sheetFront: CGImage
  public let sheetBack: CGImage
  public let revealed: CGImage
  public let outside: CGImage
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.sheetFront === rhs.sheetFront && lhs.sheetBack === rhs.sheetBack
      && lhs.revealed === rhs.revealed && lhs.outside === rhs.outside
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(ObjectIdentifier(sheetFront))
    hasher.combine(ObjectIdentifier(sheetBack))
    hasher.combine(ObjectIdentifier(revealed))
    hasher.combine(ObjectIdentifier(outside))
  }
  public init(sheetFront: CGImage, sheetBack: CGImage, revealed: CGImage, outside: CGImage) {
    self.sheetFront = sheetFront
    self.sheetBack = sheetBack
    self.revealed = revealed
    self.outside = outside
  }
}
public func pageCurlFrames(turn: PageCurlTurn, currentPage: CGImage, adjacentPage: CGImage)
  -> PageCurlFrames
{
  let front = turn.sheetIsAdjacentPage ? adjacentPage : currentPage
  return .init(
    sheetFront: front, sheetBack: turn.backIsFacingPage ? adjacentPage : front,
    revealed: turn.sheetIsAdjacentPage ? currentPage : adjacentPage, outside: currentPage)
}
public enum PageCurlEasing: Sendable { case linearOutSlowIn, fastOutSlowIn }
@MainActor @Observable public final class PageCurlState {
  public private(set) var edge: ReaderOffset?
  private let frameClock: any ReaderFrameClock
  public init(frameClock: any ReaderFrameClock = readerUIFrameClock()) {
    self.frameClock = frameClock
  }
  public func snapTo(_ edge: ReaderOffset) { self.edge = edge }
  public func reset() { edge = nil }
  public func animateTo(
    target: ReaderOffset, durationMillis: Int, easing: PageCurlEasing = .linearOutSlowIn
  ) async throws {
    try Task.checkCancellation()
    guard let start = edge else {
      edge = target
      return
    }
    try await animate(durationMillis: durationMillis, easing: easing) {
      start + (target - start) * $0
    }
  }
  public func animateAlong(durationMillis: Int, path: (Float) -> ReaderOffset) async throws {
    try await animate(durationMillis: durationMillis, easing: .fastOutSlowIn, path: path)
  }
  private func animate(durationMillis: Int, easing: PageCurlEasing, path: (Float) -> ReaderOffset)
    async throws
  {
    let start = try await frameClock.nextFrameNanos()
    try Task.checkCancellation()
    edge = path(durationMillis <= 0 ? 1 : 0)
    if durationMillis <= 0 { return }
    while true {
      let now = try await frameClock.nextFrameNanos()
      try Task.checkCancellation()
      let fraction = min(max(Float(now &- start) / (Float(durationMillis) * 1_000_000), 0), 1)
      let eased =
        easing == .fastOutSlowIn
        ? readerFastOutSlowIn(fraction) : readerCubicBezier(fraction, firstX: 0, secondX: 0.2)
      edge = path(eased)
      if fraction >= 1 { return }
    }
  }
}
public let DefaultPageCurlBackTint = ReaderColor(red: 0.965, green: 0.955, blue: 0.94)
/// Layout matches CurlUniforms in the Metal string, including SIMD alignment/padding.
public struct PageCurlUniforms: Equatable, Sendable {
  public var paper: SIMD4<Float>
  public var book: SIMD4<Float>
  public var origin: SIMD2<Float>
  public var dir: SIMD2<Float>
  public var radius: Float
  public var maxRadius: Float
  public var hingeX: Float
  public var backMirrored: Float
  public var backTint: SIMD4<Float>
  /// Canvas units per drawable pixel and frame pixels per canvas unit; set by `render`.
  public var canvasPerTarget: SIMD2<Float> = SIMD2(repeating: 1)
  public var texturePerCanvas: SIMD2<Float> = SIMD2(repeating: 1)
}
public func pageCurlUniforms(
  turn: PageCurlTurn, grab: ReaderOffset, edge: ReaderOffset?,
  backTint: ReaderColor = DefaultPageCurlBackTint
) -> PageCurlUniforms {
  let axis = calculatePageCurlAxis(
    sheet: turn.sheet, grab: grab, edge: edge ?? turn.restingEdge(grab: grab))
  func rect(_ r: ReaderIntRect) -> SIMD4<Float> {
    .init(Float(r.left), Float(r.top), Float(r.right), Float(r.bottom))
  }
  return .init(
    paper: rect(turn.paperBounds), book: rect(turn.bookBounds),
    origin: .init(axis.originX, axis.originY),
    dir: .init(axis.directionX, axis.directionY), radius: axis.radius,
    maxRadius: turn.sheet.width * DefaultPageCurlMaxRadiusFraction, hingeX: turn.sheet.hingeX,
    backMirrored: turn.backIsFacingPage ? 1 : 0,
    backTint: .init(backTint.red, backTint.green, backTint.blue, 1))
}
public enum PageCurlMetalError: Error { case noDevice, missingFunction, allocation, commandFailed }
@MainActor public final class PageCurlMetalRenderer {
  /// Cached once, including a failed compilation. No runtime resource or package resource rule.
  public static let shared: Result<PageCurlMetalRenderer, any Error> = Result {
    try PageCurlMetalRenderer()
  }
  public let device: any MTLDevice
  private let pipeline: any MTLRenderPipelineState
  private let queue: any MTLCommandQueue
  public init(device: (any MTLDevice)? = MTLCreateSystemDefaultDevice()) throws {
    guard let device else { throw PageCurlMetalError.noDevice }
    self.device = device
    let library = try device.makeLibrary(source: PageCurlMetalSource, options: nil)
    guard let vertex = library.makeFunction(name: "pageCurlVertex"),
      let fragment = library.makeFunction(name: "pageCurlFragment")
    else { throw PageCurlMetalError.missingFunction }
    let descriptor = MTLRenderPipelineDescriptor()
    descriptor.vertexFunction = vertex
    descriptor.fragmentFunction = fragment
    descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
    pipeline = try device.makeRenderPipelineState(descriptor: descriptor)
    guard let queue = device.makeCommandQueue() else { throw PageCurlMetalError.allocation }
    self.queue = queue
  }
  public func textures(_ frames: PageCurlFrames) throws -> [any MTLTexture] {
    let loader = MTKTextureLoader(device: device)
    return try [frames.sheetFront, frames.sheetBack, frames.revealed, frames.outside].map {
      try loader.newTexture(
        cgImage: $0, options: [.SRGB: false, .origin: MTKTextureLoader.Origin.topLeft])
    }
  }
  /// Shared by MTKView and the offscreen pixel test. The pass covers outside book as well.
  public func render(
    textures: [any MTLTexture], uniforms: PageCurlUniforms, target: any MTLTexture,
    canvasSize: CGSize? = nil, drawable: (any CAMetalDrawable)? = nil, waitUntilCompleted: Bool = false
  ) throws {
    guard textures.count == 4, let front = textures.first, let command = queue.makeCommandBuffer()
    else { throw PageCurlMetalError.allocation }
    let pass = MTLRenderPassDescriptor()
    pass.colorAttachments[0].texture = target
    pass.colorAttachments[0].loadAction = .dontCare
    pass.colorAttachments[0].storeAction = .store
    guard let encoder = command.makeRenderCommandEncoder(descriptor: pass) else {
      throw PageCurlMetalError.allocation
    }
    encoder.setRenderPipelineState(pipeline)
    var uniforms = uniforms
    // The turn's geometry is in canvas units. Without a canvas size, the canvas is the frames' own pixels.
    let canvas = canvasSize ?? CGSize(width: front.width, height: front.height)
    guard canvas.width > 0, canvas.height > 0 else { throw PageCurlMetalError.allocation }
    let canvasWidth = Float(canvas.width)
    let canvasHeight = Float(canvas.height)
    uniforms.canvasPerTarget = .init(
      canvasWidth / Float(target.width), canvasHeight / Float(target.height))
    uniforms.texturePerCanvas = .init(
      Float(front.width) / canvasWidth, Float(front.height) / canvasHeight)
    encoder.setFragmentBytes(&uniforms, length: MemoryLayout<PageCurlUniforms>.stride, index: 0)
    for (index, texture) in textures.enumerated() {
      encoder.setFragmentTexture(texture, index: index)
    }
    encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    encoder.endEncoding()
    if let drawable { command.present(drawable) }
    command.commit()
    if waitUntilCompleted {
      command.waitUntilCompleted()
      if command.status == .error { throw command.error ?? PageCurlMetalError.commandFailed }
    }
  }
}
@MainActor public func isPageCurlShaderSupported() -> Bool {
  if case .success = PageCurlMetalRenderer.shared { return true }
  return false
}
public struct PageCurlSurface: View {
  let turn: PageCurlTurn
  let grab: ReaderOffset
  let frames: PageCurlFrames
  let state: PageCurlState
  let backTint: ReaderColor
  public init(
    turn: PageCurlTurn, grab: ReaderOffset, frames: PageCurlFrames, state: PageCurlState,
    backTint: ReaderColor = DefaultPageCurlBackTint
  ) {
    self.turn = turn
    self.grab = grab
    self.frames = frames
    self.state = state
    self.backTint = backTint
  }
  public var body: some View {
    if case .success(let renderer) = PageCurlMetalRenderer.shared {
      if !turn.paperBounds.isEmpty && !turn.bookBounds.isEmpty {
        PageCurlMetalView(
          renderer: renderer, frames: frames,
          uniforms: pageCurlUniforms(turn: turn, grab: grab, edge: state.edge, backTint: backTint)
        )
        .allowsHitTesting(false)
      }
    } else {
      Image(decorative: frames.outside, scale: 1).resizable().frame(
        maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading
      ).clipped().allowsHitTesting(false)
    }
  }
}
@MainActor private final class CurlViewCoordinator: NSObject, MTKViewDelegate {
  let renderer: PageCurlMetalRenderer
  var frames: PageCurlFrames?
  var textures: [any MTLTexture] = []
  var uniforms: PageCurlUniforms?
  init(renderer: PageCurlMetalRenderer) { self.renderer = renderer }
  func update(_ frames: PageCurlFrames, uniforms: PageCurlUniforms, view: MTKView) {
    if self.frames?.sheetFront !== frames.sheetFront || self.frames?.sheetBack !== frames.sheetBack
      || self.frames?.revealed !== frames.revealed || self.frames?.outside !== frames.outside
    {
      do {
        textures = try renderer.textures(frames)
        self.frames = frames
      } catch {
        textures = []
        self.frames = nil
      }
    }
    self.uniforms = uniforms
    view.draw()
  }
  func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
  func draw(in view: MTKView) {
    guard let uniforms, let drawable = view.currentDrawable, textures.count == 4 else { return }
    do {
      try renderer.render(
        textures: textures, uniforms: uniforms, target: drawable.texture, canvasSize: view.bounds.size,
        drawable: drawable)
    } catch { /* The next drawable retries; no partial navigation commit is performed here. */  }
  }
  func makeView() -> MTKView {
    let view = MTKView(frame: .zero, device: renderer.device)
    view.colorPixelFormat = .bgra8Unorm
    view.isPaused = true
    view.enableSetNeedsDisplay = false
    view.delegate = self
    return view
  }
}
#if os(iOS)
  private struct PageCurlMetalView: UIViewRepresentable {
    let renderer: PageCurlMetalRenderer
    let frames: PageCurlFrames
    let uniforms: PageCurlUniforms
    func makeCoordinator() -> CurlViewCoordinator { .init(renderer: renderer) }
    func makeUIView(context: Context) -> MTKView { context.coordinator.makeView() }
    func updateUIView(_ view: MTKView, context: Context) {
      context.coordinator.update(frames, uniforms: uniforms, view: view)
    }
  }
#elseif os(macOS)
  private struct PageCurlMetalView: NSViewRepresentable {
    let renderer: PageCurlMetalRenderer
    let frames: PageCurlFrames
    let uniforms: PageCurlUniforms
    func makeCoordinator() -> CurlViewCoordinator { .init(renderer: renderer) }
    func makeNSView(context: Context) -> MTKView { context.coordinator.makeView() }
    func updateNSView(_ view: MTKView, context: Context) {
      context.coordinator.update(frames, uniforms: uniforms, view: view)
    }
  }
#endif
