import Foundation

/// Several at the same time, and never more than so many. What each of them gave goes to `each` as soon as it is there; when that says false nobody else begins.
///
/// It is one place, and there is no task group in it, for a reason. In the optimised build groups were let go while their tasks were still at it, and the app ended with "Pure virtual function
/// called" (29 and 31 Dec 2026; a debug build of the same is fine). Tasks of their own, which say in a stream when they are through, have nothing that could be let go too early
public func inTurn<T: Sendable, R: Sendable>(_ all: [T], most: Int, isolation: isolated (any Actor)? = #isolation, _ work: @escaping @Sendable (T) async -> R, each: (R) async -> Bool = { _ in true }) async {
  let (done, said) = AsyncStream.makeStream(of: R.self)
  var at = 0, open = 0, goes = true
  while at < min(most, all.count) { let one = all[at]; Task { said.yield(await work(one)) }; (at, open) = (at + 1, open + 1) }
  guard open > 0 else { return }
  for await r in done {
    open -= 1
    if !(await each(r)) { goes = false }
    if goes, at < all.count { let one = all[at]; Task { said.yield(await work(one)) }; (at, open) = (at + 1, open + 1) }
    if open == 0 { break }
  }
}
