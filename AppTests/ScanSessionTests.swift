import Capture
import CoreGraphics
import DocumentText
import ExplainClient
import Foundation
import LetterPipeline
import Observation
import Recognition
import Testing
import os

@testable import Brevhjelp

/// The time limit only ends a test that would wait for ever; nothing is concluded from time.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct ScanSessionTests {
  typealias Step = ScanSession.Step

  private let recognizer = HeldRecognizer()
  private let explainer = HeldExplainer()
  private let unfinished = Unfinished()

  /// The reads and sends that `advance` leaves waiting for `answerAll()`.
  @MainActor private final class Unfinished {
    var tasks: [Task<Void, Never>] = []
  }

  // MARK: The way through

  @Test func happyPath() async throws {
    let session = session()
    #expect(session.step == .scanning)
    session.scanned([page(1), page(2)])
    #expect(session.step == .pages)

    let reading = Task { await session.read() }
    let read = try await recognizer.calls.next()
    #expect(session.step == .reading)
    #expect(read.input.map(\.number) == [1, 2])
    #expect(read.input.map(\.image.width) == [1, 2])
    read.answer(.success(try document([Self.letter, Self.secondPage])))
    await reading.value
    #expect(session.step == .review)
    #expect(session.document?.pageCount == 2)
    #expect(session.readBack?.sender?.value == "NAV")

    session.confirmText()
    #expect(session.step == .redaction)
    let letter = try #require(session.letter)

    let sending = Task { await session.send() }
    let sent = try await explainer.calls.next()
    #expect(session.step == .sending)
    #expect(sent.input.letter.request == letter.request)
    #expect(session.result == nil)
    sent.answer(.success(Self.result))
    await sending.value
    #expect(session.step == .finished)
    #expect(session.result == Self.result)
    #expect(session.failedReads == 0)
  }

  /// What the user sees on the preview is what is sent.
  @Test func theLetterHasNoIDNumber() async throws {
    let session = try await session(in: .redaction)
    let letter = try #require(session.letter)
    #expect(letter.removedCount == 1)
    #expect(letter.text.value.contains("Fødselsnummer: [ID number removed]"))
    let body = try #require(
      try JSONSerialization.jsonObject(with: letter.request.body) as? [String: Any])
    #expect(body["text"] as? String == letter.text.value)
  }

  // MARK: Sending (C-4)

  @Test func nothingIsSentBeforeSend() async throws {
    let session = try await session(in: .review)
    session.confirmText()
    session.backToReview()
    session.confirmText()
    await mainQueueIsEmpty()
    #expect(session.step == .redaction)
    #expect(explainer.calls.count == 0)
    _ = try await send(session, answer: .success(Self.result))
    #expect(explainer.calls.count == 1)
  }

  @Test func doubleTapSendsOnce() async throws {
    let session = try await session(in: .redaction)
    let sending = Task { await session.send() }
    let call = try await explainer.calls.next()
    await session.send()
    #expect(explainer.calls.count == 1)
    call.answer(.success(Self.result))
    await sending.value
    // The second tap may also come when the answer is there.
    await session.send()
    #expect(explainer.calls.count == 1)
    #expect(session.step == .finished)
  }

  @Test func retrySendsIdenticalBytes() async throws {
    let session = try await session(in: .redaction)
    let first = try await send(session, answer: .failure(.service))
    #expect(session.step == .failed)
    let second = try await send(session, answer: .failure(.service))
    let third = try await send(session, answer: .success(Self.result))
    #expect(first.letter.request.body == second.letter.request.body)
    #expect(first.letter.request.body == third.letter.request.body)
    #expect(session.step == .finished)
    #expect(explainer.calls.count == 3)
  }

  @Test func backToTheLetterKeepsTheBytes() async throws {
    let session = try await session(in: .redaction)
    let first = try await send(session, answer: .failure(.service))
    session.backToLetter()
    #expect(session.step == .redaction)
    #expect(session.letter?.request == first.letter.request)
    #expect(explainer.calls.count == 1)
  }

  /// The user did not stop it, so they are told.
  @Test func aSendCancelledByTheSystemIsAFailure() async throws {
    let session = try await session(in: .redaction)
    _ = try await send(session, answer: .failure(.cancelled))
    #expect(session.step == .failed)
    #expect(session.failedSends == 1)
  }

  @available(iOS 26, *)
  @Test func stoppedBeforeItBeganSendsNothing() async throws {
    let session = try await session(in: .redaction)
    // Runs up to the first wait, so the request itself has not begun.
    let sending = Task.immediate { await session.send() }
    #expect(session.step == .sending)
    session.stop()
    await sending.value
    #expect(session.step == .redaction)
    #expect(explainer.calls.count == 0)
    // On the safe side: nobody has to know how far it came.
    #expect(session.mayHaveBeenSent)
  }

  /// Text Review must not say "Nothing has been sent yet." from the first send on (P73).
  @Test func mayHaveBeenSentFromTheFirstSendUntilStartOver() async throws {
    let session = try await session(in: .redaction)
    #expect(!session.mayHaveBeenSent)
    _ = try await send(session, answer: .failure(.service))
    #expect(session.mayHaveBeenSent)
    session.backToLetter()
    session.backToReview()
    #expect(session.step == .review)
    #expect(session.mayHaveBeenSent)
    session.backToPages()
    #expect(session.mayHaveBeenSent)
    try await read(session, [Self.letter])
    session.confirmText()
    _ = try await send(session, answer: .success(Self.result))
    #expect(session.mayHaveBeenSent)
    session.startOver()
    #expect(!session.mayHaveBeenSent)
  }

  /// A view that goes away cancels its tasks. Only `stop()` and `startOver()` end the work.
  @Test func cancellingTheCallerEndsNothing() async throws {
    let session = try await session(in: .pages)
    let reading = Task { await session.read() }
    let read = try await recognizer.calls.next()
    reading.cancel()
    await mainQueueIsEmpty()
    #expect(session.step == .reading)
    read.answer(.success(try document([Self.letter])))
    await reading.value
    #expect(session.step == .review)
    #expect(recognizer.calls.cancelled == 0)

    session.confirmText()
    let sending = Task { await session.send() }
    let sent = try await explainer.calls.next()
    sending.cancel()
    await mainQueueIsEmpty()
    #expect(session.step == .sending)
    sent.answer(.success(Self.result))
    await sending.value
    #expect(session.step == .finished)
    #expect(explainer.calls.cancelled == 0)
  }

  // MARK: Late answers

  @Test func lateAnswerAfterStopIsIgnored() async throws {
    let session = try await session(in: .redaction)
    let sending = Task { await session.send() }
    let call = try await explainer.calls.next()
    session.stop()
    #expect(session.step == .redaction)
    #expect(session.letter?.request == call.input.letter.request)
    call.answer(.success(Self.result))
    await sending.value
    #expect(session.step == .redaction)
    #expect(session.result == nil)
    #expect(explainer.calls.cancelled == 1)
  }

  @Test func lateAnswerDuringTheNextSendIsIgnored() async throws {
    let session = try await session(in: .redaction)
    let stopped = Task { await session.send() }
    let first = try await explainer.calls.next()
    session.stop()
    let sending = Task { await session.send() }
    let second = try await explainer.calls.next()

    first.answer(.success(LetterResult(alreadyGuarded: nil)))
    await stopped.value
    #expect(session.step == .sending)
    #expect(session.result == nil)

    second.answer(.success(Self.result))
    await sending.value
    #expect(session.step == .finished)
    #expect(session.result == Self.result)
  }

  @Test func lateFailureDuringTheNextSendIsIgnored() async throws {
    let session = try await session(in: .redaction)
    let stopped = Task { await session.send() }
    let first = try await explainer.calls.next()
    session.stop()
    let sending = Task { await session.send() }
    let second = try await explainer.calls.next()
    first.answer(.failure(.cancelled))
    await stopped.value
    // A stopped send is not a failed one.
    #expect(session.failedSends == 0)
    #expect(session.step == .sending)
    // The stopped one must not have ended the running one.
    second.answer(.success(Self.result))
    await sending.value
    #expect(session.step == .finished)
    #expect(explainer.calls.cancelled == 1)
  }

  @Test func theAnswerToAnOldLetterIsNeverShownForANewOne() async throws {
    let session = try await session(in: .redaction)
    let old = Task { await session.send() }
    let call = try await explainer.calls.next()
    session.startOver()
    try await advance(session, to: .redaction)
    let new = Task { await session.send() }
    let next = try await explainer.calls.next()
    call.answer(.success(Self.result))
    await old.value
    #expect(session.step == .sending)
    #expect(session.result == nil)
    next.answer(.failure(.service))
    await new.value
    #expect(session.step == .failed)
    #expect(session.result == nil)
  }

  @Test func lateReadAfterStartOverIsIgnored() async throws {
    let session = try await session(in: .pages)
    let old = Task { await session.read() }
    let call = try await recognizer.calls.next()
    session.startOver()
    #expect(session.step == .scanning)
    session.scanned([page(7)])
    let new = Task { await session.read() }
    let next = try await recognizer.calls.next()

    call.answer(.success(try document([Self.letter])))
    await old.value
    #expect(session.step == .reading)
    #expect(session.document == nil)
    #expect(session.pages.map(\.image.width) == [7])

    next.answer(.success(try document([Self.secondPage])))
    await new.value
    #expect(session.document?.joinedText == Self.secondPage)
    #expect(recognizer.calls.cancelled == 1)
  }

  @Test(arguments: [RecognitionFailure.visionFailed, .cancelled])
  func lateReadFailureAfterStartOverIsIgnored(failure: RecognitionFailure) async throws {
    let session = try await session(in: .pages)
    let reading = Task { await session.read() }
    let call = try await recognizer.calls.next()
    session.startOver()
    call.answer(.failure(failure))
    await reading.value
    #expect(session.step == .scanning)
    #expect(session.failedReads == 0)
  }

  // MARK: "Sent" (R14)

  @Test func sentIsShownOnlyWhenTheBodyWasHandedOver() async throws {
    let session = try await session(in: .redaction)
    let sending = Task { await session.send() }
    let first = try await explainer.calls.next()
    await mainQueueIsEmpty()
    #expect(!session.isBodySent)
    try await bodySentChange(in: session) {
      DispatchQueue.global().async { first.input.onBodySent() }
    }
    #expect(session.isBodySent)
    #expect(session.step == .sending)
    first.answer(.failure(.service))
    await sending.value

    // "Try again" is a new send.
    let again = Task { await session.send() }
    let second = try await explainer.calls.next()
    #expect(!session.isBodySent)
    try await bodySentChange(in: session) { second.input.onBodySent() }
    #expect(session.isBodySent)
    second.answer(.success(Self.result))
    await again.value
    #expect(session.isBodySent)
    session.startOver()
    #expect(!session.isBodySent)
  }

  @Test func lateBodySentChangesNothing() async throws {
    // After a failure, and during the next send.
    let session = try await session(in: .redaction)
    let failed = try await send(session, answer: .failure(.service))
    failed.onBodySent()
    await mainQueueIsEmpty()
    #expect(!session.isBodySent)

    let stopped = Task { await session.send() }
    let second = try await explainer.calls.next()
    failed.onBodySent()
    await mainQueueIsEmpty()
    #expect(!session.isBodySent)

    // After a stop, and during the send that follows it.
    session.stop()
    second.input.onBodySent()
    await mainQueueIsEmpty()
    #expect(!session.isBodySent)
    second.answer(.failure(.cancelled))
    await stopped.value
    let sending = Task { await session.send() }
    let third = try await explainer.calls.next()
    second.input.onBodySent()
    await mainQueueIsEmpty()
    #expect(!session.isBodySent)

    // After the answer, and after the letter is gone.
    third.answer(.success(Self.result))
    await sending.value
    third.input.onBodySent()
    await mainQueueIsEmpty()
    #expect(!session.isBodySent)
    session.startOver()
    third.input.onBodySent()
    await mainQueueIsEmpty()
    #expect(!session.isBodySent)
  }

  // MARK: Pages

  @Test func pagesAreAdded() {
    let session = session()
    session.scanned([page(1), page(2)])
    session.scanned([page(3)])
    #expect(session.pages.map(\.image.width) == [1, 2, 3])
    #expect(session.pages.map(\.number) == [1, 2, 3])
  }

  @Test(arguments: [([9], [1, 9, 3]), ([8, 9], [1, 8, 9, 3]), ([], [1, 2, 3])])
  func retakeReplacesInPlace(new: [Int], expected: [Int]) {
    let session = session()
    session.scanned([page(1), page(2), page(3)])
    session.retake(page: 2)
    #expect(session.step == .scanning)
    #expect(session.pages.map(\.image.width) == [1, 2, 3])
    session.scanned(new.map { page($0) })
    #expect(session.step == .pages)
    #expect(session.pages.map(\.image.width) == expected)
    #expect(session.pages.map(\.number) == Array(1...expected.count))
    // Only once: the next page goes to the end.
    session.scanned([page(5)])
    #expect(session.pages.map(\.image.width) == expected + [5])
  }

  /// Every page is a good one, so "Try again" shows them and not a camera that may keep failing.
  @Test func aFailedScannerForgetsThePageToRetake() {
    let session = session()
    session.scanned([page(1), page(2), page(3)])
    session.retake(page: 1)
    session.scannerFailed()
    #expect(session.step == .unreadable)
    #expect(session.unreadablePages.isEmpty)
    session.retryUnreadable()
    #expect(session.step == .pages)
    #expect(session.pages.map(\.image.width) == [1, 2, 3])
    // The next photo is one more page, and takes the place of none.
    session.scanned([page(9)])
    #expect(session.step == .pages)
    #expect(session.pages.map(\.image.width) == [1, 2, 3, 9])
    session.retake(page: 1)
    session.scanned([page(8)])
    #expect(session.pages.map(\.image.width) == [8, 2, 3, 9])
  }

  @Test func startOverForgetsThePageToRetake() {
    let session = session()
    session.scanned([page(1), page(2), page(3)])
    session.retake(page: 2)
    session.startOver()
    session.scanned([page(7), page(8)])
    #expect(session.pages.map(\.image.width) == [7, 8])
  }

  @Test func removedPageIsRenumbered() {
    let session = session()
    session.scanned([page(1), page(2), page(3)])
    session.remove(page: 2)
    #expect(session.step == .pages)
    #expect(session.pages.map(\.image.width) == [1, 3])
    #expect(session.pages.map(\.number) == [1, 2])
  }

  @Test func removeLastPageReturnsToScanning() {
    let session = session()
    session.scanned([page(1)])
    #expect(session.step == .pages)
    session.remove(page: 1)
    #expect(session.step == .scanning)
    #expect(session.pages.isEmpty)
  }

  @Test(arguments: [0, -1, 3])
  func aPageThatIsNotThereIsLeftAlone(number: Int) {
    let session = session()
    session.scanned([page(1), page(2)])
    session.retake(page: number)
    session.remove(page: number)
    #expect(session.step == .pages)
    #expect(session.pages.map(\.image.width) == [1, 2])
  }

  // MARK: Unreadable (R7, R15, P4, P24, P78)

  @Test func blurryUnreadableSecondPageIsUnreadable() async throws {
    let session = session(blurry: [2])
    session.scanned([page(1), page(2), page(3)])
    try await read(session, [Self.letter, "Vedtak om noe uklart", Self.secondPage])
    #expect(session.step == .unreadable)
    #expect(session.failedReads == 1)
    #expect(session.unreadablePages == [2])
    #expect(session.pages.map(\.image.width) == [1, 2, 3])
    session.retryUnreadable()
    #expect(session.step == .scanning)
    #expect(session.unreadablePages == [2])
    session.scanned([page(9)])
    #expect(session.step == .pages)
    #expect(session.unreadablePages.isEmpty)
    #expect(session.pages.map(\.image.width) == [1, 9, 3])
    #expect(session.pages.map(\.number) == [1, 2, 3])
  }

  /// Pages 2 and 4 of 4. The letter does not go on while one of them is missing: it may hold
  /// the deadline.
  @Test(arguments: [
    ([8, 9], [1, 8, 3, 9], []), ([8], [1, 8, 3, 4], [4]), ([7, 8, 9], [1, 7, 3, 8, 9], []),
    ([], [1, 2, 3, 4], [2, 4]),
  ])
  func newPhotosTakeThePlacesOfUnreadablePages(
    new: [Int], expected: [Int], missing: [Int]
  ) async throws {
    let session = session(blurry: [2, 4])
    session.scanned([page(1), page(2), page(3), page(4)])
    try await read(session, [Self.letter, "", Self.secondPage, ""])
    #expect(session.unreadablePages == [2, 4])
    session.retryUnreadable()
    session.scanned(new.map { page($0) })
    #expect(session.step == (missing.isEmpty ? .pages : .unreadable))
    #expect(session.unreadablePages == missing)
    #expect(session.pages.map(\.image.width) == expected)
    #expect(session.pages.map(\.number) == Array(1...expected.count))
    // The photo was not read, so this is no second failure.
    #expect(session.failedReads == 1)
  }

  /// Every set of unreadable pages in a letter of `count` pages, with 0 to 6 photos in each of
  /// two scans. A letter that is complete after the first is read again, and then the photos
  /// that were new in it are the unreadable ones. Ends with one photo at a time.
  @Test(arguments: 1...5)
  func noPageLeavesTheLetterUnnoticed(count: Int) async throws {
    for set in 1..<(1 << count) {
      let unreadable = (1...count).filter { set & (1 << ($0 - 1)) != 0 }
      for first in 0...6 {
        for second in 0...6 {
          try await follow(count: count, unreadable: unreadable, scans: [first, second])
        }
      }
    }
  }

  /// What a letter should be: its photos, and the numbers of those to take again.
  private struct Model {
    var photos: [Int]
    var missing: [Int]

    mutating func take(_ new: [Int]) {
      if new.isEmpty { return }
      if missing.count == photos.count {
        (photos, missing) = (new, [])
        return
      }
      var places = photos.map { [$0] }
      for (page, photo) in zip(missing, new) { places[page - 1] = [photo] }
      places[missing[missing.count - 1] - 1] += new.dropFirst(missing.count)
      photos = places.flatMap { $0 }
      missing.removeFirst(min(new.count, missing.count))
    }
  }

  private func follow(count: Int, unreadable: [Int], scans: [Int]) async throws {
    let name = Comment("\(unreadable) of \(count), then \(scans) photos")
    var model = Model(photos: Array(1...count), missing: unreadable)
    // The photos that a read found readable. Nobody removes a page here.
    var good: Set<Int> = []
    var bad = Set(unreadable)
    var reads = 0
    var scans = scans[...]
    var next = count + 1
    let blurry = OSAllocatedUnfairLock<Set<Int>>(initialState: [])
    let session = ScanSession(recognizer: recognizer, explainer: explainer) { image in
      blurry.withLock { $0.contains(image.width) } ? .blurry : .sharp
    }
    func read() async throws {
      blurry.withLock { [bad] in $0 = bad }
      good.formUnion(Set(model.photos).subtracting(bad))
      reads += 1
      try await self.read(session, model.photos.map { bad.contains($0) ? "" : Self.secondPage })
    }
    func check() throws {
      try #require(session.pages.map(\.image.width) == model.photos, name)
      try #require(session.pages.map(\.number) == Array(1...model.photos.count), name)
      try #require(good.isSubset(of: session.pages.map(\.image.width)), name)
      try #require(session.unreadablePages == model.missing, name)
      try #require(session.step == (model.missing.isEmpty ? .pages : .unreadable), name)
      try #require(session.failedReads == reads, name)
    }

    session.scanned(model.photos.map { page($0) })
    try await read()
    try check()
    while !model.missing.isEmpty {
      let new = Array(next..<(next + (scans.popFirst() ?? 1)))
      next += new.count
      session.retryUnreadable()
      try #require(session.step == .scanning, name)
      session.scanned(new.map { page($0) })
      model.take(new)
      try check()
      if model.missing.isEmpty && !scans.isEmpty {
        bad = Set(new)
        model.missing = (1...model.photos.count).filter { bad.contains(model.photos[$0 - 1]) }
        try await read()
        try check()
      }
    }
  }

  @Test func blankBackPagePasses() async throws {
    let session = session(blank: [2])
    session.scanned([page(1), page(2)])
    try await read(session, [Self.letter, ""])
    #expect(session.step == .review)
    #expect(session.pages.count == 2)
  }

  @Test func blurryButReadablePasses() async throws {
    let session = session(blurry: [1])
    session.scanned([page(1)])
    try await read(session, [Self.letter])
    #expect(session.step == .review)
  }

  /// No page was readable, so the new photos are the whole letter.
  @Test(arguments: [[8], [8, 9], [7, 8, 9]])
  func tooLittleTextInAllIsUnreadable(new: [Int]) async throws {
    let session = session()
    session.scanned([page(1), page(2)])
    try await read(session, ["NAV", "Side to"])
    #expect(session.step == .unreadable)
    #expect(session.unreadablePages == [1, 2])
    #expect(session.pages.map(\.image.width) == [1, 2])
    session.retryUnreadable()
    session.scanned(new.map { page($0) })
    #expect(session.step == .pages)
    #expect(session.pages.map(\.image.width) == new)
  }

  /// A new photo of a blank page is blank again. Only a letter of nothing else asks for it.
  @Test(arguments: [
    (["NAV", ""], [2], [1]), (["", "NAV", "", "Side to"], [1, 3], [2, 4]),
    (["", ""], [1, 2], [1, 2]), ([""], [1], [1]),
  ])
  func aBlankPageIsNotAskedForAgain(
    texts: [String], blank: [Int], expected: [Int]
  ) async throws {
    let session = session(blank: Set(blank))
    session.scanned(texts.indices.map { page($0 + 1) })
    try await read(session, texts)
    #expect(session.step == .unreadable)
    #expect(session.unreadablePages == expected)
    #expect(session.pages.count == texts.count)
    session.retryUnreadable()
    #expect(session.step == .scanning)
    session.scanned(expected.map { page($0 + 10) })
    #expect(session.step == .pages)
    #expect(
      session.pages.map(\.image.width)
        == texts.indices.map { expected.contains($0 + 1) ? $0 + 11 : $0 + 1 })
  }

  @Test func secondFailureCounts() async throws {
    let session = session()
    for _ in 1...2 {
      session.scanned([page(1)])
      try await read(session, ["NAV"])
      #expect(session.step == .unreadable)
      session.retryUnreadable()
    }
    #expect(session.failedReads == 2)
  }

  /// Nobody knows which page it was, so all of them stay and the user chooses.
  @Test func visionFailureIsUnreadable() async throws {
    let session = session()
    session.scanned([page(1), page(2)])
    try await read(session, answer: .failure(.visionFailed))
    expectNoPageKnown(session, pages: [1, 2])
    session.retryUnreadable()
    #expect(session.step == .pages)
    session.retake(page: 2)
    session.scanned([page(9)])
    #expect(session.pages.map(\.image.width) == [1, 9])
    try await read(session, [Self.letter, Self.secondPage])
    #expect(session.step == .review)
  }

  /// With one page too few or too many, nobody knows which text belongs to which photo.
  @Test(arguments: [1, 3])
  func aReadWithoutOnePageForEachPhotoIsUnreadable(count: Int) async throws {
    let session = session()
    session.scanned([page(1), page(2)])
    try await read(session, Array(repeating: Self.letter, count: count))
    expectNoPageKnown(session, pages: [1, 2])
  }

  @Test func cancelledReadReturnsToThePages() async throws {
    let session = session()
    session.scanned([page(1), page(2)])
    try await read(session, answer: .failure(.cancelled))
    #expect(session.step == .pages)
    #expect(session.failedReads == 0)
    #expect(session.pages.map(\.image.width) == [1, 2])
    try await read(session, [Self.letter, Self.secondPage])
    #expect(session.step == .review)
  }

  @Test func scannerFailureIsUnreadable() {
    let session = session()
    session.scannerFailed()
    expectNoPageKnown(session, pages: [])
    session.retryUnreadable()
    #expect(session.step == .scanning)
    // While adding a page: the pages stay, and the next one goes to the end.
    session.scanned([page(1)])
    session.scannerFailed()
    #expect(session.step == .unreadable)
    #expect(session.failedReads == 2)
    session.retryUnreadable()
    #expect(session.step == .pages)
    session.scanned([page(2)])
    #expect(session.pages.map(\.image.width) == [1, 2])
  }

  @Test func aFailedScannerLeavesTheUnreadablePages() async throws {
    let session = session(blurry: [2])
    session.scanned([page(1), page(2)])
    try await read(session, [Self.letter, ""])
    session.retryUnreadable()
    session.scannerFailed()
    #expect(session.step == .unreadable)
    #expect(session.failedReads == 2)
    #expect(session.unreadablePages == [2])
    #expect(session.pages.map(\.image.width) == [1, 2])
    session.retryUnreadable()
    #expect(session.step == .scanning)
    session.scanned([page(9)])
    #expect(session.step == .pages)
    #expect(session.pages.map(\.image.width) == [1, 9])
  }

  /// Ten pages is the limit: a letter whose text begins after them would be sent empty.
  @Test func tooLittlePreparedTextIsUnreadable() async throws {
    let session = session()
    session.scanned((1...11).map { page($0) })
    let blank = Array(repeating: "", count: 9)
    try await read(session, blank + ["", Self.letter])
    #expect(session.step == .review)
    session.confirmText()
    expectNoPageKnown(session, pages: Array(1...11))
    await session.send()
    #expect(explainer.calls.count == 0)
    // The way out: one blank page less.
    session.retryUnreadable()
    session.remove(page: 1)
    try await read(session, blank + [Self.letter])
    session.confirmText()
    #expect(session.step == .redaction)
  }

  /// The markers between the pages are not the letter's words. Counted as such, they would make
  /// this one unreadable after it was read: 36 of 102 without a vowel instead of 30 of 90.
  @Test func pageMarkersAreNotLetterText() async throws {
    let session = session()
    session.scanned((1...4).map { page($0) })
    let words = Array(repeating: "vedtak", count: 60) + Array(repeating: "kr", count: 30)
    try await read(session, [words.joined(separator: " "), "", "", ""])
    #expect(session.step == .review)
    session.confirmText()
    #expect(session.step == .redaction)
  }

  @Test func theQualityCheckRunsOffTheMainThread() async throws {
    let onMain = OSAllocatedUnfairLock<[Bool]>(initialState: [])
    let session = ScanSession(recognizer: recognizer, explainer: explainer) { _ in
      onMain.withLock { $0.append(Thread.isMainThread) }
      return .tooLittleContent
    }
    session.scanned([page(1), page(2)])
    try await read(session, [Self.letter, ""])
    #expect(onMain.withLock { $0 } == [false])
  }

  // MARK: What lives how long

  @Test func scanAgainDropsEverything() async throws {
    let session = try await session(in: .review)
    #expect(session.document != nil)
    session.startOver()
    #expect(session.step == .scanning)
    expectEmpty(session)
  }

  /// With two pages, and the second one unreadable or waiting to be taken again.
  @Test(arguments: Step.all)
  func startOverDropsEverything(from step: Step) async throws {
    let session = try await session(in: step, pages: 2)
    session.startOver()
    #expect(session.step == .scanning)
    expectEmpty(session)
    await answerAll()
    #expect(session.step == .scanning)
    expectEmpty(session)
    try #require(session.unreadablePages.isEmpty)
    session.scanned([page(8), page(9)])
    #expect(session.step == .pages)
    #expect(session.pages.map(\.image.width) == [8, 9])
  }

  @Test func eachStepKeepsOnlyWhatItNeeds() async throws {
    for step in Step.all {
      let session = try await session(in: step)
      let read: Bool = [.review, .redaction, .sending, .failed].contains(step)
      #expect((session.document != nil) == read, "\(step)")
      #expect((session.readBack != nil) == read, "\(step)")
      let prepared: Bool = [.redaction, .sending, .failed, .finished].contains(step)
      #expect((session.letter != nil) == prepared, "\(step)")
      #expect((session.result != nil) == (step == .finished), "\(step)")
      // The photos stand beside the letter text, also on the result.
      #expect(session.pages.isEmpty == (step == .scanning), "\(step)")
      await answerAll()
    }
  }

  @Test func backToReviewDropsTheLetter() async throws {
    let session = try await session(in: .redaction)
    session.backToReview()
    #expect(session.step == .review)
    #expect(session.letter == nil)
    #expect(session.document != nil)
    #expect(session.readBack != nil)
  }

  /// Back from the review: the pages stay, and can be read, taken again or added to.
  @Test func backToPagesKeepsThePages() async throws {
    let session = try await session(in: .review, pages: 2)
    session.backToPages()
    #expect(session.step == .pages)
    #expect(session.pages.map(\.image.width) == [1, 2])
    #expect(session.document == nil)
    #expect(session.readBack == nil)
    #expect(session.letter == nil)
    session.scanned([page(3)])
    try await read(session, [Self.letter, Self.secondPage, Self.secondPage])
    #expect(session.step == .review)
    #expect(session.document?.pageCount == 3)
  }

  /// The owner calls `startOver()` and lets go. The stopped request may take its time to end.
  @Test func nothingHoldsTheSessionAfterwards() async throws {
    var session: ScanSession? = try await session(in: .redaction)
    weak let released = session
    let sending = Task { [session] in await session?.send() }
    let call = try await explainer.calls.next()
    session?.startOver()
    session = nil
    call.answer(.success(Self.result))
    await sending.value
    call.input.onBodySent()
    await mainQueueIsEmpty()
    #expect(released == nil)
  }

  @Test(arguments: Step.all)
  func descriptionHasNoText(in step: Step) async throws {
    let session = try await session(in: step)
    if step == .review {
      #expect(session.document?.joinedText.contains(Self.canary) == true)
    }
    if step == .finished {
      #expect(session.letter?.text.value.contains(Self.canary) == true)
      #expect(session.result?.explanation?.summaryEn.contains(Self.canary) == true)
    }
    let values: [Any] = [
      session, session.pages, session.document as Any, session.readBack as Any,
      session.letter as Any, session.letter?.request as Any, session.result as Any,
    ]
    for value in values {
      var dumped = ""
      dump(value, to: &dumped)
      let texts = ["\(value)", String(reflecting: value), dumped] + reflected(value)
      for text in texts {
        #expect(!text.contains(Self.canary))
        #expect(!text.contains("Klagefristen"))
      }
    }
    #expect("\(session)" == "ScanSession")
    await answerAll()
  }

  // MARK: Every method in every step

  /// The step each method leads to, with a page 1 for those that take a page. Where a method is
  /// missing it does nothing.
  private static let transitions: [Step: [Method: Step]] = [
    .scanning: [.scanned: .pages, .scannerFailed: .unreadable],
    .pages: [
      .scanned: .pages, .scannerFailed: .unreadable, .retake: .scanning, .remove: .scanning,
      .read: .reading,
    ],
    .reading: [:],
    .unreadable: [.retryUnreadable: .scanning],
    .review: [.confirmText: .redaction, .backToPages: .pages],
    .redaction: [.backToReview: .review, .send: .sending],
    .sending: [.stop: .redaction],
    .failed: [.send: .sending, .backToLetter: .redaction],
    .finished: [:],
  ]

  @available(iOS 26, *)
  @Test(arguments: Step.all, Method.allCases)
  func everyMethodInEveryStep(step: Step, method: Method) async throws {
    let session = try await session(in: step)
    try await check(method, in: session, leadsTo: Self.transitions[step]?[method])
  }

  /// `.unreadable` once more, now without a page that must be taken again.
  @available(iOS 26, *)
  @Test(arguments: Method.allCases)
  func everyMethodWhenNoPageIsKnown(method: Method) async throws {
    let session = try await session(in: .pages)
    try await read(session, answer: .failure(.visionFailed))
    #expect(session.step == .unreadable)
    try await check(method, in: session, leadsTo: method == .retryUnreadable ? .pages : nil)
  }

  @available(iOS 26, *)
  private func check(
    _ method: Method, in session: ScanSession, leadsTo next: Step?
  ) async throws {
    let step = session.step
    let before = State(session)
    let (reads, sends) = (recognizer.calls.count, explainer.calls.count)

    let running = method.call(on: session, with: page(9))
    let readsNow = method == .read && step == .pages
    let sendsNow = method == .send && (step == .redaction || step == .failed)
    if readsNow {
      try await recognizer.calls.arrived()
    } else if sendsNow {
      try await explainer.calls.arrived()
    } else {
      // One that was started by mistake would wait here for its answer.
      await running?.value
    }

    if method == .startOver {
      #expect(session.step == .scanning)
    } else if let next {
      #expect(session.step == next)
    } else {
      #expect(State(session) == before)
    }
    #expect(recognizer.calls.count == reads + (readsNow ? 1 : 0))
    #expect(explainer.calls.count == sends + (sendsNow ? 1 : 0))
    await answerAll()
    await running?.value
  }

  enum Method: CaseIterable {
    case scanned, scannerFailed, retake, remove, startOver, read, retryUnreadable, confirmText,
      backToPages, backToReview, send, stop, backToLetter

    /// Runs up to the first wait. Gives the task of a method that waits.
    @available(iOS 26, *) @MainActor
    func call(on session: ScanSession, with page: CapturedPage) -> Task<Void, Never>? {
      switch self {
      case .scanned: session.scanned([page])
      case .scannerFailed: session.scannerFailed()
      case .retake: session.retake(page: 1)
      case .remove: session.remove(page: 1)
      case .startOver: session.startOver()
      case .read: return Task.immediate { await session.read() }
      case .retryUnreadable: session.retryUnreadable()
      case .confirmText: session.confirmText()
      case .backToPages: session.backToPages()
      case .backToReview: session.backToReview()
      case .send: return Task.immediate { await session.send() }
      case .stop: session.stop()
      case .backToLetter: session.backToLetter()
      }
      return nil
    }
  }

  /// All that can be seen of a session.
  private struct State: Equatable {
    let step: Step
    let pages: [Int]
    let unreadablePages: [Int]
    let failedReads: Int
    let document: RecognizedDocument?
    let hasReadBack: Bool
    let request: ExplainRequest?
    let isBodySent: Bool
    let mayHaveBeenSent: Bool
    let failedSends: Int
    let result: LetterResult?

    @MainActor init(_ session: ScanSession) {
      step = session.step
      pages = session.pages.map(\.image.width)
      unreadablePages = session.unreadablePages
      failedReads = session.failedReads
      document = session.document
      hasReadBack = session.readBack != nil
      request = session.letter?.request
      isBodySent = session.isBodySent
      mayHaveBeenSent = session.mayHaveBeenSent
      failedSends = session.failedSends
      result = session.result
    }
  }

  // MARK: Helpers

  private static let canary = "CANARY-7Q4Z-NOT-LETTER"
  /// Fails the checksum: it is removed because of its label.
  private static let letter = """
    NAV
    Dato: 12.12.2026
    Fødselsnummer: 010203 12345
    Vedtak om dagpenger \(canary)
    Vi har innvilget søknaden din om dagpenger. Klagefristen er 6 uker fra datoen på dette brevet.
    Har du spørsmål, kan du ringe oss på 12 34 56 78.
    """
  private static let secondPage = """
    For å få utbetalt dagpenger må du sende meldekort hver 14. dag. Du må også være registrert som
    arbeidssøker og være aktiv jobbsøker i hele perioden.
    """
  private static let result = LetterResult(
    alreadyGuarded: RunningExample.with { $0.summaryEn += canary })

  /// The width of the image tells the pages apart.
  private func page(_ width: Int) -> CapturedPage {
    let context = CGContext(
      data: nil, width: width, height: 1, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
    return CapturedPage(number: 1, image: context.makeImage()!)
  }

  private func session(blurry: Set<Int> = [], blank: Set<Int> = []) -> ScanSession {
    ScanSession(recognizer: recognizer, explainer: explainer) { image in
      if blurry.contains(image.width) { return .blurry }
      return blank.contains(image.width) ? .tooLittleContent : .sharp
    }
  }

  private func document(_ pages: [String]) throws -> RecognizedDocument {
    try RecognizedDocument(
      pages: pages.enumerated().map { index, text in
        RecognizedPage(
          number: index + 1,
          lines: text.split(separator: "\n").map {
            TextLine(string: String($0), boundingBox: .zero, confidence: 1)
          })
      })
  }

  private func read(_ session: ScanSession, _ texts: [String]) async throws {
    try await read(session, answer: .success(try document(texts)))
  }

  private func read(
    _ session: ScanSession, answer: Result<RecognizedDocument, RecognitionFailure>
  ) async throws {
    let reading = Task { await session.read() }
    try await recognizer.calls.next().answer(answer)
    await reading.value
  }

  private func send(
    _ session: ScanSession, answer: Result<LetterResult, ExplainFailure>
  ) async throws -> HeldExplainer.Input {
    let sending = Task { await session.send() }
    let call = try await explainer.calls.next()
    call.answer(answer)
    await sending.value
    return call.input
  }

  /// A session with one or two pages. In `.unreadable` it is the last one that could not be
  /// read. `.reading` and `.sending` wait for `answerAll()`.
  private func session(in step: Step, pages count: Int = 1) async throws -> ScanSession {
    let session = session(blurry: [count])
    try await advance(session, to: step, pages: count)
    #expect(session.step == step)
    return session
  }

  private func advance(
    _ session: ScanSession, to step: Step, pages count: Int = 1
  ) async throws {
    if step == .scanning { return }
    session.scanned((1...count).map { page($0) })
    let texts = [Self.letter, Self.secondPage].prefix(count)
    switch step {
    case .scanning, .pages: return
    case .unreadable: return try await read(session, texts.dropLast() + ["NAV"])
    case .reading:
      unfinished.tasks.append(Task { await session.read() })
      return try await recognizer.calls.arrived()
    default: try await read(session, Array(texts))
    }
    if step == .review { return }
    session.confirmText()
    switch step {
    case .failed: _ = try await send(session, answer: .failure(.service))
    case .finished: _ = try await send(session, answer: .success(Self.result))
    case .sending:
      unfinished.tasks.append(Task { await session.send() })
      try await explainer.calls.arrived()
    default: break
    }
  }

  /// Ends the calls that are still waiting, and returns when the session has dealt with them.
  private func answerAll() async {
    recognizer.calls.answerAll(.failure(.cancelled))
    explainer.calls.answerAll(.failure(.cancelled))
    for task in unfinished.tasks { await task.value }
    unfinished.tasks = []
  }

  /// Returns when everything that was waiting for the main actor has run.
  private func mainQueueIsEmpty() async {
    await withCheckedContinuation { continuation in
      DispatchQueue.main.async { continuation.resume() }
    }
  }

  /// Does `action` and returns when `isBodySent` has been set.
  private func bodySentChange(in session: ScanSession, after action: () -> Void) async throws {
    let change = Signal()
    withObservationTracking {
      _ = session.isBodySent
    } onChange: {
      Task { @MainActor in change.fire() }
    }
    action()
    try await change.wait()
  }

  /// A failed read, or a scanner failure, that says nothing about a single page.
  private func expectNoPageKnown(_ session: ScanSession, pages: [Int]) {
    #expect(session.step == .unreadable)
    #expect(session.failedReads == 1)
    #expect(session.unreadablePages.isEmpty)
    #expect(session.pages.map(\.image.width) == pages)
    #expect(session.document == nil)
    #expect(session.readBack == nil)
    #expect(session.letter == nil)
  }

  private func expectEmpty(_ session: ScanSession) {
    #expect(session.pages.isEmpty)
    #expect(session.unreadablePages.isEmpty)
    #expect(session.failedReads == 0)
    #expect(session.document == nil)
    #expect(session.readBack == nil)
    #expect(session.letter == nil)
    #expect(!session.isBodySent)
    #expect(!session.mayHaveBeenSent)
    #expect(session.failedSends == 0)
    #expect(session.result == nil)
  }

  /// Every value that reflection finds, at any depth.
  private func reflected(_ value: Any) -> [String] {
    Mirror(reflecting: value).children.flatMap { child in
      ["\(child.label ?? "")", "\(child.value)"] + reflected(child.value)
    }
  }
}

extension ScanSession.Step {
  static let all: [Self] = [
    .scanning, .pages, .reading, .unreadable, .review, .redaction, .sending, .failed, .finished,
  ]
}
