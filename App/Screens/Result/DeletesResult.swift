import SwiftUI

extension View {
  /// The question of "Delete this" on the result of the letter in work, sure or not (ruling P148).
  /// It ends with its letter.
  func deletesResult(of model: AppModel, _ question: DeletionQuestion) -> some View {
    // Another letter, and not only none: "Scan again" ends one and begins the next in one call.
    asksBeforeDeleting(question, endsWith: model.session.map(ObjectIdentifier.init))
  }
}

extension DeletionQuestion {
  /// Leads to the list when nothing of the saved copy is left. After a failure the result stays as
  /// it is.
  func ask(aboutResult letter: UUID, of model: AppModel) {
    ask(
      .letter {
        let session = model.session
        let isGone = await model.history.delete(letter)
        // The user may have left the result meanwhile, for another letter.
        if isGone, let session, session === model.session { model.letterDeleted(from: .result) }
      })
  }
}
