// swift-tools-version:6.0
import PackageDescription

let edges: [(String, [String])] = [
  ("Capture", []),
  ("Recognition", ["Capture"]),
  ("Redaction", ["Recognition"]),
  ("Schema", []),
  ("ExplainClient", ["Redaction", "Schema"]),
  ("SecureStore", []),
  ("PrivacyUI", ["Redaction"]),
  ("LetterSchema", ["Schema", "Redaction"]),
  ("LetterReview", ["Recognition"]),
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
        resources: name == "LetterSchema" ? [.copy("Letters")] : []
      ),
    ]
  },
  swiftLanguageModes: [.v6]
)
