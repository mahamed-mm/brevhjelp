import DiagnosticLog
import Foundation
import Security

public enum ContainerPurge {
  private static let log = Log(category: "ContainerPurge")

  public enum PurgeFailure: Error, Sendable { case incomplete }

  /// Caches and tmp.
  public static func scratchDirectories() -> [URL] {
    FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)
      + [FileManager.default.temporaryDirectory]
  }

  /// Empties the folders (Gate 7 V-B fallback). Called at launch and on Delete all data.
  public static func purgeScratch(directories: [URL]) throws {
    var failed = false
    for directory in directories {
      let items = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
      for item in items {
        do { try FileManager.default.removeItem(at: directory.appendingPathComponent(item)) } catch
        {
          failed = true
        }
      }
    }
    if failed {
      log.failure("scratch purge incomplete")
      throw PurgeFailure.incomplete
    }
  }

  /// Architecture 4.5 steps 2 to 6, each independent of the previous one's success.
  public static func purgeEverything(
    historyDirectory: URL, scratchDirectories: [URL] = scratchDirectories(), defaultsDomain: String
  ) {
    let defaults: UserDefaults? =
      defaultsDomain == Bundle.main.bundleIdentifier
      ? .standard : UserDefaults(suiteName: defaultsDomain)
    purgeEverything(
      historyDirectory: historyDirectory, scratchDirectories: scratchDirectories,
      urlCache: .shared, defaults: defaults, defaultsDomain: defaultsDomain)
    purgeKeychain()  // step 6; not injectable: the app's tests empty the test app's keychain
  }

  // MARK: - Internal, injectable

  /// Steps 2 to 5.
  static func purgeEverything(
    historyDirectory: URL, scratchDirectories: [URL], urlCache: URLCache,
    defaults: UserDefaults?, defaultsDomain: String
  ) {
    if FileManager.default.fileExists(atPath: historyDirectory.path) {
      do { try FileManager.default.removeItem(at: historyDirectory) } catch {
        log.failure("history purge failed")
      }
    }
    try? purgeScratch(directories: scratchDirectories)
    urlCache.removeAllCachedResponses()
    defaults?.removePersistentDomain(forName: defaultsDomain)
  }

  private static func purgeKeychain() {
    for secClass in [
      kSecClassGenericPassword, kSecClassInternetPassword, kSecClassKey, kSecClassCertificate,
      kSecClassIdentity,
    ] {
      let status = SecItemDelete([kSecClass as String: secClass] as CFDictionary)
      if status != errSecSuccess && status != errSecItemNotFound {
        log.failure("keychain purge failed", Int(status))
      }
    }
  }
}
