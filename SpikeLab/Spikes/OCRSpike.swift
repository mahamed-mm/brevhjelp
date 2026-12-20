import SwiftUI
import UIKit
import Vision
import VisionKit

/// Outcome of one OCR run. Plain values only, so it can cross from the background task to the main actor.
struct OCRResult: Sendable {
  let supportedLanguages: [String]
  /// Non-nil when `supportedRecognitionLanguages()` threw, so "NO" is never shown for "could not ask".
  let supportedLanguagesError: String?
  let text: String
  let lineCount: Int
  let wallTime: Duration
  let containsHeading: Bool
  let errorDescription: String?
}

/// S2: V-C (OCR on device) and V-D (which recognition languages Vision supports).
/// Page images are kept in memory only; nothing is written to disk.
@MainActor
@Observable
final class OCRModel {
  var result: OCRResult?
  var running = false
  var source = "none yet"
  let scanModel = CaptureModel(retainImages: true)

  func runSynthetic() {
    guard let image = OCRSpike.renderSyntheticPage().cgImage else { return }
    run(images: [image], source: "synthetic L01 page rendered in-app")
  }

  func runScanned() {
    let images = scanModel.images.compactMap(\.cgImage)
    guard !images.isEmpty else { return }
    run(images: images, source: "scan of \(images.count) page(s), in memory")
  }

  private func run(images: [CGImage], source: String) {
    running = true
    self.source = source
    result = nil
    Task {
      let outcome = await Task.detached(priority: .userInitiated) {
        OCRSpike.recognise(images)
      }.value
      result = outcome
      running = false
    }
  }
}

struct OCRSpike: View {
  @State private var model = OCRModel()

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 12) {
        Text("V-C: run with airplane mode on, then capture Instruments Network. V-D: is nn listed?")
        Button("Run OCR on synthetic L01 page", action: model.runSynthetic)
          .buttonStyle(.borderedProminent)
          .disabled(model.running)
        if model.scanModel.supported {
          Button("Scan a page, then run OCR on it") { model.scanModel.start() }
            .buttonStyle(.bordered)
            .disabled(model.running)
          Button("Run OCR on last scan", action: model.runScanned)
            .buttonStyle(.bordered)
            .disabled(model.running || model.scanModel.images.isEmpty)
        } else {
          Text("Document camera not supported here (simulator). Scan step needs a real iPhone.")
            .foregroundStyle(.red)
        }
        Text("Source: \(model.source)")
        if model.running { ProgressView() }
        if let result = model.result { resultView(result) }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding()
    }
    .navigationTitle("S2 OCR")
    .fullScreenCover(
      isPresented: Binding(
        get: { model.scanModel.isPresented }, set: { model.scanModel.isPresented = $0 }),
      onDismiss: { model.runScanned() },
      content: { DocumentScanner(model: model.scanModel).ignoresSafeArea() }
    )
  }

  @ViewBuilder
  private func resultView(_ result: OCRResult) -> some View {
    if let error = result.errorDescription {
      Text("Error: \(error)").foregroundStyle(.red)
    }
    Text("Device: \(UIDevice.current.model), iOS \(UIDevice.current.systemVersion)")
    if let listError = result.supportedLanguagesError {
      Text("Supported recognition languages: UNAVAILABLE (\(listError))")
        .foregroundStyle(.red)
      Text("Contains nn / nn-NO: UNKNOWN (list unavailable)")
      Text("Contains nb-NO: UNKNOWN (list unavailable)")
    } else {
      Text("Supported recognition languages (\(result.supportedLanguages.count)):")
      Text(result.supportedLanguages.joined(separator: ", ")).font(.caption.monospaced())
      Text(
        "Contains nn / nn-NO: \(result.supportedLanguages.contains { $0.hasPrefix("nn") } ? "YES" : "NO")"
      )
      Text("Contains nb-NO: \(result.supportedLanguages.contains("nb-NO") ? "YES" : "NO")")
    }
    Text("Characters: \(result.text.count)  Lines: \(result.lineCount)")
    Text("Wall time: \(String(describing: result.wallTime))")
    Text("Contains \"Vedtak om dagpenger\": \(result.containsHeading ? "YES" : "NO")")
    Text("Recognised text:")
    Text(result.text).font(.caption.monospaced())
  }
}

extension OCRSpike {
  /// Synthetic test data only (L01, "Letter text (as recognised)"); no real person or ID number.
  static let letterText = """
    NAV Arbeid og ytelser
    Postboks 1001, 0001 Oslo

    Hodan
    Eksempelveien 1
    0001 Oslo

    Dato: 10.12.2026
    Saksnummer: SAK-2026-TEST-01
    Fødselsnummer: [ID number removed]

    Vedtak om dagpenger

    Vi har innvilget søknaden din om dagpenger. Du får dagpenger fra 01.12.2026.

    Dagpengene utgjør 1 180 kroner per dag før skatt. Beløpet er beregnet ut fra
    inntekten din de siste 12 månedene. Dagpenger utbetales for fem dager i uken.

    For å få utbetalt dagpenger må du sende meldekort hver 14. dag. Du må også være
    registrert som arbeidssøker og være aktiv jobbsøker i hele perioden.

    Begrunnelse
    Vi har lagt til grunn at arbeidstiden din er redusert med minst 50 prosent, og at
    du har hatt inntekt over minstekravet. Vedtaket er gjort etter reglene om dagpenger
    i folketrygdloven.

    Du har rett til å klage
    Du kan klage på vedtaket. Klagefristen er 6 uker fra du mottok vedtaket. Klagen
    sender du til NAV Arbeid og ytelser på adressen over, eller digitalt via Ditt NAV.
    Forklar hva du mener er feil, og legg ved dokumentasjon dersom du har det.

    Innsyn
    Du har rett til å se dokumentene i saken din.

    Har du spørsmål, kan du ringe oss på 12 34 56 78. Telefonen er åpen mandag til
    fredag klokken 09.00–15.00.

    Med vennlig hilsen
    NAV Arbeid og ytelser
    """

  static func renderSyntheticPage() -> UIImage {
    let size = CGSize(width: 1240, height: 1754)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    return UIGraphicsImageRenderer(size: size, format: format).image { context in
      UIColor.white.setFill()
      context.fill(CGRect(origin: .zero, size: size))
      let attributes: [NSAttributedString.Key: Any] = [
        .font: UIFont.systemFont(ofSize: 30),
        .foregroundColor: UIColor.black,
      ]
      (letterText as NSString).draw(
        in: CGRect(x: 90, y: 90, width: size.width - 180, height: size.height - 180),
        withAttributes: attributes)
    }
  }

  /// Runs off the main actor. Vision is on device; nothing here touches the network.
  nonisolated static func recognise(_ images: [CGImage]) -> OCRResult {
    let clock = ContinuousClock()
    let start = clock.now
    var lines: [String] = []
    var supported: [String] = []
    var supportedError: String?
    var failure: String?
    for image in images {
      let request = VNRecognizeTextRequest()
      request.recognitionLevel = .accurate
      request.usesLanguageCorrection = true
      request.recognitionLanguages = ["nb-NO", "en-US"]
      if supported.isEmpty {
        do {
          supported = try request.supportedRecognitionLanguages()
          supportedError = nil
        } catch {
          supportedError = String(describing: type(of: error))
        }
      }
      do {
        try VNImageRequestHandler(cgImage: image).perform([request])
        lines += (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
      } catch {
        failure = String(describing: type(of: error))
      }
    }
    let text = lines.joined(separator: "\n")
    return OCRResult(
      supportedLanguages: supported,
      supportedLanguagesError: supportedError,
      text: text,
      lineCount: lines.count,
      wallTime: clock.now - start,
      containsHeading: text.contains("Vedtak om dagpenger"),
      errorDescription: failure)
  }
}
