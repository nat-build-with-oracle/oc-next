import OracleShare
import WebKit

/// A description of an end, taken apart and put together again out of the lines we know. What names a place in our own network stays at home, and none of theirs is asked for
enum ShareIce {
  static func clean(_ sdp: String) -> String? {
    guard sdp.utf8.count < 8000 else { return nil }
    let known = [#"v=0"#, #"o=- \d+ \d+ IN IP4 127\.0\.0\.1"#, #"s=-"#, #"t=0 0"#, #"a=group:BUNDLE \w+"#, #"a=ice-ufrag:[A-Za-z0-9+/]{4,64}"#, #"a=ice-pwd:[A-Za-z0-9+/]{22,128}"#, #"a=ice-options:trickle"#,
      #"a=fingerprint:sha-256 (?:[0-9A-F]{2}:){31}[0-9A-F]{2}"#, #"a=setup:(?:actpass|active|passive)"#, #"a=mid:\w+"#, #"a=sctp-port:5000"#, #"a=max-message-size:\d+"#].joined(separator: "|")
    var out: [String] = [], n = 0
    for l in sdp.split(whereSeparator: \.isNewline).map(String.init) {
      if l.hasPrefix("a=candidate:") { if n < 8, may(l) { out.append(l); n += 1 } } else if l.hasPrefix("m=application ") { out.append("m=application 9 UDP/DTLS/SCTP webrtc-datachannel") } else if l.hasPrefix("c=") { out.append("c=IN IP4 0.0.0.0") }
      else if l.range(of: "^(?:\(known))$", options: .regularExpression) != nil { out.append(l) }
    }
    return out.contains { $0.hasPrefix("a=fingerprint:") } ? out.joined(separator: "\r\n") + "\r\n" : nil
  }
  /// "a=candidate:1 1 udp 2113937151 1b2c….local 50123 typ host": a made-up name in the same network, or the public address that the router gives out
  static func may(_ l: String) -> Bool {
    let p = l.split(separator: " ").map(String.init)
    guard p.count >= 8, p[2].lowercased() == "udp", p[6] == "typ", let port = Int(p[5]), port > 1023 else { return false }
    if p[7] == "host" { return p[4].wholeMatch(of: /[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}\.local/) != nil }
    return p[7] == "srflx" && isPublic(p[4])
  }
  static func isPublic(_ a: String) -> Bool {
    let q = a.split(separator: ".").compactMap { UInt8($0) }
    if q.count == 4 { switch (q[0], q[1]) { case (0, _), (10, _), (127, _), (169, 254), (192, 168), (224..., _): return false; case (172, 16...31), (100, 64...127): return false; default: return true } }
    let l = a.lowercased(); return l.contains(":") && (l.hasPrefix("2") || l.hasPrefix("3"))
  }
}

/// The line from one device to the other: WebKit's own WebRTC, in a page that nobody sees. So the app brings no library along, and asks for no camera and no microphone. Whatever a stranger's packets do, they do it in WebKit's
/// processes, which can read no file and start no program; what comes out here is pieces that our own seal opens or not
@MainActor public final class ShareDirect: NSObject, ShareStraight, WKScriptMessageHandler, WKNavigationDelegate {
  public let isDirect = true
  public var hears: ((Data) -> Void)?, opens: (() -> Void)?, gone: (() -> Void)?
  private let web: WKWebView
  private var ready: [CheckedContinuation<Void, Never>] = [], isReady = false, has = false, isCut = false
  /// (all: the addresses of this end. The one that the world sees is the last that matters: a quarter of a second later it goes on, and does not wait for ways that lead nowhere)
  private static let page = """
  <!doctype html><meta charset=utf-8><meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline'"><script>'use strict'
  const post = m => webkit.messageHandlers.line.postMessage(m); let pc, ch, over = false
  const to64 = u => { if (u.toBase64) return u.toBase64(); let s = ''; for (const b of u) s += String.fromCharCode(b); return btoa(s) }
  const from64 = s => Uint8Array.fromBase64 ? Uint8Array.fromBase64(s) : Uint8Array.from(atob(s), c => c.charCodeAt(0))
  const gone = () => { if (!over) { over = true; post({ k: 'gone' }); try { pc.close() } catch {} } }
  function make(stun) { pc = new RTCPeerConnection({ iceServers: stun ? [{ urls: stun }] : [] }); pc.onconnectionstatechange = () => { if (pc.connectionState === 'failed') gone() }; pc.ondatachannel = gone
    ch = pc.createDataChannel('share', { ordered: true, negotiated: true, id: 0 }); ch.binaryType = 'arraybuffer'; ch.onopen = () => post({ k: 'open' }); ch.onclose = gone
    ch.onmessage = e => e.data instanceof ArrayBuffer && e.data.byteLength <= 16384 ? post({ k: 'piece', d: to64(new Uint8Array(e.data)) }) : gone() }
  const all = () => new Promise(r => { if (pc.iceGatheringState === 'complete') r(); pc.onicecandidate = e => { if (!e.candidate) r(); else if (/ typ srflx /.test(e.candidate.candidate)) setTimeout(r, 250) }; setTimeout(r, 1500) })
  async function offer(stun) { make(stun); await pc.setLocalDescription(); await all(); return pc.localDescription.sdp }
  async function answer(stun, sdp) { make(stun); await pc.setRemoteDescription({ type: 'offer', sdp }); await pc.setLocalDescription(); await all(); return pc.localDescription.sdp }
  async function accept(sdp) { await pc.setRemoteDescription({ type: 'answer', sdp }); return 1 }
  function send(d) { if (ch && ch.readyState === 'open') ch.send(from64(d)) }
  post({ k: 'ready', rtc: typeof RTCPeerConnection })</script>
  """
  public override init() {
    let c = WKWebViewConfiguration()
    c.websiteDataStore = .nonPersistent(); c.preferences.javaScriptCanOpenWindowsAutomatically = false
    // (else the page is put to rest after some seconds, because nobody sees it, and the other one hears nothing any more)
    c.preferences.inactiveSchedulingPolicy = .none
    web = WKWebView(frame: CGRect(x: 0, y: 0, width: 2, height: 2), configuration: c)
    super.init()
    c.userContentController.add(self, name: "line"); web.navigationDelegate = self
    #if os(iOS)
    // (a page that is in no window sleeps there)
    web.alpha = 0.02; web.isUserInteractionEnabled = false; web.accessibilityElementsHidden = true
    UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.addSubview(web)
    #endif
    web.loadHTMLString(Self.page, baseURL: URL(string: "https://share.invalid/")!)
  }
  /// (it goes nowhere else)
  public func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction) async -> WKNavigationActionPolicy { a.request.url?.host() == "share.invalid" && !isReady ? .allow : .cancel }
  /// the system has ended the page's process
  public func webViewWebContentProcessDidTerminate(_ w: WKWebView) { breaks() }
  public func userContentController(_ u: WKUserContentController, didReceive m: WKScriptMessage) {
    guard !isCut, let b = m.body as? [String: Any], let k = b["k"] as? String else { return }
    switch k {
    // (in Lockdown Mode there is no WebRTC: then there is no such way, and everything goes over the server)
    case "ready": (isReady, has) = (true, b["rtc"] as? String == "function"); ready.forEach { $0.resume() }; ready = []
    case "open": opens?()
    case "gone": breaks()
    case "piece": if let s = b["d"] as? String, let d = Data(base64Encoded: s) { hears?(d) }
    default: break
    }
  }
  private func breaks() { guard !isCut else { return }; let g = gone; close(); g?() }
  private func js(_ s: String, _ a: [String: Any]) async -> Any? {
    if !isReady { await withCheckedContinuation { ready.append($0) } }
    return has && !isCut ? try? await web.callAsyncJavaScript(s, arguments: a, contentWorld: .page) : nil
  }
  public func offer(_ stun: String?) async -> String? { (await js("return await offer(s)", ["s": stun ?? ""]) as? String).flatMap(ShareIce.clean) }
  public func answer(_ stun: String?, _ theirs: String) async -> String? { guard let o = ShareIce.clean(theirs) else { return nil }; return (await js("return await answer(s, o)", ["s": stun ?? "", "o": o]) as? String).flatMap(ShareIce.clean) }
  public func accept(_ theirs: String) async { if let a = ShareIce.clean(theirs) { _ = await js("return await accept(a)", ["a": a]) } }
  // (the calls are made in their order and need not wait for each other: pieces that change places open nothing)
  public func send(_ p: Data) { if !isCut { web.callAsyncJavaScript("send(d)", arguments: ["d": p.base64EncodedString()], in: nil, in: .page) { _ in } } }
  public func close() {
    guard !isCut else { return }
    isCut = true; ready.forEach { $0.resume() }; ready = []
    web.configuration.userContentController.removeAllScriptMessageHandlers()
    web.evaluateJavaScript("over = true; try { pc.close() } catch {}; 1") { [web] _, _ in web.removeFromSuperview() }
  }
}
