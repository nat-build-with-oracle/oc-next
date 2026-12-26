import OracleCore
import OracleKit
import SwiftUI

/// Four things about the system's tab bar that SwiftUI has no reliable word for, said to the bar itself. Where it is not found
/// nothing breaks: the badges stay red and the bar stays in sight.
/// - Whether it shows. The rail takes its place in a wide window, the text field inside a chat; `toolbarVisibility` reaches
///   the bar of an iPad only now and then.
/// - The ground behind it all, which shows as a strip under the clock of an iPad.
/// - The colour of its badges. Red says "failed" in this look: what waits is orange, as on the faces, and what runs is blue.
/// - The names a check finds its tabs by. SwiftUI hands them on only after the first change of tabs; here they stand from the start.
struct TabBar: UIViewControllerRepresentable {
  let shows: Bool
  /// anything that makes the bar draw its badges anew
  let after: [Int]
  final class Hand: UIViewController {
    var shows = true
    override func viewDidAppear(_ animated: Bool) { super.viewDidAppear(animated); say() }
    func say() {
      // a moment later: SwiftUI hands new badges to the bar after this view
      Task { [weak self] in
        guard let self, let bar = tabBarController else { return }
        bar.view.backgroundColor = UIColor(T.page)
        // on an iPad the split view of a tab begins under the clock, and what one sees above it is the ground of the tab itself
        parent?.view.backgroundColor = UIColor(T.page)
        if bar.isTabBarHidden == shows { bar.setTabBarHidden(!shows, animated: true) }
        guard let items = bar.tabBar.items, items.count > 2 else { return }
        items[1].badgeColor = UIColor(T.needs)
        items[1].setBadgeTextAttributes([.foregroundColor: UIColor.black], for: .normal)
        items[2].badgeColor = UIColor(T.count)
        for (i, m) in [(1, Mark.needs), (2, .tasks), (3, .settings), (4, .search)] where i < items.count { items[i].accessibilityIdentifier = m.rawValue }
      }
    }
  }
  func makeUIViewController(context: Context) -> Hand { Hand() }
  func updateUIViewController(_ v: Hand, context: Context) { v.shows = shows; v.say() }
}
