import Foundation

/// The other end: this same program, called from a terminal (`desk pin homekeeper@studio`) or by Claude Code as a tool server (`OracleDesk mcp`).
/// It shows no window; it asks the app that is open
enum Tell {
  static let help = """
  desk list                                                   every computer, team and session, as JSON
  desk pin WHO        desk unpin WHO                          keep somebody at the top of the page (WHO: homekeeper, homekeeper@studio, homekeeper@studio/home)
  desk show WHO                                               open the team and mark the session
  desk level computers|teams|sessions|works                   how far everything is unfolded
  desk new --on COMPUTER [--team TEAM] --oracle NAME [--first "WORDS"]     fill in a new session; the person opens it
  desk mcp                                                    the same as tools: claude mcp add desk -- desk mcp
  """
  static var socket: String { ProcessInfo.processInfo.environment["OC_NEXT_DESK_SOCK"] ?? (ProcessInfo.processInfo.environment["OC_NEXT_DATA"] ?? NSHomeDirectory() + "/.config/oc-next") + "/desk.sock" }
  static func ask(_ w: Wish) -> Data {
    var w = w
    w.from = FileManager.default.currentDirectoryPath
    guard let c = Control.line(to: socket) else { return Reply.no("Oracle Desk is not open on this Mac", []).data }
    defer { close(c) }
    Control.write(c, (try? JSONEncoder().encode(w)) ?? Data())
    return Control.read(c) ?? Reply.no("no answer", []).data
  }
  static func run(_ a: [String]) -> Int32 {
    if a.first == "mcp" { serve(); return 0 }
    func value(_ n: String) -> String? { a.firstIndex(of: "--" + n).flatMap { $0 + 1 < a.count ? a[$0 + 1] : nil } }
    let d: Data
    switch (a.first, a.count) {
    case ("list", 1): d = ask(Wish(do: "list"))
    case ("pin", 2), ("unpin", 2), ("show", 2): d = ask(Wish(do: a[0], who: a[1]))
    case ("level", 2): d = ask(Wish(do: "level", level: a[1]))
    case ("new", 2...): d = ask(Wish(do: "new", on: value("on"), team: value("team"), oracle: value("oracle"), first: value("first")))
    default: print(help); return a.isEmpty || a[0] == "help" || a[0] == "--help" ? 0 : 2
    }
    print(String(decoding: d, as: UTF8.self).trimmingCharacters(in: .newlines))
    return String(decoding: d.prefix(9), as: UTF8.self) == "{\"error\":" ? 1 : 0
  }

  // ── a tool server over standard input and output: one JSON-RPC message for each line ──
  private static func tool(_ name: String, _ about: String, _ needs: [String] = [], _ fields: [String: String] = [:]) -> [String: Any] {
    ["name": name, "description": about, "inputSchema": ["type": "object", "properties": fields.mapValues { ["type": "string", "description": $0] }, "required": needs] as [String: Any]]
  }
  private static let who = "whom: homekeeper, homekeeper@studio, homekeeper@studio/home, or the id of a session from desk_list"
  private static var tools: [[String: Any]] { [
    tool("desk_list", "Every computer with its teams (herdr sessions) and sessions: oracle, state (waiting, working, finished, free), what it is about, address, pinned"),
    tool("desk_pin", "Keep a session at the top of Oracle Desk, on the Mac and the iPad", ["who"], ["who": who]),
    tool("desk_unpin", "Take that pin away", ["who"], ["who": who]),
    tool("desk_show", "Point the person to a session: its team opens and it is marked", ["who"], ["who": who]),
    tool("desk_level", "How far everything is unfolded", ["level"], ["level": "computers, teams, sessions; or works: by what one works on, across all computers"]),
    tool("desk_new", "Fill in the page for a new session. The person presses Open, unless they allowed more in the settings", ["on", "oracle"], ["on": "the computer", "team": "the herdr session there", "oracle": "its name or its repo", "first": "its first task"]),
  ] }
  private static func serve() {
    setvbuf(stdout, nil, _IOLBF, 0)
    while let l = readLine() {
      guard let m = try? JSONSerialization.jsonObject(with: Data(l.utf8)) as? [String: Any], let id = m["id"] else { continue }
      let p = m["params"] as? [String: Any] ?? [:]
      var out: [String: Any] = ["jsonrpc": "2.0", "id": id]
      switch m["method"] as? String {
      case "initialize": out["result"] = ["protocolVersion": p["protocolVersion"] as? String ?? "2025-06-18", "capabilities": ["tools": [String: Any]()], "serverInfo": ["name": "oracle-desk", "version": "1"]] as [String: Any]
      case "ping": out["result"] = [String: Any]()
      case "tools/list": out["result"] = ["tools": tools]
      case "tools/call":
        let a = p["arguments"] as? [String: Any] ?? [:], name = p["name"] as? String ?? ""
        func s(_ k: String) -> String? { a[k] as? String }
        if name.hasPrefix("desk_"), tools.contains(where: { $0["name"] as? String == name }) {
          let d = ask(Wish(do: String(name.dropFirst(5)), who: s("who"), level: s("level"), on: s("on"), team: s("team"), oracle: s("oracle"), first: s("first")))
          let said = String(decoding: d, as: UTF8.self).trimmingCharacters(in: .newlines)
          out["result"] = ["content": [["type": "text", "text": said]], "isError": said.hasPrefix("{\"error\":")] as [String: Any]
        } else { out["error"] = ["code": -32602, "message": "no such tool"] as [String: Any] }
      default: out["error"] = ["code": -32601, "message": "not known"] as [String: Any]
      }
      if let d = try? JSONSerialization.data(withJSONObject: out, options: [.withoutEscapingSlashes]) { print(String(decoding: d, as: UTF8.self)) }
    }
  }
}
