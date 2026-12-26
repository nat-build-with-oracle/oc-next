import OracleCore
import OracleKit
import SwiftUI
import UIKit

/// What SwiftUI cannot say about the bars of the list. The way back from a chat carries the number of chats that wait or are new:
/// the button stays the system's, with its swipe from the left edge and its place at the side of an iPhone Duo. And the search
/// field gets its mark, and its place: one that was at the bottom of a single column first is nowhere when the list comes to stand
/// beside the chat (a Duo that is unfolded), for iOS goes on looking for it down there.
struct BackWord: UIViewControllerRepresentable {
  let nav: Nav
  func makeUIViewController(context: Context) -> Teller { Teller() }
  func updateUIViewController(_ v: Teller, context: Context) {
    v.isBeside = nav.isSplit
    let others = nav.store.chats.values.filter { ($0.needsYou || ($0.unread && !$0.muted)) && $0.id != nav.chat }.count
    v.say(others == 0 ? "" : "\(others)", spoken: others == 0 ? L("กลับไปที่รายชื่อ", "Back to the list") : L("กลับไปที่รายชื่อ \(others) แชทรอคุณหรือมีข้อความใหม่", "Back to the list, \(others) waiting or new"))
  }
  final class Teller: UIViewController {
    var isBeside = false { didSet { if isBeside != oldValue { tell() } } }
    private var word = "", spoken = ""
    override func loadView() { view = UIView(); view.isUserInteractionEnabled = false; view.isHidden = true }
    override func didMove(toParent p: UIViewController?) { super.didMove(toParent: p); tell() }
    override func viewWillAppear(_ animated: Bool) { super.viewWillAppear(animated); tell() }
    func say(_ w: String, spoken s: String) { guard w != word || s != spoken else { return }; word = w; spoken = s; tell() }
    private func tell() {
      // the screen this list is on: the one its navigation stack knows
      var at: UIViewController? = self
      while let v = at, v.navigationController?.viewControllers.contains(v) != true { at = v.parent }
      guard let screen = at else { return }
      let b = UIBarButtonItem(title: word.isEmpty ? nil : word)
      b.accessibilityIdentifier = Mark.back.rawValue
      b.accessibilityLabel = spoken
      screen.navigationItem.backBarButtonItem = b
      screen.navigationItem.searchBarPlacementAllowsToolbarIntegration = !isBeside
      screen.navigationItem.searchController?.searchBar.searchTextField.accessibilityIdentifier = Mark.search.rawValue
    }
  }
}
