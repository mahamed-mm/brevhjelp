import SwiftUI

/// Shown while a letter is being explained: a bar that moves, and one line about what has left
/// the phone (design-system 6.18). How far it has come is not known, and so it is not shown.
struct SendProgress: View {
  /// Whether the system has handed over the whole request. Until then nothing is said to be sent.
  let isBodySent: Bool
  /// How many ID numbers were taken out of the letter. The sentence says whether, not how many.
  let removedCount: Int

  @Environment(LocalizationController.self) private var localization

  var body: some View {
    VStack(alignment: .leading, spacing: Space.s4) {
      ProgressBar(height: Size.progressBar)
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: localization.text(.processingA11yProgress)))
        .accessibilityAddTraits(.updatesFrequently)
      ZStack(alignment: .topLeading) {
        // The room of the longest one from the start, so that what stands under it never moves.
        ForEach(Self.sentences, id: \.self) { line($0).hidden() }
        line(sentence)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .neverCut()
  }

  private static let sentences: [L10nKey] = [
    .processingSending, .processingReassureSome, .processingReassureNone,
  ]

  /// What is said about the letter now.
  var sentence: L10nKey {
    guard isBodySent else { return .processingSending }
    return removedCount > 0 ? .processingReassureSome : .processingReassureNone
  }

  private func line(_ sentence: L10nKey) -> some View {
    // The plane says "is sent" (5.2), so it is not there before that is true.
    SymbolLabel(
      text: localization.text(sentence),
      symbol: sentence == .processingSending ? nil : .paperplane, style: .paragraph
    )
    .foregroundStyle(Color(.textPrimary))
  }
}

/// Shown on the page prompt while the pages are read (6.18). Nothing is explained or sent yet, so
/// VoiceOver gets only the sentence: the bar's label says that the letter is being explained.
struct ReadingProgress: View {
  @Environment(LocalizationController.self) private var localization

  var body: some View {
    VStack(alignment: .leading, spacing: Space.s2) {
      ProgressBar(height: Size.inlineProgressBar)
        .accessibilityHidden(true)
      Text(verbatim: localization.text(.ocrReading))
        .typeStyle(.paragraph)
        .foregroundStyle(Color(.textPrimary))
        .identified(by: .ocrReading)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .neverCut()
  }
}

private struct ProgressBar: View {
  let height: CGFloat

  @Environment(\.accessibilityReduceMotion) private var reducesMotion
  @Environment(\.colorSchemeContrast) private var contrast

  var body: some View {
    Color(contrast == .increased ? .borderStrong : .border)
      .overlay {
        // Slower with Reduce Motion, but never still: that looks stuck.
        MovingSegment(crossing: reducesMotion ? Motion.slowCrossing : Motion.crossing)
          .id(reducesMotion)
          .foregroundStyle(Color(.textPrimary))
      }
      .frame(height: height)
      .clipShape(Capsule())
  }
}

private struct MovingSegment: View {
  let crossing: TimeInterval

  @State private var travelled: Double = 0

  var body: some View {
    ProgressSegment(travelled: travelled)
      .onAppear {
        withAnimation(.linear(duration: crossing).repeatForever(autoreverses: false)) {
          travelled = 1
        }
      }
  }
}

/// The part of the bar that moves. It goes from the middle out at the end, comes in at the start
/// and returns to the middle: 0 and 1 look the same. In a picture, where nothing moves, it stands
/// in the middle, because a bar filled from its start would say how far the work has come.
struct ProgressSegment: Shape {
  var travelled: Double

  var animatableData: Double {
    get { travelled }
    set { travelled = newValue }
  }

  /// It travels in reading direction.
  var layoutDirectionBehavior: LayoutDirectionBehavior { .mirrors }

  func path(in rect: CGRect) -> Path {
    let width = rect.width * Size.progressSegment
    let way = rect.width + width
    guard way > 0 else { return Path() }
    // The remainder is at most half the way to either side, where the segment is out of sight.
    let shift = CGFloat(travelled * way).remainder(dividingBy: way)
    let segment = CGRect(x: rect.minX, y: rect.minY, width: width, height: rect.height)
    return Capsule().path(in: segment.offsetBy(dx: rect.midX - segment.midX + shift, dy: 0))
  }
}
