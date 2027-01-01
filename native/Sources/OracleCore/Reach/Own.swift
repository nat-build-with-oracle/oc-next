import Foundation

// The list of machines in herdr may hold this very account as well: "kim@localhost" or "kim@studio.example", one line for each herdr session of its own that somebody keeps there. A look at this account tells of
// all its sessions anyway. Asked once more by ssh it costs a login shell each time, and everybody in it was read two or three times (1 Jan 2027: 54 such calls in 40 seconds)

enum Own {
  /// this account on this computer, by another address. nil: its name leads nowhere just now. A port is a door to something else, a box perhaps
  static func isOwn(_ a: Account, user: String = NSUserName(), mine: () -> Set<String> = { addresses() }, leads: (String) -> Set<String> = { resolve($0) }) -> Bool? {
    if a.isHere { return true }
    let p = a.address.split(separator: "@", maxSplits: 1).map(String.init)
    // (a name without a user may be one of ssh's own settings, and those can lead anywhere)
    guard a.port == nil, p.count == 2, p[0] == user else { return false }
    let to = leads(p[1])
    return to.isEmpty ? nil : !to.isDisjoint(with: mine())
  }
  /// every address this computer has now
  static func addresses() -> Set<String> {
    var first: UnsafeMutablePointer<ifaddrs>?, out: Set<String> = []
    guard getifaddrs(&first) == 0 else { return out }
    defer { freeifaddrs(first) }
    var at = first
    while let i = at?.pointee { if let s = i.ifa_addr, let w = words(s, socklen_t(s.pointee.sa_len)) { out.insert(w) }; at = i.ifa_next }
    return out
  }
  static func resolve(_ host: String) -> Set<String> {
    var hints = addrinfo(), first: UnsafeMutablePointer<addrinfo>?, out: Set<String> = []
    hints.ai_socktype = SOCK_STREAM
    guard getaddrinfo(host, "22", &hints, &first) == 0 else { return out }
    defer { freeaddrinfo(first) }
    var at = first
    while let i = at?.pointee { if let s = i.ai_addr, let w = words(s, i.ai_addrlen) { out.insert(w) }; at = i.ai_next }
    return out
  }
  private static func words(_ s: UnsafePointer<sockaddr>, _ long: socklen_t) -> String? {
    guard [AF_INET, AF_INET6].contains(Int32(s.pointee.sa_family)) else { return nil }
    var b = [CChar](repeating: 0, count: Int(NI_MAXHOST))
    guard getnameinfo(s, long, &b, socklen_t(b.count), nil, 0, NI_NUMERICHOST) == 0 else { return nil }
    return String(cString: b).split(separator: "%").first.map(String.init)
  }
  /// which of them are. A name that is slow to answer holds nobody up for long: it is asked again with the next list
  static func among(_ all: [Account]) async -> (own: Set<Account>, other: Set<Account>) {
    let ask = all.filter { isOwn($0, leads: { _ in [] }) == nil }
    guard !ask.isEmpty else { return ([], Set(all)) }
    return await withTaskGroup(of: (Account, Bool?)?.self) { g in
      for a in ask { g.addTask { await withCheckedContinuation { c in let once = Once(c); DispatchQueue.global(qos: .userInitiated).async { once.says((a, isOwn(a))) }; DispatchQueue.global().asyncAfter(deadline: .now() + 2) { once.says((a, nil)) } } } }
      var own: Set<Account> = [], other = Set(all).subtracting(ask)
      for await said in g { if let (a, isMine) = said, let isMine { if isMine { own.insert(a) } else { other.insert(a) } } }
      return (own, other)
    }
  }
  private final class Once: @unchecked Sendable {
    private let lock = NSLock(); private var c: CheckedContinuation<(Account, Bool?)?, Never>?
    init(_ c: CheckedContinuation<(Account, Bool?)?, Never>) { self.c = c }
    func says(_ v: (Account, Bool?)) { lock.lock(); let c = c; self.c = nil; lock.unlock(); c?.resume(returning: v) }
  }
}

/// for a check: what an address is, out of made-up ones
public func ownDoor(_ target: String, user: String, mine: Set<String>, leads: [String: Set<String>]) -> String {
  Own.isOwn(Account(target), user: user, mine: { mine }, leads: { leads[$0] ?? [] }).map { $0 ? "own" : "other" } ?? "unknown"
}
/// for a check: what it is on this computer, for this account
public func ownDoor(_ target: String) -> String { Own.isOwn(Account(target)).map { $0 ? "own" : "other" } ?? "unknown" }
/// for a check: where the herdr sessions of an account stand in a list of machines, and what they are called there
public func linesOf(_ target: String, in list: String, own: Set<String>) -> String {
  guard let l = Reading.lines(Reading.listed(Data(list.utf8)), of: Account(target), own: Set(own.map(Account.init))) else { return "none" }
  return l.sorted { $0.value.at < $1.value.at }.map { "\($0.value.at) \($0.key) “\($0.value.name)”" }.joined(separator: ", ")
}
