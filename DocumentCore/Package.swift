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
        dependencies: [.target(name: name)],
        exclude: name == "Redaction" ? ["MustNotCompile"] : [],
        resources: name == "LetterSchema" ? [.copy("Letters"), .copy("Vectors")] : []
      ),
    ]
  } + [
    // End-to-end integration tests (architecture 9.4, 9.7): public API only, so they also
    // run in Release. The only test target allowed to depend on every target.
    .testTarget(
      name: "PipelineTests",
      dependencies: edges.map { .target(name: $0.0) },
      resources: [.copy("Fixtures")]
    )
  ],
  swiftLanguageModes: [.v6]
)
