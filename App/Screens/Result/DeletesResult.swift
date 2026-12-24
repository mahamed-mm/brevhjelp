import SwiftUI

extension View {
  /// "Delete this" on the result of the letter in work, sure or not (ruling P148): asks first, and
  /// leads to the list when nothing of the saved copy is left. After a failure the result stays as
  /// it is.
  func deletesResult(of model: AppModel, _ question: DeleteQuestion) -> some View {
    deleteLetterAlert(question) { letter in
      let session = model.session
      let isGone = await model.history.delete(letter)
      // The user may have left the result meanwhile, for another letter.
      if isGone, let session, session === model.session { model.letterDeleted(from: .result) }
    }
    // Another letter, and not only none: "Scan again" ends one and begins the next in one call.
    .onChange(of: model.session.map(ObjectIdentifier.init)) { question.end() }
  }
}
