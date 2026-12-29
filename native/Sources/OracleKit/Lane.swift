import Foundation
import OracleCore

/// a message and its place among its neighbours: what a look needs to group bubbles
public struct LaneRow: Identifiable, Equatable {
  public var id: String { message.id }
  public var message: Message
  /// first and last of a run from one sender: small gaps inside a run, one name and one face for all of it
  public var first: Bool
  public var last: Bool
  /// a time line goes above it (never an invented time)
  public var stamp: Date?
  /// the "new messages" line goes above it
  public var isNew: Bool
  public init(message: Message, first: Bool, last: Bool, stamp: Date?, isNew: Bool) { (self.message, self.first, self.last, self.stamp, self.isNew) = (message, first, last, stamp, isNew) }
}

extension Conversation {
  /// the finished messages, grouped
  public var rows: [LaneRow] {
    var out: [LaneRow] = []
    var before: Message?
    for m in messages {
      let stamp = Say.stamp(m, after: before), isNew = m.id == newFrom
      // a line in between, the steps over an answer, or another sender starts a new run
      let joined = before.map { $0.author == m.author && $0.name == m.name && m.author != .note && m.steps.isEmpty && $0.failure == nil } ?? false
      let first = !joined || stamp != nil || isNew
      if first, !out.isEmpty { out[out.count - 1].last = true }
      out.append(LaneRow(message: m, first: first, last: false, stamp: stamp, isNew: isNew))
      before = m
    }
    if !out.isEmpty { out[out.count - 1].last = true }
    return out
  }
}
