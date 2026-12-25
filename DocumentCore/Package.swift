// swift-tools-version:6.0
import PackageDescription

let edges: [(String, [String])] = [
  ("Capture", []),
  ("DocumentText", []),
  ("Recognition", ["Capture", "DocumentText"]),
  ("Redaction", ["DocumentText"]),
  ("Schema", []),
  ("DiagnosticLog", []),
  ("ExplainClient", ["Redaction", "Schema", "DiagnosticLog"]),
  ("SecureStore", ["DiagnosticLog"]),
  ("PrivacyUI", ["Redaction"]),
  ("LetterSchema", ["Schema", "Redaction"]),
  ("LetterReview", ["DocumentText"]),
  ("LetterPipeline", ["DocumentText", "Redaction", "Schema", "ExplainClient", "LetterSchema"]),
]

/// The made-up letters, and what makes ID numbers and pages for tests. In no product, so the app
/// cannot have it; tools/check_architecture.py keeps it out of the targets above.
let testMaterial = "TestMaterial"

/// What the tests of a target need besides the target.
let testEdges: [String: [String]] = [
  "Capture": [testMaterial],
  "Recognition": [testMaterial],
  "Redaction": [testMaterial],
  "LetterSchema": [testMaterial],
  "LetterReview": [testMaterial],
  // Its inputs and outputs are types of the targets it depends on.
  "LetterPipeline": [
    testMaterial, "DocumentText", "Redaction", "Schema", "ExplainClient", "LetterSchema",
  ],
]

let package = Package(
  name: "DocumentCore",
  platforms: [.iOS(.v17)],
  products: edges.map { .library(name: $0.0, targets: [$0.0]) },
  targets: edges.flatMap { name, deps in
    [
      .target(name: name, dependencies: deps.map { .target(name: $0) }),
      .testTarget(
        name: "\(name)Tests",
        dependencies: ([name] + (testEdges[name] ?? [])).map { .target(name: $0) },
        exclude: name == "Redaction" ? ["MustNotCompile"] : [],
        resources: name == "LetterSchema" ? [.copy("Vectors"), .copy("Contract")] : []
      ),
    ]
  } + [
    .target(name: testMaterial, path: "Tests/TestMaterial", resources: [.copy("Letters")]),
    // End-to-end integration tests (architecture 9.4, 9.7): public API only, so they also
    // run in Release. The only test target that depends on every target.
    .testTarget(
      name: "PipelineTests",
      dependencies: (edges.map(\.0) + [testMaterial]).map { .target(name: $0) }
    ),
  ],
  swiftLanguageModes: [.v6]
)
