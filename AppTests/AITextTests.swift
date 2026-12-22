import LetterSchema
import Testing

@testable import Brevhjelp

@MainActor
struct AITextTests {
  /// The explanation's language counts, not the app's: the switcher changes only the explanation.
  @Test(arguments: [
    (AppLanguage.so, "[lambar waa la saaray]"), (.nb, "[nummer fjernet]"),
    (.en, "[number removed]"),
  ])
  func theMarkIsInTheLanguageOfTheExplanation(language: AppLanguage, mark: String) {
    for appLanguage in AppLanguage.allCases {
      let l10n = LocalizationController(language: appLanguage)
      func shown(_ text: String) -> String { l10n.aiText(text, in: language) }
      #expect(shown("[number removed]") == mark)
      #expect(shown("Konto [number removed].") == "Konto \(mark).")
      #expect(
        shown("[number removed], [number removed] og\n[number removed]")
          == "\(mark), \(mark) og\n\(mark)")
    }
  }

  @Test(arguments: [
    "", "Du får dagpenger fra 1. desember 2026.", "[number  removed]", "[Number removed]",
    "[number removed", "number removed", "[ID number removed]",
  ])
  func otherTextIsLeftAsItIs(text: String) {
    let l10n = LocalizationController(language: .so)
    #expect(l10n.aiText(text, in: .nb) == text)
  }

  /// A mark that vanished would hide that a number was taken out.
  @Test func theMarkStaysWhenItsTranslationIsMissing() {
    var faults: [L10nKey] = []
    let l10n = LocalizationController(
      language: .so, bundle: { _ in nil }, onFault: { faults.append($0) })
    #expect(l10n.aiText("Konto [number removed].", in: .nb) == "Konto [number removed].")
    #expect(faults == [.resultNumberRemoved])
  }
}
