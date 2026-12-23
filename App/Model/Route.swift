import Foundation

/// The screens that stand over the start screen of a stage. The path is never stored.
enum Route: Hashable {
  case cameraDenied
  /// The screens of a letter. `AppModel` takes them from the letter's step.
  case review, redaction, processing, result
  case history
  case saved(UUID)
  case settings, language, support, privacyPolicy, aiInfo, about
}
