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
      ProgressBar()
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: localization.text(.processingA11yProgress)))
        .accessibilityAddTraits(.updatesFrequently)
      Text(verbatim: localization.text(status))
        .typeStyle(.paragraph)
        .foregroundStyle(Color(.textPrimary))
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .neverCut()
  }

  private var status: L10nKey {
    guard isBodySent else { return .processingSending }
    return removedCount > 0 ? .processingReassureSome : .processingReassureNone
  }
}

private struct ProgressBar: View {
  @Environment(\.accessibilityReduceMotion) private var reducesMotion
  @Environment(\.colorSchemeContrast) private var contrast

  var body: some View {
    Color(contrast == .increased ? .borderStrong : .border)
      .overlay {
        Group {
          if reducesMotion {
            ProgressSegment(travelled: 0)
          } else {
            MovingSegment()
          }
        }
        .foregroundStyle(Color(.textPrimary))
      }
      .frame(height: Size.progressBar)
      .clipShape(Capsule())
  }
}

private struct MovingSegment: View {
  @State private var travelled: Double = 0

  var body: some View {
    ProgressSegment(travelled: travelled)
      .onAppear {
        withAnimation(.linear(duration: Motion.crossing).repeatForever(autoreverses: false)) {
          travelled = 1
        }
      }
  }
}

/// The part of the bar that moves. It goes from the middle out at the end, comes in at the start
/// and returns to the middle: 0 and 1 look the same. Where nothing moves, with Reduce Motion or
/// in a snapshot, it stands in the middle, because a bar filled from its start would say how far
/// the work has come.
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
