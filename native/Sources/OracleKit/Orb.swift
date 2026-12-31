import ImageIO
import Metal
import OracleCore
import QuartzCore
import SwiftUI

// The voice orb: a ball of dark glass with light flowing in it, a golden rim, and the voice as rays along the inside of the rim. After the orb of Flow OS, drawn anew for the graphics
// chip. It moves while it listens, and a few seconds when one comes to it; then it rests and costs nothing: what moves for ever makes an iPad hot (docs/heat.md)

public struct Orb: View {
  let ear: OrbEar
  public init(ear: OrbEar) { self.ear = ear }
  public var body: some View {
    if OrbInk.shared == nil { Circle().fill(RadialGradient(colors: [Color(red: 0.35, green: 0.48, blue: 0.64), Color(red: 0.04, green: 0.07, blue: 0.12)], center: .center, startRadius: 0, endRadius: 180)).padding(40) }
    // (the state is read here, so that a press wakes the one that rests)
    else { OrbLayer(ear: ear, state: ear.state) }
  }
}

/// the program of the graphics chip: compiled once for a run of the app, out of the words below. (Xcode's own way needs a tool chain that not every Mac has)
@MainActor final class OrbInk {
  static let shared = OrbInk()
  let device: MTLDevice, queue: MTLCommandQueue
  private(set) var pipe: MTLRenderPipelineState?
  private var waits: [() -> Void] = []
  private init?() {
    guard let d = MTLCreateSystemDefaultDevice(), let q = d.makeCommandQueue() else { return nil }
    (device, queue) = (d, q)
    Task {
      do {
        let l = try await d.makeLibrary(source: Self.words, options: nil), p = MTLRenderPipelineDescriptor()
        p.vertexFunction = l.makeFunction(name: "orb_corners"); p.fragmentFunction = l.makeFunction(name: "orb_light")
        p.colorAttachments[0].pixelFormat = .bgra8Unorm
        pipe = try await d.makeRenderPipelineState(descriptor: p)
        waits.forEach { $0() }; waits = []
      } catch { print("ORB \(error)") }
    }
  }
  func ready(_ then: @escaping () -> Void) { if pipe != nil { then() } else { waits.append(then) } }

  struct Now { var size: SIMD2<Float>, phase: Float, level: Float, glow: Float, shape: Float }
  private static let words = """
  #include <metal_stdlib>
  using namespace metal;
  struct Now { float2 size; float phase, level, glow, shape; };
  struct Spot { float4 at [[position]]; };
  vertex Spot orb_corners(uint i [[vertex_id]]) { return { float4(i == 1 ? 3.0 : -1.0, i == 2 ? 3.0 : -1.0, 0, 1) }; }

  static float dice(float2 p) { p = fract(p * float2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
  static float cloud(float2 p) {
    float2 i = floor(p), f = fract(p); f = f * f * (3 - 2 * f);
    return mix(mix(dice(i), dice(i + float2(1, 0)), f.x), mix(dice(i + float2(0, 1)), dice(i + 1), f.x), f.y);
  }
  static float clouds(float2 p) {
    float v = 0, a = 0.5; float2x2 turn = float2x2(0.8, 0.6, -0.6, 0.8);
    for (int i = 0; i < 2; i++) { v += a * cloud(p); p = turn * p * 2.03 + 17.1; a *= 0.42; }
    return v * 1.4;
  }
  constant float3 navy = float3(0.020, 0.040, 0.085), steel = float3(0.27, 0.43, 0.66), cream = float3(1.0, 0.95, 0.80), gold = float3(1.0, 0.77, 0.27);

  fragment float4 orb_light(Spot s [[stage_in]], constant Now &n [[buffer(0)]], constant float *bands [[buffer(1)]]) {
    float2 p = (s.at.xy * 2 - n.size) / min(n.size.x, n.size.y); p.y = -p.y;
    float far = length(p), round = atan2(p.x, -p.y), t = n.phase, px = 2 / min(n.size.x, n.size.y);
    // its edge gives way to the voice
    float edge = 0.70 + 0.035 * n.level + n.shape * n.level * 0.009 * (sin(3 * round + t * 2.1) + 0.7 * sin(5 * round - t * 2.9));
    float d = far - edge;
    float inside = smoothstep(px, -px, d);

    // light that flows, bent by the ball as by a lens
    float2 q = p / edge; float deep = sqrt(max(0.0, 1 - dot(q, q)));
    float2 w = q * (1.55 - 0.55 * deep) * 1.15;
    float2 a = float2(clouds(w + float2(0, t * 0.22)), clouds(w + float2(5.2, 1.3 - t * 0.18)));
    float2 b = float2(clouds(w + 1.9 * a + float2(1.7, 9.2 + t * 0.13)), clouds(w + 1.9 * a + float2(8.3 - t * 0.11, 2.8)));
    float flow = clouds(w + 2.1 * b);
    // (folds of silk: bright where the flow turns, and a thin thread on top of each)
    float fold = 0.5 + 0.5 * sin(flow * 15 + t * 0.5 + 2 * a.x), silk = pow(fold, 3.0), vein = pow(fold, 22.0);
    float3 c = mix(navy, steel, 0.16 + 0.62 * smoothstep(0.15, 0.85, b.x)) * (0.75 + 0.45 * n.glow);
    c += mix(steel, cream, 0.60 + 0.4 * a.y) * silk * (0.20 + 0.42 * n.glow) * (0.30 + 0.70 * deep);
    c += cream * vein * (0.12 + 0.40 * n.glow) * deep;
    c += mix(steel, cream, 0.75) * exp(-3.0 * dot(q, q)) * (0.10 + 0.50 * n.level);
    c *= 0.45 + 0.55 * deep;

    // the voice: low at the foot, high at the top, the same on both sides
    float many = 48, at = abs(round) / M_PI_F * many, one = floor(at), x = at - one;
    float band = min(one / many * 32, 31.0); int k = int(band);
    float loud = mix(bands[k], bands[min(k + 1, 31)], band - k);
    float tall = 0.30 * loud, off = edge - 0.035 - far, wide = (0.5 - abs(x - 0.5)) * M_PI_F / many * far;
    float ray = smoothstep(0, 2 * px, wide - 0.22 * M_PI_F / many * far) * smoothstep(-px, px, off) * smoothstep(0, 0.05, tall - off) * step(0.01, loud);
    c += mix(cream, gold, clamp(1 - off / 0.25, 0.0, 1.0)) * ray * 0.95;

    // the rim, and a light from above on the glass
    float rim = exp(-abs(d + 0.008) * 95) + 0.42 * exp(-abs(d + 0.008) * 24);
    c += gold * rim * (0.62 + 0.75 * n.level) * inside + cream * exp(-abs(d + 0.008) * 190) * (0.35 + 0.65 * n.level) * inside;
    c += cream * 0.06 * smoothstep(0.42, 0.0, length((q - float2(-0.34, 0.52)) * float2(0.8, 1.5)));
    c = 1 - exp(-1.25 * c);

    // what shines beyond it, and ends before the picture does
    float shine = (exp(-max(d, 0.0) * 26) * (0.42 + 0.35 * n.level) + exp(-max(d, 0.0) * 7) * (0.06 + 0.34 * n.level)) * smoothstep(1.0, 0.80, far) * (1 - inside);
    return float4(c * inside + gold * shine, inside + shine * 0.9);
  }
  """
}

/// draws a picture whenever the screen wants one, and stops asking when nothing moves any more
@MainActor final class OrbPainter: NSObject {
  /// so long it moves when one comes to it, and after the last word
  private static let lingers = 6.0
  let layer = CAMetalLayer()
  private let ear: OrbEar, ink = OrbInk.shared
  private var heard = OrbEar.Heard(), phase: Float = 11, awake: Float = 1, last = 0.0, until = 0.0
  /// pictures so far, all orbs together: a check wants to know that a resting one draws none
  private(set) static var drawn = 0
  var rests: (Bool) -> Void = { _ in }
  /// nobody speaks: few pictures are enough until the next sound (ten to fifteen a second, and that sound is seen a twelfth of a second later)
  static let slow = CAFrameRateRange(minimum: 10, maximum: 15, preferred: 12)
  var slows: (Bool) -> Void = { _ in }
  private var isSlow = false
  init(_ ear: OrbEar) {
    self.ear = ear
    super.init()
    layer.device = ink?.device; layer.pixelFormat = .bgra8Unorm; layer.isOpaque = false; layer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
    // (a picture that is wanted when the view changes its size comes together with the rest of the page)
    layer.presentsWithTransaction = false; layer.maximumDrawableCount = 3
  }
  /// less motion: the light gets stronger with the voice, and nothing flows, bends or lingers
  private var isStill: Bool { Motion.isLess || ProcessInfo.processInfo.isLowPowerModeEnabled || Calm.shared.turning == .still }
  func wakes() { isSlow = false; slows(false); until = CACurrentMediaTime() + (isStill ? 0 : Self.lingers); last = 0; ink?.ready { [weak self] in self?.rests(false) } }
  func sized(_ s: CGSize, _ scale: CGFloat) {
    let to = CGSize(width: (s.width * scale).rounded(), height: (s.height * scale).rounded())
    guard to.width > 0, to.height > 0, to != layer.drawableSize else { return }
    layer.contentsScale = scale; layer.drawableSize = to
    ink?.ready { [weak self] in self?.paint() }
  }
  @objc func frame(_ link: CADisplayLink) {
    let now = CACurrentMediaTime(), step = Float(last == 0 ? 1.0 / 60 : min(0.1, now - last)), to = ear.now(now)
    last = now
    // (up at once, down slowly: a voice begins sharply and fades)
    func near(_ a: Float, _ b: Float) -> Float { a + (b - a) * (1 - exp(-step / (b > a ? 0.045 : 0.20))) }
    heard.level = near(heard.level, to.level)
    for i in heard.bands.indices { heard.bands[i] = near(heard.bands[i], to.bands[i]) }
    let isQuiet = ear.state == .listens && ear.quiet(now) > OrbEar.slowsAfter
    if isQuiet != isSlow { isSlow = isQuiet; slows(isQuiet) }
    let moves = ear.state == .listens || now < until
    awake += ((moves ? 1 : 0) - awake) * (1 - exp(-step / 0.7))
    if !isStill { phase += step * awake * (0.55 + 1.9 * heard.level) }
    paint()
    if !moves, awake < 0.01 || isStill, heard.level < 0.004, heard.bands.allSatisfy({ $0 < 0.004 }) { last = 0; rests(true) }
  }
  private func paint() {
    guard let ink, layer.drawableSize.width > 1, let to = layer.nextDrawable(), let all = ink.queue.makeCommandBuffer(), draws(ink, into: to.texture, all) else { return }
    all.present(to); all.commit()
    Self.drawn += 1; Self.shown = self
  }
  private func draws(_ ink: OrbInk, into to: MTLTexture, _ all: MTLCommandBuffer) -> Bool {
    guard let pipe = ink.pipe else { return false }
    let pass = MTLRenderPassDescriptor()
    pass.colorAttachments[0].texture = to; pass.colorAttachments[0].loadAction = .clear; pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0); pass.colorAttachments[0].storeAction = .store
    guard let pen = all.makeRenderCommandEncoder(descriptor: pass) else { return false }
    var n = OrbInk.Now(size: SIMD2(Float(to.width), Float(to.height)), phase: phase, level: heard.level, glow: 0.45 + 0.55 * heard.level, shape: isStill ? 0 : 1)
    pen.setRenderPipelineState(pipe)
    pen.setFragmentBytes(&n, length: MemoryLayout<OrbInk.Now>.stride, index: 0)
    pen.setFragmentBytes(heard.bands, length: MemoryLayout<Float>.stride * heard.bands.count, index: 1)
    pen.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    pen.endEncoding()
    return true
  }
  private static weak var shown: OrbPainter?
  /// what stands on the screen now, once more as a picture: a window that draws itself for a check leaves out whatever the graphics chip has put there
  static func picture() -> CGImage? {
    guard let me = shown, let ink = me.ink else { return nil }
    let w = Int(me.layer.drawableSize.width), h = Int(me.layer.drawableSize.height), d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
    d.usage = [.renderTarget, .shaderRead]; d.storageMode = .shared
    guard let to = ink.device.makeTexture(descriptor: d), let all = ink.queue.makeCommandBuffer(), me.draws(ink, into: to, all) else { return nil }
    all.commit(); all.waitUntilCompleted()
    var bytes = [UInt8](repeating: 0, count: w * h * 4)
    to.getBytes(&bytes, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
    guard let from = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
    return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue), provider: from, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
  }
}
/// for checks: how many pictures it has drawn, and the one that stands there, as a file
@MainActor public enum OrbCount {
  public static var pictures: Int { OrbPainter.drawn }
  public static func save(_ path: String) -> Bool {
    guard let p = OrbPainter.picture(), let to = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, "public.png" as CFString, 1, nil) else { return false }
    CGImageDestinationAddImage(to, p, nil)
    return CGImageDestinationFinalize(to)
  }
}

/// (level and bands come 60 times a second: the painter fetches them, and SwiftUI hears nothing of it)
#if os(macOS)
private struct OrbLayer: NSViewRepresentable {
  let ear: OrbEar, state: OrbEar.State
  func makeNSView(context: Context) -> OrbHost { OrbHost(ear) }
  func updateNSView(_ v: OrbHost, context: Context) { v.now(state) }
}
final class OrbHost: NSView {
  private static let pace = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
  private let painter: OrbPainter
  private var link: CADisplayLink?, state: OrbEar.State?
  init(_ ear: OrbEar) {
    painter = OrbPainter(ear)
    super.init(frame: .zero)
    layer = painter.layer; wantsLayer = true
    painter.rests = { [weak self] in self?.link?.isPaused = $0 }
    painter.slows = { [weak self] in self?.link?.preferredFrameRateRange = $0 ? OrbPainter.slow : Self.pace }
  }
  required init?(coder: NSCoder) { nil }
  func now(_ s: OrbEar.State) { if s != state { state = s; painter.wakes() } }
  override func hitTest(_ p: NSPoint) -> NSView? { nil }
  override func layout() { super.layout(); painter.sized(bounds.size, window?.backingScaleFactor ?? 2) }
  override func viewDidChangeBackingProperties() { super.viewDidChangeBackingProperties(); needsLayout = true }
  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    link?.invalidate(); link = nil
    guard window != nil else { return }
    // (it stands still by itself while nobody can see the view)
    let l = displayLink(target: painter, selector: #selector(OrbPainter.frame)); l.preferredFrameRateRange = Self.pace; l.isPaused = true
    l.add(to: .main, forMode: .common); link = l
    needsLayout = true; painter.wakes()
  }
}
#else
private struct OrbLayer: UIViewRepresentable {
  let ear: OrbEar, state: OrbEar.State
  func makeUIView(context: Context) -> OrbHost { OrbHost(ear) }
  func updateUIView(_ v: OrbHost, context: Context) { v.now(state) }
}
final class OrbHost: UIView {
  private static var pace: CAFrameRateRange { Rings.pace }
  private let painter: OrbPainter
  private var link: CADisplayLink?, state: OrbEar.State?
  init(_ ear: OrbEar) {
    painter = OrbPainter(ear)
    super.init(frame: .zero)
    isUserInteractionEnabled = false
    layer.addSublayer(painter.layer)
    painter.rests = { [weak self] in self?.link?.isPaused = $0 }
    painter.slows = { [weak self] in self?.link?.preferredFrameRateRange = $0 ? OrbPainter.slow : Self.pace }
  }
  required init?(coder: NSCoder) { nil }
  func now(_ s: OrbEar.State) { if s != state { state = s; painter.wakes() } }
  override func layoutSubviews() {
    super.layoutSubviews()
    CATransaction.begin(); CATransaction.setDisableActions(true); painter.layer.frame = bounds; CATransaction.commit()
    painter.sized(bounds.size, traitCollection.displayScale)
  }
  override func didMoveToWindow() {
    super.didMoveToWindow()
    link?.invalidate(); link = nil
    guard window != nil else { return }
    let l = CADisplayLink(target: painter, selector: #selector(OrbPainter.frame)); l.preferredFrameRateRange = Self.pace; l.isPaused = true
    l.add(to: .main, forMode: .common); link = l
    setNeedsLayout(); painter.wakes()
  }
}
#endif
