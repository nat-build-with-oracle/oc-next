import OracleCore
import OracleKit
import SwiftUI

// "Share with a friend": what the friend may see, and the link

extension Desk {
  /// the chats that are open to a friend: by this app itself on a Mac, by the Mac's Oracle One for an iPad
  var sharing: (any Sharing)? {
    #if os(macOS)
    (reach as? any Sharing) ?? Boot.shared.sharing
    #else
    reach as? any Sharing
    #endif
  }
}
