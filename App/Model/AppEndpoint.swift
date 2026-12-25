import Foundation

/// Where "Send for explanation" goes. Set per configuration in Config/App-*.plist:
/// the loopback mock proxy in Debug, empty in Release.
enum AppEndpoint {
  static func url(from info: [String: Any]) -> URL? {
    guard let value = info["BHExplainEndpoint"] as? String, !value.isEmpty else { return nil }
    return URL(string: value)
  }
}
