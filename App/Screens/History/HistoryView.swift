import SwiftUI

/// The saved letters, newest first (screens.md 2.12). It says as little of each as possible.
struct HistoryView: View {
  let model: AppModel

  @Environment(LocalizationController.self) private var l10n
  @Environment(\.tellVoiceOver) private var tellVoiceOver
  @Environment(\.moveVoiceOver) private var moveVoiceOver
  @Environment(\.scenePhase) private var scenePhase
  @AccessibilityFocusState private var isEmptySentenceFocused: Bool
  @State private var question = AlertTurns()
  /// About a letter that cannot be read.
  @State private var letterQuestion = DeleteQuestion()
  /// From a tap on a row until its letter opens, or is asked about. Other taps do nothing then.
  @State private var opening: Task<Void, Never>?
  /// The letters there were when the list was last left. nil until then.
  @State private var before: Set<UUID>?

  private var history: HistoryStore { model.history }

  var body: some View {
    ScreenScaffold(title: l10n.text(.historyTitle), back: back) {
      Text(verbatim: l10n.text(.historyStorageLine))
        .typeStyle(.body)
        .foregroundStyle(Color(.textSecondary))
        .neverCut()
        .identified(by: .historyStorageLine)
      if !history.rows.isEmpty {
        // Lazy: there can be hundreds of letters.
        LazyVStack(spacing: Space.cardGap) {
          ForEach(history.rows) { row in
            HistoryCard(row: row) { open(row.id) }
          }
        }
        SecondaryButton(l10n.text(.historyDeleteAll), symbol: nil, role: .destructive) {
          question.ask()
        }
        .identified(by: .historyDeleteAll)
      } else if model.settings.historyEnabled && history.isLoaded {
        // Without the setting history ends with its last letter, a moment after the row is gone.
        EmptyState(symbol: .tray, text: l10n.text(.historyEmpty))
          .neverCut()
          .accessibilityElement(children: .combine)
          .identified(by: .historyEmpty)
          .accessibilityFocused($isEmptySentenceFocused)
          .padding(.vertical, Space.s8)
      }
    } buttons: {
    }
    .deletionAlert(
      $question, title: .confirmDeleteAllTitle, action: .confirmDeleteAllCta, onDelete: deleteAll
    )
    .deleteLetterAlert(letterQuestion, onDelete: deleteLetter)
    .onAppear(perform: arrive)
    .onDisappear {
      before = ids
      opening?.cancel()
    }
    .onChange(of: scenePhase) {
      if scenePhase != .active { opening?.cancel() }
    }
    // The app has ended a deletion that had failed, or the last letter without its setting is gone.
    .onChange(of: history.isOn) { leaveIfOff() }
  }

  private var ids: Set<UUID> { Set(history.rows.map(\.id)) }

  private func back() { model.back(from: .history) }

  private func leaveIfOff() {
    if !history.isOn { back() }
  }

  /// After "Delete this" the list can come without a slide, and VoiceOver would stay where the
  /// deleted letter was. Coming back from a letter that is still there, it keeps its place.
  private func arrive() {
    if before.map({ !$0.isSubset(of: ids) }) ?? true { tellVoiceOver(.screenChanged) }
    leaveIfOff()
  }

  /// The letter is read here first, so that its screen comes only when there is something to show,
  /// and the question about a letter that cannot be read stands on the list, where Cancel leaves
  /// the user in the place they know.
  ///
  /// Its "Delete" can come right under the finger that tapped on the row, so the question waits
  /// until the second tap of a quick finger is over (P175). It is not asked any more when the list
  /// or the app has gone away meanwhile.
  private func open(_ id: UUID) {
    guard opening == nil else { return }
    let tapped = ContinuousClock.now
    opening = Task {
      defer { opening = nil }
      let opened = await history.load(id)
      if case .unreadable = opened {
        try? await Task.sleep(until: tapped + .milliseconds(500))
        if Task.isCancelled { return }
      }
      // "Delete all" may have been pressed meanwhile. Its question is not left behind, nor joined
      // by another one.
      guard model.path.last == .history, question.open == nil else { return }
      switch opened {
      case .letter: model.open(.saved(id))
      case .unreadable: letterQuestion.ask(about: id)
      // The letter may be whole, so nobody offers to delete it.
      case .locked: break
      // Its row went while it was read, and VoiceOver was on it.
      case .gone: tellVoiceOver(.screenChanged)
      }
    }
  }

  private func deleteLetter(_ id: UUID) async {
    guard await history.delete(id) else { return }
    Task { await moveVoiceOverAfterAlert() }
  }

  private func deleteAll() {
    Task {
      // What is left after a failure stays in the list, and there are no words for it.
      guard await history.deleteAll() else { return }
      await moveVoiceOverAfterAlert()
    }
  }

  /// The alert is still closing, and VoiceOver goes back to a button that is gone.
  private func moveVoiceOverAfterAlert() async {
    try? await Task.sleep(for: .milliseconds(600))
    guard model.path.last == .history else { return }
    if history.rows.isEmpty {
      moveVoiceOver($isEmptySentenceFocused)
    } else {
      tellVoiceOver(.screenChanged)
    }
  }
}

/// One saved letter: a button with the sender, what kind of letter it is, and its dates
/// (design-system 6.7). What is not known is left out.
struct HistoryCard: View {
  let row: HistoryRow
  let onOpen: () -> Void

  @Environment(LocalizationController.self) private var l10n
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    let isStacked = dynamicTypeSize.stacksSymbols
    let layout =
      isStacked
      ? AnyLayout(VStackLayout(spacing: Space.s2)) : AnyLayout(HStackLayout(spacing: Space.s3))
    Button(action: onOpen) {
      layout {
        VStack(alignment: .leading, spacing: Space.s1) {
          senderLine
          ForEach(lines, id: \.self) { line in
            Text(verbatim: line)
              .typeStyle(.body)
              .foregroundStyle(Color(.textSecondary))
              .neverCut()
          }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        SymbolImage(symbol: .chevronForward, style: .headline)
          .foregroundStyle(Color(.textSecondary))
          .frame(maxWidth: isStacked ? .infinity : nil, alignment: .trailing)
      }
    }
    .buttonStyle(HistoryCardStyle())
    .accessibilityLabel(Text(spoken))
    .identified(by: .historyRowSaved)
  }

  /// "Not sure" stands beside the sender it is about. It goes under a name that leaves it no room,
  /// and always at accessibility sizes.
  @ViewBuilder private var senderLine: some View {
    if let sender, row.isNotSure {
      let under = VStackLayout(alignment: .leading, spacing: Space.s1)
      if dynamicTypeSize.isAccessibilitySize {
        under { senderAndBadge(sender) }
      } else {
        ViewThatFits(in: .horizontal) {
          HStack(spacing: Space.s2) { senderAndBadge(sender) }
          under { senderAndBadge(sender) }
        }
      }
    } else if let sender {
      name(sender)
    } else if row.isNotSure {
      ConfidenceBadge(.notSure)
    }
  }

  @ViewBuilder private func senderAndBadge(_ sender: String) -> some View {
    name(sender)
    ConfidenceBadge(.notSure)
  }

  private func name(_ sender: String) -> some View {
    Text(verbatim: sender)
      .typeStyle(.headline)
      .foregroundStyle(Color(.textPrimary))
      .neverCut()
  }

  // MARK: The words

  /// On one line, whatever lines it has in the letter.
  private var sender: String? {
    guard let sender = row.sender, sender.hasWords else { return nil }
    return sender.split(whereSeparator: \.isWhitespace).joined(separator: " ")
  }

  private var type: String? { row.letterType.map { l10n.text($0.label) } }

  private var dates: [String] {
    let letterDate = row.letterDate.flatMap(l10n.date(iso:))
      .map { l10n.text(.historyRowLetterDate, $0) }
    return [letterDate, l10n.text(.historyRowSaved, l10n.date(row.savedAt))].compactMap(\.self)
  }

  private var lines: [String] { [type].compactMap(\.self) + dates }

  /// In the order in which it is seen, so that the warning comes right after the sender.
  private var spoken: AttributedString {
    var spoken = SpokenLabel()
    // Only a name that the letter prints is in the row (P157).
    if let sender { spoken.letter(sender) }
    if row.isNotSure { spoken.app(l10n.text(ConfidenceBadge.Kind.notSure.key)) }
    if let type { spoken.app(type, norwegian: row.letterType?.rawValue) }
    for date in dates { spoken.app(date) }
    return spoken.text
  }
}

private struct HistoryCardStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .padding(Space.cardPadding)
      .frame(minHeight: Size.row)
      .controlSurface(
        RoundedRectangle(cornerRadius: Radius.card),
        fill: configuration.isPressed ? .primaryTint : .surface, edge: .border)
  }
}
