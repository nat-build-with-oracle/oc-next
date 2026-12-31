import Foundation

/// Several at the same time, and never more than so many. What each of them gave goes to `each` as soon as it is there; when that says false nobody else begins.
///
/// There is one place for this because of how it has to be written. A group of tasks that is filled up again through a nested function while it is being emptied is let go too early in the
/// optimised build, and the app ends with "Pure virtual function called" (29 and 31 Dec 2026; the same in a debug build is fine). Here the tasks are added in plain sight
public func inTurn<T: Sendable, R: Sendable>(_ all: [T], most: Int, isolation: isolated (any Actor)? = #isolation, _ work: @escaping @Sendable (T) async -> R, each: (R) async -> Bool = { _ in true }) async {
  await withTaskGroup(of: R.self, returning: Void.self, isolation: isolation) { g in
    var at = 0, goes = true
    while at < min(most, all.count) { let one = all[at]; g.addTask { await work(one) }; at += 1 }
    while let r = await g.next() {
      if !(await each(r)) { goes = false }
      if goes, at < all.count { let one = all[at]; g.addTask { await work(one) }; at += 1 }
    }
  }
}
