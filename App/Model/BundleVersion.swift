import Foundation

extension Bundle {
  /// The version the app was built as, which About shows.
  var shortVersion: String {
    object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
  }
}
