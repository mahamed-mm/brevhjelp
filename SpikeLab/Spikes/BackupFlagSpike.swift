import SwiftUI

/// S3: V-E. Marks a directory excluded from backup, then writes a file inside it afterwards
/// and shows the resource values of both. Contents are a fixed dummy string.
struct BackupFlagSpike: View {
  @State private var report = "not run yet"

  var body: some View {
    Form {
      Section {
        Button("Create folder, set flag, write file") { report = Self.run() }
      }
      Section("Resource values") {
        Text(report)
          .font(.system(.footnote, design: .monospaced))
          .textSelection(.enabled)
      }
    }
    .navigationTitle("S3 Backup flag")
  }

  private static func run() -> String {
    do {
      let fm = FileManager.default
      let support = try fm.url(
        for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
      var folder = support.appendingPathComponent("Spike", isDirectory: true)
      try fm.createDirectory(at: folder, withIntermediateDirectories: true)
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      try folder.setResourceValues(values)
      let file = folder.appendingPathComponent("created-after-flag.txt")
      try Data("synthetic spike data".utf8).write(to: file)
      return [
        describe(folder),
        describe(file),
        "Note: the child file inherits nothing observable if its own flag is false;",
        "Brevhjelp sets the flag per file regardless (architecture 12).",
      ].joined(separator: "\n")
    } catch {
      return "failed: \(error)"
    }
  }

  private static func describe(_ url: URL) -> String {
    let flag = (try? url.resourceValues(forKeys: [.isExcludedFromBackupKey]))?
      .isExcludedFromBackup
    let text = flag.map { String($0) } ?? "nil"
    return "\(url.lastPathComponent): isExcludedFromBackup = \(text)"
  }
}
