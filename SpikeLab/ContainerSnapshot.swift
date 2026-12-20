import Foundation

/// Every file under the app's home directory with its size and modification date.
/// Contents are never read; only metadata is recorded.
struct ContainerSnapshot: Equatable {
  struct Entry: Equatable {
    let size: Int
    let modified: Date?
  }

  let entries: [String: Entry]

  static func take() -> ContainerSnapshot {
    take(root: URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true))
  }

  static func take(root: URL) -> ContainerSnapshot {
    let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]
    var result: [String: Entry] = [:]
    let rootPath = root.resolvingSymlinksInPath().path
    guard
      let enumerator = FileManager.default.enumerator(
        at: root.resolvingSymlinksInPath(), includingPropertiesForKeys: keys)
    else {
      return ContainerSnapshot(entries: [:])
    }
    for case let url as URL in enumerator {
      guard let values = try? url.resourceValues(forKeys: Set(keys)),
        values.isRegularFile == true
      else { continue }
      var path = url.path
      if path.hasPrefix(rootPath + "/") { path = String(path.dropFirst(rootPath.count + 1)) }
      result[path] = Entry(size: values.fileSize ?? 0, modified: values.contentModificationDate)
    }
    return ContainerSnapshot(entries: result)
  }

  /// Paths that differ between `self` (before) and `other` (after), sorted by path,
  /// each prefixed `added`, `removed` or `changed`.
  func diff(_ other: ContainerSnapshot) -> [String] {
    var found: [(path: String, label: String)] = []
    for (path, entry) in other.entries {
      if let old = entries[path] {
        if old != entry { found.append((path, "changed")) }
      } else {
        found.append((path, "added"))
      }
    }
    for path in entries.keys where other.entries[path] == nil {
      found.append((path, "removed"))
    }
    return found.sorted { $0.path < $1.path }.map { "\($0.label) \($0.path)" }
  }
}
