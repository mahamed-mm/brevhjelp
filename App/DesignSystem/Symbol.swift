import UIKit

/// The SF Symbols of design-system 5.2. A symbol is always shown with a word.
enum Symbol: String, CaseIterable {
  case docViewfinder = "doc.viewfinder"
  case camera = "camera"
  case docText = "doc.text"
  case docOnDoc = "doc.on.doc"
  case docBadgePlus = "doc.badge.plus"
  case arrowCounterclockwise = "arrow.counterclockwise"
  case lockShield = "lock.shield"
  case iphone = "iphone"
  case paperplane = "paperplane"
  case lockFill = "lock.fill"
  case icloudSlash = "icloud.slash"
  case characterBubble = "character.bubble"
  case calendar = "calendar"
  case calendarBadgeMinus = "calendar.badge.minus"
  case exclamationmarkCircle = "exclamationmark.circle"
  case phoneFill = "phone.fill"
  case arrowUpForwardSquare = "arrow.up.forward.square"
  case questionmarkCircle = "questionmark.circle"
  case checkmarkCircle = "checkmark.circle"
  case checkmark = "checkmark"
  case textQuote = "text.quote"
  case sparkles = "sparkles"
  case clockArrowCirclepath = "clock.arrow.circlepath"
  case gearshape = "gearshape"
  case trash = "trash"
  case stopCircle = "stop.circle"
  case chevronBackward = "chevron.backward"
  case chevronForward = "chevron.forward"
  case switch2 = "switch.2"
  case sunMax = "sun.max"
  case handRaised = "hand.raised"
  case rectangleDashed = "rectangle.dashed"
  case person2 = "person.2"
  case docTextMagnifyingglass = "doc.text.magnifyingglass"
  case wifiSlash = "wifi.slash"
  case exclamationmarkTriangle = "exclamationmark.triangle"
  case buildingColumns = "building.columns"
  case infoCircle = "info.circle"
  case heart = "heart"
  case arrowDownToLine = "arrow.down.to.line"
  case xmark = "xmark"
  case tray = "tray"

  /// The name to draw on this system.
  var name: String {
    Self.resolve(rawValue, fallback: fallback)
  }

  /// The names 5.2 marks "verify", each with the fallback it gives.
  var fallback: String? {
    switch self {
    case .characterBubble: "globe"
    case .arrowUpForwardSquare: "arrow.up.right.square"
    case .textQuote: "quote.opening"
    case .switch2: "togglepower"
    case .rectangleDashed: "viewfinder"
    default: nil
    }
  }

  /// Whether we must mirror it in right-to-left layouts (5.3). The chevrons, `text.quote` and
  /// `arrow.up.forward.square` must mirror too, and the system does that itself.
  var needsMirroring: Bool {
    switch self {
    case .docViewfinder, .docText, .docOnDoc, .docBadgePlus, .docTextMagnifyingglass, .paperplane:
      true
    default: false
    }
  }

  static func resolve(
    _ preferred: String, fallback: String?,
    exists: (String) -> Bool = { UIImage(systemName: $0) != nil }
  ) -> String {
    guard let fallback, !exists(preferred) else { return preferred }
    return fallback
  }
}
