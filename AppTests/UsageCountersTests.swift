import Foundation
import LetterPipeline
import LetterSchema
import Testing

@testable import Brevhjelp

@MainActor struct UsageCountersTests {
  typealias Counter = UsageCounters.Counter

  private let test: TestDependencies
  private let counters: UsageCounters

  init() throws {
    let test = try TestDependencies()
    self.test = test
    counters = UsageCounters(defaults: test.defaults) { test.now }
  }

  @Test func countersOnlyGoUp() {
    #expect(counters.total(.scans) == 0)
    counters.add(.scans)
    counters.add(.scans)
    counters.add(.retakes)
    #expect(counters.total(.scans) == 2)
    #expect(counters.total(.retakes) == 1)
    #expect(UsageCounters(defaults: test.defaults) { .now }.total(.scans) == 2)
  }

  @Test func onceMeansOnceForThePhone() {
    counters.addOnce(.languageSelect)
    counters.addOnce(.languageSelect)
    counters.addOnce(.privacyPromise)
    UsageCounters(defaults: test.defaults) { .now }.addOnce(.languageSelect)
    #expect([Counter.languageSelect, .privacyPromise].map(counters.total) == [1, 1])
  }

  /// The three rates of prd.md section 6 that come from an answer, and the two tallies. Nothing
  /// else of the letter is counted.
  @Test(
    arguments: [
      (RunningExample.explanation, [Counter.results, .confidenceHigh, .typeVedtak]),
      (RunningExample.mediumExplanation, [.results, .confidenceMedium, .typeVedtak]),
      (
        RunningExample.with { $0.confidence = .low },
        [.lowConfidenceResults, .confidenceLow, .typeVedtak, .unsure]
      ),
      (
        RunningExample.with { $0.needsHumanHelp = true },
        [.lowConfidenceResults, .confidenceHigh, .typeVedtak, .unsure]
      ),
      (
        RunningExample.with { $0.deadline = nil },
        [.lowConfidenceResults, .confidenceHigh, .typeVedtak, .deadlineMissing]
      ),
      // A letter of this type needs no deadline.
      (RunningExample.informationExplanation, [.results, .confidenceHigh, .typeInformasjon]),
      // The answer could not be read.
      (nil, [.lowConfidenceResults]),
    ] as [(LetterExplanation?, [Counter])])
  func aResultIsCountedByItsEnums(explanation: LetterExplanation?, counted: [Counter]) {
    counters.recordResult(LetterResult(alreadyGuarded: explanation))
    #expect(Set(Counter.allCases.filter { counters.total($0) == 1 }) == Set(counted))
    #expect(test.stored.count == counted.count)
  }

  @Test func everyTypeAndConfidenceHasItsOwnCounter() {
    for type in LetterType.allCases {
      for confidence in Confidence.allCases {
        counters.recordResult(
          LetterResult(
            alreadyGuarded: RunningExample.with {
              $0.letterType = type
              $0.confidence = confidence
            }))
      }
    }
    let types: [Counter] = [
      .typeVedtak, .typeVarsel, .typeKrav, .typeInformasjon, .typeInnkalling, .typeAnnet,
    ]
    #expect(types.map(counters.total) == [3, 3, 3, 3, 3, 3])
    let confidences: [Counter] = [.confidenceHigh, .confidenceMedium, .confidenceLow]
    #expect(confidences.map(counters.total) == [6, 6, 6])
  }

  @Test func eachLanguageHasItsOwnCounter() {
    #expect(
      [AppLanguage.so, .nb, .en].map(Counter.switched) == [
        .switchedToSo, .switchedToNb, .switchedToEn,
      ])
  }

  @Test func promptAtMostWeekly() {
    let hour: TimeInterval = 60 * 60
    let asked = test.now
    #expect(counters.shouldAskUnderstanding)
    counters.recordAsked()
    #expect(!counters.shouldAskUnderstanding)
    test.now = asked + 7 * 24 * hour - hour
    #expect(!counters.shouldAskUnderstanding)
    test.now = asked + 7 * 24 * hour
    #expect(counters.shouldAskUnderstanding)
  }

  /// The three counts; "Not now" is none of them. An answer also starts the week.
  @Test(
    arguments: [
      (UnderstandingPrompt.Answer.yes, Counter.understoodYes), (.partly, .understoodPartly),
      (.no, .understoodNo), (.skip, nil),
    ] as [(UnderstandingPrompt.Answer, Counter?)])
  func anAnswerIsOneCount(answer: UnderstandingPrompt.Answer, counter: Counter?) {
    counters.recordAnswer(answer)
    #expect(!counters.shouldAskUnderstanding)
    #expect(Counter.allCases.filter { counters.total($0) > 0 } == [counter].compactMap(\.self))
    #expect(Counter.allCases.allSatisfy { counters.total($0) <= 1 })
  }

  @Test func onlyTheFirstResultIsTimed() {
    counters.recordFirstResult(seconds: 90)
    counters.recordFirstResult(seconds: 12)
    #expect(test.stored["firstResultSeconds"] as? Double == 90)
  }
}
