import Foundation

// What the widget of an oracle's own app shows (Solo.swift). A widget is a program of its own in a closed room: it cannot ask herdr, GitHub or a Mac. So the app writes down what it knows, and the widget reads that
// and says from when it is. On a Mac the two share a folder in ~/.config/oc-next, on an iPad the app group of the two.

public struct GlanceNote: Codable, Equatable, Sendable {
  public enum Mood: String, Codable, Sendable { case needs, works, done, free, asleep }
  public struct Place: Codable, Equatable, Sendable {
    public var title: String, mood: Mood, computer: String
    public init(title: String, mood: Mood, computer: String) { (self.title, self.mood, self.computer) = (title, mood, computer) }
  }
  public var name: String, at: Date, isThai: Bool, places: [Place]
  /// nil: nobody could say
  public var pulls: Int?, issues: Int?, inbox: Int?
  public init(name: String, at: Date, isThai: Bool, places: [Place], pulls: Int? = nil, issues: Int? = nil, inbox: Int? = nil) {
    (self.name, self.at, self.isThai, self.places, self.pulls, self.issues, self.inbox) = (name, at, isThai, places, pulls, issues, inbox)
  }
  public func count(_ m: Mood) -> Int { places.count { $0.mood == m } }
  /// the same but for the time
  public func says(_ o: GlanceNote) -> Bool { var a = self; a.at = o.at; return a == o }

  /// what the app is, for a folder's name: "laris-co/neo-oracle" is laris-co-neo-oracle
  public static func slug(_ solo: String) -> String { String(solo.lowercased().map { $0.isASCII && ($0.isLetter || $0.isNumber) ? $0 : "-" }) }
  /// where it lies. Inside the widget the home folder is that of its closed room, so the real one is asked for
  public static func folder(_ solo: String) -> URL? {
    #if os(macOS)
    guard let p = getpwuid(getuid()), let dir = p.pointee.pw_dir else { return nil }
    return URL(fileURLWithPath: String(cString: dir)).appending(path: ".config/oc-next/glance/\(slug(solo))")
    #else
    return HandedFiles.group?.appending(path: "glance")
    #endif
  }
  public static func read(_ folder: URL) -> GlanceNote? { (try? Data(contentsOf: folder.appending(path: "glance.json"))).flatMap { try? JSONDecoder().decode(GlanceNote.self, from: $0) } }
  public func write(_ folder: URL) throws {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    try JSONEncoder().encode(self).write(to: folder.appending(path: "glance.json"), options: .atomic)
  }
  public static func face(_ folder: URL) -> URL { folder.appending(path: "face.png") }
  /// while the widget is chosen, and before the app was ever open
  public static func sample(_ name: String, isThai: Bool) -> GlanceNote {
    GlanceNote(name: name, at: .now, isThai: isThai, places: [Place(title: isThai ? "รวมสรุปของสัปดาห์" : "The week in one page", mood: .works, computer: ""), Place(title: isThai ? "ตรวจงานที่ส่งมา" : "Reading what came in", mood: .done, computer: "")], pulls: 2, issues: 3, inbox: 1)
  }
}
