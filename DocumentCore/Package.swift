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

let testResources: [String: [Resource]] = [
  "LetterSchema": [.copy("Letters"), .copy("Vectors"), .copy("Contract")],
  "LetterPipeline": [.copy("Letters")],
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
        // LetterPipeline's inputs and outputs are types of the targets it depends on.
        dependencies: (name == "LetterPipeline" ? [name] + deps : [name])
          .map { .target(name: $0) },
        exclude: name == "Redaction" ? ["MustNotCompile"] : [],
        resources: testResources[name] ?? []
      ),
    ]
  } + [
    // End-to-end integration tests (architecture 9.4, 9.7): public API only, so they also
    // run in Release. The only test target that depends on every target.
    .testTarget(
      name: "PipelineTests",
      dependencies: edges.map { .target(name: $0.0) },
      resources: [.copy("Fixtures")]
    )
  ],
  swiftLanguageModes: [.v6]
)
