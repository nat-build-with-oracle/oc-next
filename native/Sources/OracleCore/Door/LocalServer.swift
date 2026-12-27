#if os(macOS)
import Foundation
import Network
import zlib

/// A very small web server for this computer alone: it listens on 127.0.0.1 and nowhere else, reads GET and POST, and has no files
final class LocalServer: @unchecked Sendable {
  struct Ask: Sendable { var method: String; var path: String; var query: [String: String]; var headers: [String: String]; var body: Data }
  enum Reply: Sendable {
    case data(Int, Data, String)
    /// one JSON value for each line, as they come
    case lines(AsyncStream<Data>)
    static func json<T: Encodable>(_ v: T, _ status: Int = 200) -> Reply { .data(status, (try? JSONEncoder().encode(v)) ?? Data(), "application/json") }
  }
  private let listener: NWListener, reply: @Sendable (Ask) async -> Reply
  private let queue = DispatchQueue(label: "oc-next.door")
  private let lock = NSLock()
  private var open: [ObjectIdentifier: NWConnection] = [:]

  init(port: UInt16, state: @escaping @Sendable (NWListener.State) -> Void, reply: @escaping @Sendable (Ask) async -> Reply) throws {
    let p = NWParameters.tcp
    p.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: port)!)
    listener = try NWListener(using: p)
    self.reply = reply
    listener.stateUpdateHandler = state
    listener.newConnectionHandler = { [weak self] c in
      guard let self else { return c.cancel() }
      // far more than a few devices need
      guard self.lock.withLock({ self.open.count < 64 ? (self.open[ObjectIdentifier(c)] = c) != nil : false }) else { return c.cancel() }
      c.start(queue: self.queue)
      Task { await self.serve(c); c.cancel(); self.lock.withLock { self.open[ObjectIdentifier(c)] = nil } }
    }
    listener.start(queue: queue)
  }
  func stop() { listener.cancel(); for c in lock.withLock({ Array(open.values) }) { c.cancel() } }

  /// several requests may come over one connection, one after the other
  private func serve(_ c: NWConnection) async {
    var rest = Data()
    while let ask = await read(c, &rest) { guard await write(await reply(ask), to: c, zips: ask.headers["accept-encoding"]?.contains("gzip") == true), ask.headers["connection"]?.lowercased() != "close" else { return } }
  }
  private func receive(_ c: NWConnection) async -> Data? {
    await withCheckedContinuation { k in c.receive(minimumIncompleteLength: 1, maximumLength: 256 * 1024) { d, _, _, e in k.resume(returning: e == nil && d?.isEmpty == false ? d : nil) } }
  }
  private func send(_ d: Data, _ c: NWConnection) async -> Bool { await withCheckedContinuation { k in c.send(content: d, completion: .contentProcessed { k.resume(returning: $0 == nil) }) } }

  private func read(_ c: NWConnection, _ rest: inout Data) async -> Ask? {
    let gap = Data("\r\n\r\n".utf8)
    var head: Range<Data.Index>?
    while head == nil {
      head = rest.range(of: gap)
      if head == nil { guard rest.count < 32_000, let more = await receive(c) else { return nil }; rest.append(more) }
    }
    guard let head else { return nil }
    let lines = String(decoding: rest[rest.startIndex..<head.lowerBound], as: UTF8.self).components(separatedBy: "\r\n"), first = lines[0].split(separator: " ")
    guard first.count == 3, let u = URLComponents(string: String(first[1])) else { return nil }
    var headers: [String: String] = [:]
    for l in lines.dropFirst() { if let i = l.firstIndex(of: ":") { headers[l[..<i].lowercased()] = l[l.index(after: i)...].trimmingCharacters(in: .whitespaces) } }
    // the length has to be told: words for a chat are short, and nothing larger comes in
    let length = headers["content-length"].map { Int($0) ?? -1 } ?? 0
    guard (0...2_000_000).contains(length), headers["transfer-encoding"] == nil else { return nil }
    rest = Data(rest[head.upperBound...])
    while rest.count < length { guard let more = await receive(c) else { return nil }; rest.append(more) }
    defer { rest = Data(rest.dropFirst(length)) }
    return Ask(method: String(first[0]), path: u.path, query: Dictionary((u.queryItems ?? []).map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { a, _ in a }), headers: headers, body: Data(rest.prefix(length)))
  }

  private func write(_ r: Reply, to c: NWConnection, zips: Bool) async -> Bool {
    switch r {
    case .data(let status, let d, let type):
      let small = zips && d.count > 1200 ? Self.gzip(d) : nil, d = small ?? d
      let head = "HTTP/1.1 \(status) \(status < 300 ? "OK" : "No")\r\nContent-Type: \(type)\r\nContent-Length: \(d.count)\r\n\(small == nil ? "" : "Content-Encoding: gzip\r\n")Cache-Control: no-store\r\n\r\n"
      return await send(Data(head.utf8) + d, c)
    case .lines(let all):
      guard await send(Data("HTTP/1.1 200 OK\r\nContent-Type: application/x-ndjson\r\nTransfer-Encoding: chunked\r\nCache-Control: no-store\r\n\r\n".utf8), c) else { return false }
      for await d in all { guard await send(Data("\(String(d.count + 1, radix: 16))\r\n".utf8) + d + Data("\n\r\n".utf8), c) else { return false } }
      return await send(Data("0\r\n\r\n".utf8), c)
    }
  }
  static func gzip(_ d: Data) -> Data? {
    var z = z_stream()
    // (16: with the head and the sum of a gzip file)
    guard deflateInit2_(&z, 5, Z_DEFLATED, MAX_WBITS + 16, 8, Z_DEFAULT_STRATEGY, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size)) == Z_OK else { return nil }
    defer { deflateEnd(&z) }
    var out = Data(count: Int(deflateBound(&z, uLong(d.count))))
    let room = out.count
    let ok = d.withUnsafeBytes { from in out.withUnsafeMutableBytes { to in
      z.next_in = UnsafeMutablePointer(mutating: from.bindMemory(to: Bytef.self).baseAddress)
      z.avail_in = uInt(d.count)
      z.next_out = to.bindMemory(to: Bytef.self).baseAddress
      z.avail_out = uInt(room)
      return deflate(&z, Z_FINISH) == Z_STREAM_END
    } }
    return ok ? out.prefix(Int(z.total_out)) : nil
  }
}
#endif
