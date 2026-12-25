import contextlib
import io
import plistlib
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import check_app_rules as rules  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]

TOKENS = "enum ColorToken {\n" + "".join(f"  case {name}\n" for name in (
    "bg surface textPrimary textSecondary border primary "
    "primaryPressed onPrimary focusRing chipBg chipText chipBorder").split()) + "}\n"

# (line, rule): each is exactly one violation in App/Screens/X.swift.
VIOLATIONS = [
    ('Text("Hei")', "literal-string"),
    ('Button("OK") {}', "literal-string"),
    ('view.navigationTitle("X")', "literal-string"),
    ('view.accessibilityLabel("Lukk")', "literal-string"),
    ('view.accessibilityHint("Sender")', "literal-string"),
    ('view.accessibilityValue("Valgt")', "literal-string"),
    ('view.accessibilityIdentifier("send")', "literal-string"),
    ('Text(verbatim: "Hei")', "literal-string"),
    ('Text("\\(count)")', "literal-string"),
    ('PrimaryButton("Send", symbol: .paperplane) {}', "literal-string"),
    ('let title = "Hei"', "literal-string"),
    ('Color.red', "raw-colour"),
    ('Color.accentColor', "raw-colour"),
    ('Color(.systemBackground)', "raw-colour"),
    ('Color(.backgrnd)', "raw-colour"),
    ('Color(red: 0.1, green: 0.2, blue: 0.3)', "raw-colour"),
    ('Color(.sRGB, white: 0.5, opacity: 1)', "raw-colour"),
    ('Color("bg")', "literal-string"),
    ('view.background(UIColor.systemBackground)', "raw-colour"),
    ('let c = UIColor(white: 0, alpha: 1)', "raw-colour"),
    ('let c = #colorLiteral(red: 1, green: 0, blue: 0, alpha: 1)', "raw-colour"),
    ('view.foregroundStyle(.blue)', "raw-colour"),
    ('view.foregroundStyle(.secondary)', "raw-colour"),
    ('view.tint(on ? .primary : .surface)', "raw-colour"),
    ('let fill: Color = .white', "raw-colour"),
    ('view.padding(13)', "raw-size"),
    ('view.padding(.top, 4)', "raw-size"),
    ('VStack(spacing: 7) {}', "raw-size"),
    ('RoundedRectangle(cornerRadius: 9)', "raw-size"),
    ('view.cornerRadius(9)', "raw-size"),
    ('view.frame(width: 72)', "raw-size"),
    ('view.frame(maxWidth: .infinity, minHeight: 56)', "raw-size"),
    ('Spacer(minLength: 7)', "raw-size"),
    ('view.font(.system(size: 12))', "raw-font"),
    ('view.font(.caption)', "raw-font"),
    ('let f = Font.system(size: 12)', "raw-font"),
    ('view.lineLimit(1)', "line-limit"),
    ('view.minimumScaleFactor(0.5)', "line-limit"),
    ('WKWebView()', "web-view"),
    ('@AppStorage var x = 0', "letter-storage"),
    ('@SceneStorage var x = 0', "letter-storage"),
    ('UserDefaults.standard.set(x, forKey: key)', "user-defaults"),
    ('print(x)', "logging"),
    ('NSLog(format)', "logging"),
    ('os_log(format)', "logging"),
    ('let log = Logger(', "logging"),
    ('dump(letter)', "dump"),
    ('let m = Mirror(reflecting: letter)', "dump"),
    ('let e = RedactionEngine(', "safety-internals"),
    ('ExplainRequest.make(', "safety-internals"),
    ('QuoteGuard.', "safety-internals"),
    ('AllowlistGuard.', "safety-internals"),
    ('ResultRouting.', "safety-internals"),
    ('let r = LetterResult(alreadyGuarded: nil)', "letter-result"),
    ('let r: LetterResult = .init(alreadyGuarded: nil)', "letter-result"),
    ('view.alignment(.left)', "left-right"),
    ('label.textAlignment = NSTextAlignment.right', "left-right"),
    ('let l = Locale.current', "phone-locale"),
    ('let l = Locale.autoupdatingCurrent', "phone-locale"),
    ('URLSession.shared', "network"),
    ('let s = URLSession(configuration: c)', "network"),
]

CLEAN = [
    'Text(copy)',
    'Text(quote)',
    'Text(verbatim: quote)',
    'Text(l10n.text(.langContinue))',
    'Button(l10n.text(.langContinue), action: onContinue)',
    'view.accessibilityLabel(title).identified(by: .langContinue)',
    'Color(.bg)',
    'Color(.textPrimary)',
    'Color(selected ? .bg : .surface)',
    'Color(token)',
    'Color.clear',
    'view.foregroundStyle(Color(.textPrimary))',
    'PrimaryButton(title, symbol: .paperplane, action: send)',
    'if role == .primary {}',
    'VStack(spacing: 0) {}',
    'VStack(alignment: .leading, spacing: Space.s4) {}',
    'view.padding()',
    'view.padding(.horizontal, Space.screenMargin)',
    'view.padding(0)',
    'RoundedRectangle(cornerRadius: Radius.card)',
    'view.frame(minHeight: Size.button)',
    'view.frame(width: Size.thumbnail.width, height: Size.thumbnail.height)',
    'view.frame(maxWidth: .infinity, alignment: .leading)',
    'view.typeStyle(.paragraph)',
    'let joined = parts.joined(separator: "\\n")',
    'TextField("", text: $value)',
    'view.environment(\\.locale, Locale(identifier: "nb"))',
    '// Text("Hei") and print(x) are only words here',
    '/* Color.red\n   .padding(13) /* nested */ URLSession.shared */',
    'let preview = sprint(x)',
    'let n: LetterResult? = nil',
]

# Review round 1: each line is one violation in a screen.
REVIEW_LINES = [
    *((f"view.background({value})", "raw-colour") for value in (
        "Color(UIColor.secondarySystemBackground)", "Color(UIColor.separator)",
        "UIColor.darkGray", "UIColor.tertiaryLabel", "UIColor.link")),
    *((f"view.foregroundStyle({value})", "raw-colour")
      for value in (".tint", ".link", ".placeholder", ".separator")),
    ("view.background(.background)", "raw-colour"),
    ("view.background(.regularMaterial)", "raw-colour"),
    ("view.overlay(.secondary)", "raw-colour"),
    ("let c: Color = .secondary", "raw-colour"),
    ("private let circle: CGFloat = 44", "raw-size"),
    ("view.frame(width: 44)", "raw-size"),
    ("@ScaledMetric private var icon: CGFloat = 44", "raw-size"),
    ("let gap = 13.0", "raw-size"),
    ("view.safeAreaPadding(16)", "raw-size"),
    ("view.contentMargins(20)", "raw-size"),
    ("view.listRowInsets(.init(top: 3, leading: 0, bottom: 0, trailing: 0))", "raw-size"),
    ("view.lineSpacing(3)", "raw-size"),
    ("view.offset(x: 3)", "raw-size"),
    ("view.shadow(radius: 8)", "raw-size"),
    ("view.stroke(Color(.border), lineWidth: 7)", "raw-size"),
    ("view.dynamicTypeSize(.large)", "raw-font"),
    ("view.dynamicTypeSize(...DynamicTypeSize.xxxLarge)", "raw-font"),
    ("view.environment(\\.lineLimit, 1)", "line-limit"),
    ("view.environment(\\.minimumScaleFactor, 0.5)", "line-limit"),
    ("view.environment(\\.font, .caption)", "raw-font"),
    ("let f = Font.caption", "raw-font"),
    ("view.fontWeight(.bold)", "raw-font"),
    ("label.numberOfLines = 1", "line-limit"),
    ("items.forEach(print)", "logging"),
]

# Ordinary SwiftUI that a screen or a component is expected to contain.
REALISTIC = {
    "card": """
struct Card<Content: View>: View {
  @ViewBuilder let content: Content
  var body: some View {
    VStack(alignment: .leading, spacing: Space.s3) { content }
      .padding(Space.cardPadding)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(Color(.surface), in: .rect(cornerRadius: Radius.card))
      .overlay {
        RoundedRectangle(cornerRadius: Radius.card)
          .strokeBorder(Color(.border), lineWidth: Size.edge)
      }
      .shadow(
        color: Color(.textPrimary).opacity(Elevation.opacity), radius: Elevation.radius,
        y: Elevation.offset)
  }
}
""",
    "pressed button": """
struct Style: ButtonStyle {
  @Environment(\\.isEnabled) private var isEnabled
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .typeStyle(.headline)
      .foregroundStyle(Color(.onPrimary))
      .frame(maxWidth: .infinity, minHeight: Size.button)
      .background(
        Color(configuration.isPressed ? .primaryPressed : .primary),
        in: .rect(cornerRadius: Radius.control))
      .opacity(isEnabled ? 1 : 0)
  }
  private var fill: Color {
    switch state {
    case .pressed: Color(.primaryPressed)
    default: Color.clear
    }
  }
  private var other: Color {
    Color(state == .pressed ? .primaryPressed : .primary)
  }
}
""",
    "ring": """
RoundedRectangle(cornerRadius: Radius.control)
  .inset(by: -Size.ringGap)
  .stroke(Color(.focusRing), lineWidth: isFocused ? Size.ring : 0)
  .background(alignment: .top) { Color.clear }
  .toolbarBackground(.visible, for: .navigationBar)
  .overlay(alignment: .topTrailing) {
    Circle().fill(Color(.primary))
  }
""",
    "chip": """
HStack(spacing: Space.s1) {
  Image(systemName: Symbol.lockFill.name)
  Text(label)
}
.typeStyle(.headline)
.lineSpacing(Space.chipLine)
.padding(.vertical, Space.s1)
.padding(.horizontal, Space.s2)
.foregroundStyle(Color(.chipText))
.background(Color(.chipBg), in: .rect(cornerRadius: Radius.chip))
.animation(.easeInOut(duration: Motion.fade), value: isShown)
""",
    "accessibility size switch": """
struct Row: View {
  @Environment(\\.dynamicTypeSize) private var dynamicTypeSize
  var body: some View {
    let layout =
      dynamicTypeSize >= .accessibility3
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.s2))
      : AnyLayout(HStackLayout(spacing: Space.iconText))
    layout {
      if dynamicTypeSize.isAccessibilitySize { Text(title) }
      ForEach(items.prefix(3), id: \\.self) { item in Text(item).zIndex(2) }
      if #available(iOS 18, *) { Text(title) }
    }
    .task { try? await Task.sleep(for: .seconds(4)) }
    .layoutPriority(1)
    .accessibilitySortPriority(2)
  }
  let image = UIImage(cgImage: page, scale: 1, orientation: .right)
}
""",
}

# One entry per name the checker knows, written out here so that dropping a name fails.
NAMES = {
    "literal-string": [
        *(f'{name}("x")' for name in (
            "Text Button Label Link Toggle TextField SecureField Picker DatePicker Stepper "
            "Slider Section NavigationLink Menu DisclosureGroup LabeledContent ProgressView "
            "Gauge ContentUnavailableView GroupBox ControlGroup Tab Image LocalizedStringKey "
            "LocalizedStringResource NSLocalizedString AttributedString").split()),
        'String(localized: "x")',
        *(f'view.{name}("x")' for name in (
            "navigationTitle navigationSubtitle alert confirmationDialog help badge "
            "searchable accessibility accessibilityLabel accessibilityHint accessibilityValue "
            "accessibilityIdentifier accessibilityInputLabels accessibilityCustomContent "
            "accessibilityAction accessibilityRotor").split()),
        *(f'label.{name} = "x"' for name in (
            "accessibilityLabel accessibilityHint accessibilityValue accessibilityIdentifier "
            "text title placeholder").split()),
        *(f'Text({name}("x"))' for name in (
            "String LocalizedStringKey LocalizedStringResource AttributedString").split()),
        'Text(("x"))',
    ],
    "raw-colour": [
        *(f"let c = on ? .{name} : other" for name in (
            "red orange yellow green mint teal cyan blue indigo purple pink brown white gray "
            "black accentColor").split()),
        *(f"view.{name}(.link)" for name in (
            "foregroundStyle foregroundColor tint fill stroke strokeBorder background border "
            "shadow overlay accentColor listRowBackground listRowSeparatorTint "
            "toolbarBackground containerBackground presentationBackground").split()),
        *(f"let c: {name} = .link" for name in (
            "Color Color? UIColor AnyShapeStyle").split()),
        "var c: Color { .secondary }",
        "var c: Color {\n  switch s { case .a: .secondary }\n}",
        "func c() -> Color { return .primary }",
        "view.shadow(color: .link, radius: Elevation.radius)",
        "view.foregroundStyle(on ? Color(.primary) : .secondary)",
        "view.background(Color.primary)",
        "let c = UIColor.label",
        "let c = UIColor(dynamicProvider: provider)",
    ],
    "raw-size": [
        *(f"view.{name}(1)" for name in (
            "padding frame cornerRadius safeAreaPadding contentMargins listRowInsets "
            "lineSpacing offset shadow").split()),
        "EdgeInsets(top: 1, leading: 0, bottom: 0, trailing: 0)",
        *(f"Thing({name}: 1)" for name in (
            "spacing cornerRadius cornerSize minLength lineWidth").split()),
        "let opacity = 0.12",
        "let two = 2",
    ],
    "raw-font": [
        "view.font(style)", "view.fontWeight(w)", "view.bold()", "view.dynamicTypeSize(s)",
        "let f = Font.body", "let f = UIFont.self",
        "view.environment(\\.font, f)", "view.environment(\\.dynamicTypeSize, s)",
        "view.transformEnvironment(\\.font) { _ in }",
    ],
    "line-limit": [
        "view.lineLimit(n)", "view.minimumScaleFactor(n)", "label.numberOfLines = n",
        "view.environment(\\.lineLimit, n)", "view.environment(\\.minimumScaleFactor, n)",
    ],
    "logging": [
        *(f"items.forEach({name})" for name in "print debugPrint NSLog os_log".split()),
        "let l: Logger", "Logger.shared.info(m)", "import OSLog", "let l = OSLog.default",
    ],
    "safety-internals": [
        f"let t: {name}.Type" for name in (
            "RedactionEngine QuoteGuard DateGuard AllowlistGuard ResultRouting").split()
    ],
    "web-view": ["import WebKit", "let v: WKWebView"],
    "phone-locale": [
        "let l = Locale.current", "let l = Locale.autoupdatingCurrent",
        "let l = Locale.preferredLanguages",
    ],
    "left-right": [
        "view.padding(.left)", "view.padding(.right)",
        *(f"let a = {name}.left" for name in (
            "TextAlignment NSTextAlignment UIRectEdge").split()),
    ],
}


# Only what the rule about App/Debug reads.
PROJECT = """targets:
  Brevhjelp:
    settings:
      configs:
        Debug:
          INFOPLIST_FILE: Config/App-Debug.plist
        Release:
          INFOPLIST_FILE: Config/App-Release.plist
          # A comment.
          EXCLUDED_SOURCE_FILE_NAMES: "$(SRCROOT)/App/Debug/*"
  AppTests:
    type: bundle.unit-test
"""

# Each line is one violation, in the app and in the package.
LEAKS = {
    "pasteboard": (
        "UIPasteboard.general.string = text", "PasteButton(payloadType: String.self) { _ in }",
        "view.textSelection(.enabled)", "view.copyable([text])", "view.cuttable(for: String.self) { [] }",
        "view.onCopyCommand { [] }"),
    "spotlight": (
        "import CoreSpotlight", "CSSearchableIndex.default()",
        "let a = CSSearchableItemAttributeSet()", "import AppIntents", "import Intents"),
    "sharing": (
        "ShareLink(item: text)", "UIActivityViewController(activityItems: [], applicationActivities: nil)",
        "UIDocumentInteractionController(url: file)", "view.fileExporter(isPresented: $on)",
        "view.draggable(text)", "view.onDrag { provider }", "MFMailComposeViewController()",
        "MFMessageComposeViewController()", "UIPrintInteractionController.shared"),
    "user-activity": (
        "NSUserActivity(activityType: type)", "view.userActivity(type) { _ in }",
        "view.onContinueUserActivity(type) { _ in }"),
    "photo-library": (
        "import PhotosUI", "import Photos", "PhotosPicker(selection: $items) {}",
        "PHPhotoLibrary.shared()", "PHPickerViewController(configuration: c)",
        "UIImagePickerController()", "UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)"),
}
OPENINGS = (
    "openURL(address)", "@Environment(\\.openURL) private var open",
    "UIApplication.shared.open(address)", "Link(destination: address) { label }",
    "text.link = address")
OPENING_FILES = (
    "App/DesignSystem/Components/ContactBlock.swift",
    "App/Screens/Onboarding/CameraDeniedView.swift",
    "DocumentCore/Sources/PrivacyUI/SensitiveText.swift")


class Base(unittest.TestCase):
    def root(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        root = Path(tmp.name)
        self.write(root, "App/DesignSystem/ColorToken.swift", TOKENS)
        self.plists(root)
        self.write(root, "project.yml", PROJECT)
        return root

    def write(self, root, path, text):
        target = root / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(text, encoding="utf-8")

    def plists(self, root, debug=None, release=None):
        debug = debug if debug is not None else {
            "BHExplainEndpoint": "http://127.0.0.1:8787/v1/explain"}
        release = release if release is not None else {"BHExplainEndpoint": ""}
        for name, value in (("Debug", debug), ("Release", release)):
            target = root / f"Config/App-{name}.plist"
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(plistlib.dumps(value))

    def found(self, text, path="App/Screens/X.swift"):
        root = self.root()
        self.write(root, path, text)
        return [(v.path, v.line, v.rule) for v in rules.check(root)]


class SourceRuleTests(Base):
    def test_each_violation_line_is_one_violation(self):
        for line, rule in VIOLATIONS:
            with self.subTest(line=line):
                self.assertEqual(self.found("import SwiftUI\n" + line + "\n"),
                                 [("App/Screens/X.swift", 2, rule)])

    def test_clean_file_has_no_violation(self):
        for line in CLEAN:
            with self.subTest(line=line):
                self.assertEqual(self.found(line + "\n"), [])
        self.assertEqual(self.found("\n".join(CLEAN) + "\n"), [])

    def test_call_split_over_lines_is_caught_at_the_literal_or_number(self):
        for text, line, rule in [
            ('Text(\n  "Hei"\n)\n', 2, "literal-string"),
            ('view\n  .padding(\n    .top,\n    13)\n', 4, "raw-size"),
            ('view.foregroundStyle(\n  .blue)\n', 2, "raw-colour"),
            ('Color(\n  .systemBackground)\n', 1, "raw-colour"),
            ('ExplainRequest\n  .make(\n', 1, "safety-internals"),
        ]:
            with self.subTest(text=text):
                self.assertEqual(self.found(text), [("App/Screens/X.swift", line, rule)])

    def test_multiline_and_raw_strings_are_literals(self):
        for text in ('Text("""\n  Hei\n  """)\n', 'Text(#"Hei "du""#)\n'):
            with self.subTest(text=text):
                self.assertEqual([r for _, _, r in self.found(text)], ["literal-string"])

    def test_comment_marker_inside_a_string_does_not_hide_the_code_after_it(self):
        self.assertEqual(self.found('let u = url("//"); print(u)\n', "App/Model/X.swift"),
                         [("App/Model/X.swift", 1, "logging")])

    def test_code_inside_interpolation_is_checked(self):
        self.assertEqual(self.found('let s = "\\(Locale.current)"\n', "App/Model/X.swift"),
                         [("App/Model/X.swift", 1, "phone-locale")])

    def test_outside_view_folders_only_shown_strings_are_literals(self):
        self.assertEqual(self.found('let key = "historyEnabled"\n', "App/Model/X.swift"), [])
        self.assertEqual(self.found('Text("Hei")\n', "App/Model/X.swift"),
                         [("App/Model/X.swift", 1, "literal-string")])
        for line in ('Image(systemName: "gear")', 'label.accessibilityLabel = "Lukk"'):
            with self.subTest(line=line):
                self.assertEqual(self.found(line + "\n", "App/Model/X.swift"),
                                 [("App/Model/X.swift", 1, "literal-string")])

    def test_view_folders(self):
        for path in ("App/Screens/A/B.swift", "App/DesignSystem/Components/B.swift",
                     "App/RootView.swift"):
            with self.subTest(path=path):
                self.assertEqual(self.found('let t = "Hei"\n', path),
                                 [(path, 1, "literal-string")])

    def test_debug_is_exempt_from_the_literal_rules_only(self):
        path = "App/Debug/X.swift"
        for line in ('Text("Hei")', 'Color.red', 'view.padding(13)'):
            with self.subTest(line=line):
                self.assertEqual(self.found(line + "\n", path), [])
        for line, rule in [("print(x)", "logging"), ("view.lineLimit(1)", "line-limit"),
                           ("view.font(.caption)", "raw-font"),
                           ("UserDefaults.standard", "user-defaults"),
                           ("URLSession.shared", "network")]:
            with self.subTest(line=line):
                self.assertEqual(self.found(line + "\n", path), [(path, 1, rule)])

    def test_user_defaults_is_allowed_in_three_files(self):
        for name in ("AppSettings", "UsageCounters", "Dependencies"):
            self.assertEqual(self.found("let d: UserDefaults\n", f"App/Model/{name}.swift"), [])
        for path in ("App/Model/AppModel.swift", "App/Screens/AppSettings.swift"):
            self.assertEqual(self.found("let d: UserDefaults\n", path),
                             [(path, 1, "user-defaults")])

    def test_letter_result_is_built_only_under_history(self):
        line = "let r = LetterResult(alreadyGuarded: nil)\n"
        self.assertEqual(self.found(line, "App/History/HistoryStore.swift"), [])
        self.assertEqual(self.found(line, "App/Model/X.swift"),
                         [("App/Model/X.swift", 1, "letter-result")])
        self.assertEqual(self.found(line, "App/Debug/X.swift"),
                         [("App/Debug/X.swift", 1, "letter-result")])

    def test_only_the_deletion_question_has_an_alert_that_deletes(self):
        red = "  Button(role: .destructive) { delete() } label: { label }\n"
        cancel = "  Button(role: .cancel) {} label: { label }\n"
        alert = "view\n.alert(Text(verbatim: title), isPresented: Binding { on } set: { on = $0 })"
        path = "App/Screens/X.swift"
        for text in (f"{alert} {{\n{red}{cancel}}}\n",
                     f"{alert} {{ page in\n{red}}} message: {{ note }}\n",
                     f"{alert} {{\n{cancel}}} message: {{\n{red}}}\n",
                     f"view\n.alert(title, isPresented: $on, actions: {{\n{red}}})\n"):
            with self.subTest(text=text):
                self.assertEqual(self.found(text), [(path, 2, "deleting-alert")])
                self.assertEqual(
                    self.found(text, "App/Screens/History/DeletionQuestion.swift"), [])
        for text in (f"{alert} {{\n{cancel}}}\n{red}",
                     f"view.confirmationDialog(title, isPresented: $on) {{\n{red}}}\n", red):
            with self.subTest(text=text):
                self.assertEqual(self.found(text), [])

    def test_only_the_screens_that_ask_delete(self):
        path = "App/Screens/X.swift"
        calls = ("await model.history.delete(id)", "await history.deleteAll()",
                 "await model.history.turnOffAndDelete()", "await model.deleteEverything()",
                 "await store?.delete(id)", "await stores[0].delete (id)",
                 "Button(action: model.deleteEverything) {}")
        for call in calls:
            with self.subTest(call=call):
                self.assertEqual(self.found(f"{call}\n"), [(path, 1, "deleting-call")])
                for allowed in rules.DELETING_SCREENS:
                    self.assertEqual(self.found(f"{call}\n", allowed), [])
                self.assertEqual(self.found(f"{call}\n", "App/Model/X.swift"), [])
        self.assertEqual(self.found("await model.history\n  .deleteAll()\n"),
                         [(path, 2, "deleting-call")])
        for line in ("case .delete(let delete): show(delete)", "Page(lastButton: .delete(onDelete))",
                     "return .delete { ask() }", "let question = deleteAll()"):
            with self.subTest(line=line):
                self.assertEqual(self.found(line + "\n"), [])

    def test_the_deleting_screens_exist(self):
        for path in rules.DELETING_SCREENS:
            self.assertTrue((ROOT / path).is_file(), path)

    def test_the_phones_languages_are_read_only_by_system_words(self):
        line = "let l = Locale.preferredLanguages\n"
        self.assertEqual(self.found(line, "App/Localization/SystemWords.swift"), [])
        for path in ("App/Localization/AppLanguage.swift", "App/Model/SystemWords.swift",
                     "App/Screens/SystemWords.swift", "App/Debug/X.swift"):
            with self.subTest(path=path):
                self.assertEqual(self.found(line, path), [(path, 1, "phone-locale")])
        for name in ("current", "autoupdatingCurrent"):
            with self.subTest(name=name):
                path = "App/Localization/SystemWords.swift"
                self.assertEqual(self.found(f"let l = Locale.{name}\n", path),
                                 [(path, 1, "phone-locale")])

    def test_dump_is_banned_everywhere(self):
        for path in ("App/History/X.swift", "App/Debug/X.swift"):
            self.assertEqual(self.found("dump(x)\n", path), [(path, 1, "dump")])

    def test_font_is_set_only_by_type_style(self):
        self.assertEqual(
            self.found("content.font(.body)\n", "App/DesignSystem/TypeStyle.swift"), [])

    def test_generated_files_are_exempt(self):
        self.assertEqual(
            self.found('enum L10nKey: String { case print = "Text(x)" }\nprint(x)\n',
                       "App/Localization/L10nKey.swift"), [])


class ReviewRuleTests(Base):
    def test_each_quoted_line_is_one_violation_in_a_screen(self):
        for line, rule in REVIEW_LINES:
            with self.subTest(line=line):
                self.assertEqual(self.found(line + "\n"), [("App/Screens/X.swift", 1, rule)])

    def test_every_name_is_caught(self):
        for rule, lines in NAMES.items():
            # Outside the view folders, so that only the named call can catch a literal.
            path = "App/Model/X.swift" if rule == "literal-string" else "App/Screens/X.swift"
            for line in lines:
                with self.subTest(line=line):
                    self.assertEqual({r for _, _, r in self.found(line + "\n", path)}, {rule})

    def test_styles_that_choose_no_colour_are_allowed(self):
        for name in ("clear", "visible", "hidden", "automatic"):
            with self.subTest(name=name):
                self.assertEqual(
                    self.found(f"view.toolbarBackground(.{name}, for: .navigationBar)\n"), [])

    def test_realistic_swiftui_is_clean(self):
        for name, text in REALISTIC.items():
            for path in ("App/Screens/X.swift", "App/DesignSystem/Components/X.swift"):
                with self.subTest(name=name, path=path):
                    self.assertEqual(self.found(text, path), [])

    def test_calls_that_take_no_size_may_hold_numbers(self):
        for name in ("prefix suffix dropFirst dropLast zIndex layoutPriority "
                     "accessibilitySortPriority seconds milliseconds").split():
            with self.subTest(name=name):
                self.assertEqual(self.found(f"items.{name}(3)\n"), [])
        self.assertEqual(self.found("if #available(iOS 18, *) {}\n"), [])
        self.assertEqual(self.found("let a = 0\nlet b = 1\nlet c = 1.0\n"), [])

    def test_loose_numbers_are_allowed_outside_the_view_folders(self):
        self.assertEqual(self.found("let limit = 40_000\n", "App/Model/X.swift"), [])

    def test_token_files_may_name_colours(self):
        for name in ("Metrics", "TypeStyle", "Symbol"):
            self.assertEqual(
                self.found("let c: Color = .primary\n", f"App/DesignSystem/{name}.swift"), [])


class LeakRuleTests(Base):
    PATHS = ("App/Screens/X.swift", "App/Debug/X.swift", "DocumentCore/Sources/PrivacyUI/X.swift")

    def test_nothing_leaves_by_another_door(self):
        for rule, lines in LEAKS.items():
            for line in lines:
                for path in self.PATHS:
                    with self.subTest(line=line, path=path):
                        self.assertEqual(self.found(line + "\n", path), [(path, 1, rule)])

    def test_an_address_is_opened_only_in_the_named_files(self):
        for line in OPENINGS:
            for path in self.PATHS:
                with self.subTest(line=line, path=path):
                    self.assertEqual(self.found(line + "\n", path), [(path, 1, "open-url")])
            for path in OPENING_FILES:
                with self.subTest(line=line, path=path):
                    self.assertEqual(self.found(line + "\n", path), [])

    def test_the_opening_files_exist_and_open_something(self):
        self.assertEqual(rules.OPENING_FILES, set(OPENING_FILES))
        for path in OPENING_FILES:
            self.assertIn("openURL", (ROOT / path).read_text(encoding="utf-8"), path)

    def test_what_only_looks_like_a_leak_is_allowed(self):
        for line in ("view.textSelection(.disabled)", "QuietLink(title) { model.open(.settings) }",
                     "picker.open()", "view.onOpenURL { _ in }", "// UIPasteboard, openURL",
                     'log.write("ShareLink")', "let linked = a.link == b"):
            with self.subTest(line=line):
                self.assertEqual(self.found(line + "\n", "App/Model/X.swift"), [])

    def test_screens_do_not_turn_history_on_by_themselves(self):
        for line in ("await model.history.turnOn()", "await history\n  .turnOn()",
                     "Button(action: model.history.turnOn) {}",
                     "model.settings.historyEnabled = true", "settings.historyEnabled.toggle()"):
            with self.subTest(line=line):
                path = "App/Screens/X.swift"
                self.assertEqual([(p, r) for p, _, r in self.found(line + "\n", path)],
                                 [(path, "history-turn-on")])
                self.assertEqual(self.found(line + "\n", "App/Model/X.swift"), [])
        for line in ("await model.turnOnHistory()", "if model.settings.historyEnabled { save() }",
                     "let off = settings.historyEnabled == false"):
            with self.subTest(line=line):
                self.assertEqual(self.found(line + "\n"), [])

    def test_a_settings_store_is_written_only_in_the_named_files(self):
        calls = ("dependencies.defaults.set(true, forKey: key)",
                 "model.defaults\n  .removeObject(forKey: key)",
                 "defaults?.defaults.removePersistentDomain(forName: name)",
                 "live.defaults.setValue(1, forKey: key)")
        allowed = ("App/Model/AppSettings.swift", "App/Model/UsageCounters.swift",
                   "App/Model/Dependencies.swift", "App/Model/AppModel.swift",
                   "App/Debug/DebugLaunch.swift")
        for call in calls:
            with self.subTest(call=call):
                self.assertEqual([r for _, _, r in self.found(call + "\n", "App/Model/X.swift")],
                                 ["defaults-write"])
                for path in allowed:
                    self.assertEqual(self.found(call + "\n", path), [])
        self.assertEqual(self.found("let on = a.defaults.bool(forKey: key)\n"), [])

    def test_the_app_gets_no_test_code(self):
        for path in ("DocumentCore/Tests/TestMaterial/GeneratedIDNumbers.swift", "TestSupport",
                     "AppTests"):
            line = f"      - {path}\n"
            for sources in (f"    sources:\n      - App\n{line}", f"    sources:\n{line}"):
                with self.subTest(path=path):
                    root = self.root()
                    self.write(root, "project.yml", PROJECT.replace(
                        "  Brevhjelp:\n", "  Brevhjelp:\n" + sources))
                    self.assertEqual([(v.path, v.rule) for v in rules.check(root)],
                                     [("project.yml", "test-code-in-app")])
            root = self.root()
            self.write(root, "project.yml", PROJECT + "    sources:\n" + line)
            self.assertEqual(rules.check(root), [], "a test target may have it")

    def test_release_leaves_the_debug_folder_out(self):
        line = '          EXCLUDED_SOURCE_FILE_NAMES: "$(SRCROOT)/App/Debug/*"\n'
        for name, text in (
                ("gone", PROJECT.replace(line, "")),
                ("commented", PROJECT.replace(line, "          # " + line.strip() + "\n")),
                ("in Debug", PROJECT.replace(line, "").replace("        Debug:\n", "        Debug:\n" + line)),
                ("another folder", PROJECT.replace("App/Debug/*", "App/Other/*")),
                ("another target", PROJECT.replace(line, "") + "    settings:\n      configs:\n        Release:\n" + line)):
            with self.subTest(name=name):
                self.assertNotEqual(text, PROJECT)
                root = self.root()
                self.write(root, "project.yml", text)
                self.assertEqual([(v.path, v.rule) for v in rules.check(root)],
                                 [("project.yml", "debug-in-release")])
        root = self.root()
        (root / "project.yml").rename(root / "other.yml")
        self.assertEqual([(v.path, v.rule) for v in rules.check(root)],
                         [("project.yml", "debug-in-release")])


class PlistRuleTests(Base):
    def plist_rules(self, **kwargs):
        root = self.root()
        self.plists(root, **kwargs)
        return [(v.path, v.rule) for v in rules.check(root)]

    def test_loopback_debug_hosts_pass(self):
        for host in ("127.0.0.1", "localhost", "[::1]"):
            with self.subTest(host=host):
                url = f"http://{host}:8787/v1/explain"
                self.assertEqual(self.plist_rules(debug={"BHExplainEndpoint": url}), [])

    def test_other_debug_hosts_fail(self):
        for url in ("https://api.example.com/v1/explain", "http://127.0.0.1.example.com/x",
                    "http://127.0.0.1@example.com/x", "http://192.168.1.2:8787/x", ""):
            with self.subTest(url=url):
                self.assertEqual(self.plist_rules(debug={"BHExplainEndpoint": url}),
                                 [("Config/App-Debug.plist", "plist")])

    def test_release_endpoint_must_be_empty(self):
        for value in ({"BHExplainEndpoint": "http://127.0.0.1:8787/v1/explain"}, {}):
            with self.subTest(value=value):
                self.assertEqual(self.plist_rules(release=value),
                                 [("Config/App-Release.plist", "plist")])

    def test_release_has_no_transport_exception(self):
        value = {"BHExplainEndpoint": "",
                 "NSAppTransportSecurity": {"NSAllowsLocalNetworking": True}}
        self.assertEqual(self.plist_rules(release=value),
                         [("Config/App-Release.plist", "plist")])

    def test_missing_plist_fails(self):
        root = self.root()
        (root / "Config/App-Release.plist").rename(root / "Config/other.plist")
        self.assertEqual([(v.path, v.rule) for v in rules.check(root)],
                         [("Config/App-Release.plist", "plist")])


class CommandTests(Base):
    def run_tool(self, root):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = rules.main(["--check", "--root", str(root)])
        return code, out.getvalue()

    def test_reports_file_line_and_rule(self):
        root = self.root()
        self.write(root, "App/Screens/X.swift", "\nprint(x)\n")
        code, output = self.run_tool(root)
        self.assertEqual(code, 1)
        self.assertIn("App/Screens/X.swift:2: logging:", output)

    def test_repository_passes(self):
        self.assertEqual(self.run_tool(ROOT), (0, "app rules OK\n"))


if __name__ == "__main__":
    unittest.main()
