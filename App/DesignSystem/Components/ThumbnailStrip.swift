import Capture
import SwiftUI

/// The pages that have been photographed (design-system 6.21). They stand side by side, and under
/// each other from AX1 and wherever a label is wider than its thumbnail or the pages do not all
/// fit: the strip never scrolls sideways.
///
/// A page can show an ID number. Its picture is only drawn: VoiceOver gets the number of the page,
/// and the privacy cover hides it with the rest of the screen.
struct ThumbnailStrip: View {
  private let pages: [CapturedPage]
  private let onTap: (Int) -> Void

  /// `onTap` is given the number of the page.
  init(pages: [CapturedPage], onTap: @escaping (Int) -> Void) {
    self.pages = pages
    self.onTap = onTap
  }

  @Environment(LocalizationController.self) private var localization
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    Group {
      if dynamicTypeSize.isAccessibilitySize {
        list
      } else {
        ViewThatFits(in: .horizontal) {
          row
          list
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .neverCut()
  }

  private var row: some View {
    HStack(alignment: .top, spacing: Space.s2) {
      ForEach(pages, id: \.number) { page in
        button(page) {
          VStack(spacing: Space.s2) {
            thumbnail(page)
            UnderThumbnail { label(page) }
          }
        }
      }
    }
  }

  private var list: some View {
    VStack(spacing: Space.s3) {
      ForEach(pages, id: \.number) { page in
        button(page) {
          HStack(spacing: Space.iconText) {
            thumbnail(page)
            label(page).frame(maxWidth: .infinity, alignment: .leading)
          }
        }
      }
    }
  }

  private func button(
    _ page: CapturedPage, @ViewBuilder content: () -> some View
  ) -> some View {
    Button {
      onTap(page.number)
    } label: {
      content()
    }
    .buttonStyle(ThumbnailStyle())
    .accessibilityLabel(
      Text(verbatim: localization.text(.pageA11yThumb, String(page.number), String(pages.count)))
    )
    .identified(by: .pageA11yThumb)
  }

  private func label(_ page: CapturedPage) -> some View {
    Text(verbatim: localization.text(.pageMarker, String(page.number)))
      .typeStyle(.headline)
      .foregroundStyle(Color(.textPrimary))
      .multilineTextAlignment(.leading)
  }

  private func thumbnail(_ page: CapturedPage) -> some View {
    let shape = RoundedRectangle(cornerRadius: Radius.card)
    return Image(decorative: page.image, scale: 1)
      .resizable()
      .interpolation(.high)
      .scaledToFill()
      .frame(width: Size.thumbnail.width, height: Size.thumbnail.height)
      .clipShape(shape)
      .overlay { shape.strokeBorder(Color(.borderStrong), lineWidth: Size.edge) }
      .accessibilityIgnoresInvertColors()
  }
}

/// A label, centred in the width of the thumbnail above it. One that is wider asks for more width
/// than there is, so that `ViewThatFits` takes the list.
private struct UnderThumbnail: Layout {
  /// Wider than every screen, but not infinite: `ViewThatFits` also places what it has passed over,
  /// and SwiftUI stops the app when a place is not a number.
  private static let tooWide = CGFloat(Int16.max)

  func sizeThatFits(
    proposal: ProposedViewSize, subviews: Subviews, cache: inout Void
  ) -> CGSize {
    let label = subviews[0].sizeThatFits(.unspecified)
    let fits = label.width <= Size.thumbnail.width
    return CGSize(width: fits ? Size.thumbnail.width : Self.tooWide, height: label.height)
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void
  ) {
    subviews[0].place(
      at: CGPoint(x: bounds.midX, y: bounds.minY), anchor: .top, proposal: .unspecified)
  }
}

private struct ThumbnailStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .controlSurface(
        RoundedRectangle(cornerRadius: Radius.card),
        fill: configuration.isPressed ? .primaryTint : nil)
  }
}
