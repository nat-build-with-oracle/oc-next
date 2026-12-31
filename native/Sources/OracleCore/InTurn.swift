import Foundation

/// Several at the same time, and never more than so many. Each puts what it found where it belongs by itself (Shelf), and says whether the next one may begin. All that have begun are waited
/// for, also when the caller was cancelled meanwhile.
///
/// It is one place, and only yes or no comes out of the group, for a reason. The optimiser of Swift 6.4.4 spoils groups whose members give back something large (a session, a `Result` with one in
/// it, about 330 bytes): the app ended with "Pure virtual function called" or a bus error, now and then or every time, by how it was written. A debug build of the same is fine, and so was
/// every group with a small result (29 and 31 Dec 2026). A stream in the place of the group is no way out: it ends at once under a caller that was cancelled, with nobody waited for
public func inTurn<T: Sendable>(_ all: [T], most: Int, _ work: @escaping @Sendable (T) async -> Bool) async {
  await withTaskGroup(of: Bool.self) { g in
    var at = 0, goes = true
    while at < min(most, all.count) { let one = all[at]; g.addTask { await work(one) }; at += 1 }
    while let r = await g.next() {
      if !r { goes = false }
      if goes, at < all.count { let one = all[at]; g.addTask { await work(one) }; at += 1 }
    }
  }
}
/// where several at a time put what they found
public final class Shelf<K: Hashable & Sendable, V: Sendable>: @unchecked Sendable {
  private let lock = NSLock()
  private var all: [K: V] = [:]
  public init() {}
  public func put(_ k: K, _ v: V) { lock.withLock { all[k] = v } }
  public var now: [K: V] { lock.withLock { all } }
}
