import Foundation
import OracleKit
@testable import OracleCore
@testable import OracleShare

/// Where the two meet stands in the link: whoever shares may run a server of their own, and a friend has nothing to set
@MainActor func sites() {
  part("a server of one's own")
  let clock = Clock(), was = ShareLines.site; defer { ShareLines.site = was }
  func share(_ site: String, chat: String = "Solis", host: String = "Nat", friend: String = "Kim") -> ShareHost { ShareLines.site = site; return ShareHost(chat: chat, letters: "So", colour: "#5B6472", host: host, friend: friend, world: Talk(clock).world()) }
  func written(_ l: ShareLink) -> String { String(l.fragment.split(separator: ".")[2]).replacing("-", with: "+").replacing("_", with: "/") }
  func words(_ l: ShareLink) -> String { let s = written(l); return String(decoding: Data(base64Encoded: s + String(repeating: "=", count: (4 - s.count % 4) % 4))!, as: UTF8.self) }
  /// a link that somebody has made up, with this for a site
  func said(_ site: String) -> ShareLink? {
    let bare = "v1." + share(ShareLines.home).link.fragment.split(separator: ".")[1], card = try! JSONSerialization.data(withJSONObject: ["h": "Nat", "c": "Solis", "y": "Kim", "s": site])
    return ShareLink(bare + "." + card.base64EncodedString().replacing("+", with: "-").replacing("/", with: "_").replacing("=", with: ""))
  }
  let usual = share(ShareLines.home).link
  check("the usual server is not named in the link", usual.site == ShareLines.home && !words(usual).contains("\"s\"") && usual.address.hasPrefix("https://desk.buildwithoracle.com/join/#v1."), words(usual))
  let own = share("https://desk.example:8443/").link
  check("one's own is, and both go there", own.site == "https://desk.example:8443" && ShareLink(own.address) == own && own.address.hasPrefix("https://desk.example:8443/join/#v1."), words(own))
  ShareLines.site = ShareLines.home; check("  and stays there, whatever is set afterwards", ShareLink(own.address)?.site == "https://desk.example:8443")
  let same = Set((0..<3000).map { _ in own.fragment }); check("the link reads the same every time", same.count == 1, "\(same.count)")
  let long = share("https://" + String(repeating: "a", count: 192), chat: String(repeating: "น้ำ", count: 60), host: String(repeating: "ก๊", count: 24), friend: String(repeating: "ปู่", count: 24)).link, back = ShareLink("Come! \(long.address) See you")
  check("the longest names and the longest address go through together", back == long && back?.card?.site?.utf8.count == 200, "\(long.address.count) letters")
  let good = ["https://desk.example", "https://desk.example:8443", "https://a", "https://10.0.0.7:8", "http://127.0.0.1:47911", "http://localhost:3", "HTTPS://Desk.Example"]
  for g in good { let l = said(g); check("  \(g)", l?.site == g.lowercased() && l?.card?.host == "Nat") }
  let odd = ["http://desk.example", "http://127.0.0.1.desk.example", "http://localhost.desk.example", "http://127.0.0.1@desk.example", "https://", "https:///x", "https://kim@desk.example", "https://kim:pw@desk.example", "https://@desk.example", "https://desk.example/", "https://desk.example/x", "https://desk.example?x=1", "https://desk.example?", "https://desk.example#x",
    "https://desk.example#", "ftp://desk.example", "file:///etc/passwd", "javascript:alert(1)", "desk.example", "", " https://desk.example", "https://desk.example ", "https://desk.example\n", "https://desk.example\\@other.example", "https://desk%2Fx.example", "https://desk.example%00", "https://desk_.example/..", "https://-desk.example", "https://desk.example.", "https://desk.example:0", "https://desk.example:99999", "https://desk.example:x",
    "https://" + String(repeating: "a", count: 193)]
  let through = odd.filter { said($0).map { $0.site != ShareLines.home || $0.card?.site != nil || $0.card?.host != "Nat" } ?? true }
  check("anything else in a stranger's link: it has no site of its own, and the rest of it stays", through.isEmpty, "\(odd.count) tried\(through.isEmpty ? "" : ", through: \(through)")")
  // somebody has changed the server in a link, and it was opened first: the right one is another invitation, and not the same once more
  ShareLines.site = "https://other.example"; let wrongOne = ShareLink(own.address.replacing(own.fragment.split(separator: ".")[2], with: ""))!, visits = Visits.shared
  visits.opens(wrongOne.fragment); let first = visits.now?.id; visits.opens(own.address); let second = visits.now?.id; visits.opens(own.address)
  check("the same key at another server is another invitation; the very same link is not", first != nil && second != first && visits.now?.id == second && visits.now?.link.site == own.site); visits.closes()
  // what is set here and is no address: nobody goes to the usual server for that, which was not asked for
  let wrong = share("http://studio.example:47911"); check("a wrong address on one's own side: nothing is shared at all", wrong.state == .over("site") && ShareHost(chat: "x", letters: "x", colour: "#000000", host: "Nat", friend: "Kim", world: Talk(clock).world()).state == .over("site"))
}
