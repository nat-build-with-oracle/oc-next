import Foundation

/// Words that come from a plugin. What one cannot see is taken out: characters that steer, turn the direction or hide other words
public enum PluginText {
  static func isHidden(_ u: Unicode.Scalar) -> Bool {
    switch u.value {
    case 0x0A: false
    case 0..<0x20, 0x7F..<0xA0, 0x061C, 0x200E, 0x200F, 0x2028...0x202E, 0x2060...0x206F, 0xFEFF, 0xFFF9...0xFFFB, 0xE0000...0xE01EF: true
    default: false
    }
  }
  static func hides(_ s: String) -> Bool { s.unicodeScalars.contains(where: isHidden) }
  /// as long as somebody could mean, with no more marks over one letter than Thai needs, and on one line unless `lines` says more. cut: some of it is gone
  static func clean(_ s: String, most: Int, lines: Int = 1) -> (text: String, cut: Bool) {
    var out = String.UnicodeScalarView(), marks = 0, n = 0, rows = 1, cut = false
    for u in s.unicodeScalars {
      if n == most { cut = true; break }
      if isHidden(u) { if u == "\t" || u == "\r" { out.append(" "); n += 1 }; continue }
      if u == "\n" { if lines == 1 { out.append(" "); n += 1; continue }; rows += 1; if rows > lines { cut = true; break } }
      let isMark = [.nonspacingMark, .enclosingMark].contains(u.properties.generalCategory)
      marks = isMark ? marks + 1 : 0
      if marks > 3 { cut = true; continue }
      out.append(u); n += 1
    }
    return (String(out), cut)
  }
  /// everything in an answer that goes to an agent, the names of fields, too
  static func clean(_ j: JSON) -> JSON {
    switch j {
    case .string(let s): .string(String(String.UnicodeScalarView(s.unicodeScalars.filter { !isHidden($0) || $0 == "\t" })))
    case .array(let a): .array(a.map(clean))
    case .object(let o): .object(Dictionary(o.map { (String(String.UnicodeScalarView($0.key.unicodeScalars.filter { !isHidden($0) })), clean($0.value)) }) { a, _ in a })
    default: j
    }
  }
  /// for a sentence about a mistake
  public static func short(_ s: String, most: Int = 40) -> String { let c = clean(s, most: most); return c.text + (c.cut ? "…" : "") }
}

extension JSON {
  /// deeper than anybody means it. JSONSerialization itself stops at 512
  static let deepest = 64
  struct Odd: Error, CustomStringConvertible { var description: String }
  /// More brackets in each other than anybody means, told by the bytes alone. (Two more than in `read`: around what somebody hands over there is a line of its own)
  static func isDeep(_ d: Data) -> Bool {
    d.withUnsafeBytes { (all: UnsafeRawBufferPointer) in
      var deep = 0, isWord = false, isEscaped = false
      for b in all {
        if isEscaped { isEscaped = false } else if isWord { if b == 0x5C { isEscaped = true } else if b == 0x22 { isWord = false } }
        else if b == 0x22 { isWord = true } else if b == 0x5B || b == 0x7B { deep += 1; if deep > deepest + 2 { return true } } else if b == 0x5D || b == 0x7D { deep -= 1 }
      }
      return false
    }
  }
  /// strict: one value, no NaN, no number that is none
  public static func read(_ d: Data) throws -> JSON {
    let any: Any
    do { any = try JSONSerialization.jsonObject(with: d, options: .fragmentsAllowed) } catch { throw Odd(description: ((error as NSError).userInfo[NSDebugDescriptionErrorKey] as? String) ?? "not readable") }
    return try of(any, 0)
  }
  private static func of(_ a: Any, _ deep: Int) throws -> JSON {
    guard deep < deepest else { throw Odd(description: "deeper than \(deepest) levels") }
    switch a {
    case let s as String: return .string(s)
    case let n as NSNumber:
      if CFGetTypeID(n) == CFBooleanGetTypeID() { return .bool(n.boolValue) }
      guard n.doubleValue.isFinite else { throw Odd(description: "a number that is too large") }
      return .number(n.doubleValue)
    case let l as [Any]: return .array(try l.map { try of($0, deep + 1) })
    case let o as [String: Any]: return .object(try o.mapValues { try of($0, deep + 1) })
    default: return .null
    }
  }
  /// The names in sorted order: the same words are then the same bytes, and the same bytes take the same steps
  public var data: Data {
    let e = JSONEncoder()
    e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    return (try? e.encode(self)) ?? Data("null".utf8)
  }
  public var text: String { String(decoding: data, as: UTF8.self) }
  public var number: Double? { if case .number(let n) = self { return n }; return nil }
  var isNull: Bool { self == .null }
  /// "words", "a list": what was found where something else was wanted
  var kind: String {
    switch self { case .string(let s): "\"\(PluginText.short(s))\""; case .number: line; case .bool: line; case .array: "a list"; case .object: "an object"; case .null: "null" }
  }
}
