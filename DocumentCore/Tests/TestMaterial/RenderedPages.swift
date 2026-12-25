import CoreGraphics
import UIKit

/// Draws the text of a made-up letter as the picture of a page. No real person or ID number.
public enum RenderedPages {
  public static let letterText = """
    NAV Arbeid og ytelser
    Postboks 1001, 0001 Oslo

    Hodan
    Eksempelveien 1
    0001 Oslo

    Dato: 10.12.2026
    Saksnummer: SAK-2026-TEST-01

    Vedtak om dagpenger

    Vi har innvilget søknaden din om dagpenger. Du får dagpenger fra 01.12.2026.

    Dagpengene utgjør 1 180 kroner per dag før skatt. Beløpet er beregnet ut fra
    inntekten din de siste 12 månedene. Dagpenger utbetales for fem dager i uken.

    Du har rett til å klage
    Du kan klage på vedtaket. Klagefristen er 6 uker fra du mottok vedtaket.

    Med vennlig hilsen
    NAV Arbeid og ytelser
    """

  public static func page(text: String = letterText) -> CGImage {
    let size = CGSize(width: 1240, height: 1754)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
      UIColor.white.setFill()
      context.fill(CGRect(origin: .zero, size: size))
      let attributes: [NSAttributedString.Key: Any] = [
        .font: UIFont.systemFont(ofSize: 30),
        .foregroundColor: UIColor.black,
      ]
      (text as NSString).draw(
        in: CGRect(x: 90, y: 90, width: size.width - 180, height: size.height - 180),
        withAttributes: attributes)
    }
    return image.cgImage!
  }
}
