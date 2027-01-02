import AppKit
import CoreServices
import Foundation

@MainActor
struct BrowserRoutes {
  let target: URL
  private let workspace = NSWorkspace.shared

  var isDefault: Bool { webSchemes.allSatisfy(matchesScheme) }

  private func probeURL(for scheme: String) -> URL? {
    URL(string: "\(scheme)://example.invalid/")
  }

  private func handler(_ scheme: String) -> URL? {
    guard let url = probeURL(for: scheme) else { return nil }
    return workspace.urlForApplication(toOpen: url)
  }

  private func matches(_ url: URL?) -> Bool {
    url.map { sameFile($0, target) } ?? false
  }

  func matchesScheme(_ scheme: String) -> Bool {
    matches(handler(scheme))
  }

  func verifyDefaults() -> Bool {
    var allMatch = true
    for scheme in webSchemes {
      let selected = handler(scheme)
      if !matches(selected) {
        allMatch = false
        logBrowser("\(scheme) selects \(selected?.path ?? "no app"), expected \(target.path)")
      }
    }
    return allMatch
  }

  private func missingRegistration() -> String? {
    webSchemes.first { scheme in
      guard let url = probeURL(for: scheme) else { return true }
      return !workspace.urlsForApplications(toOpen: url).contains(where: { matches($0) })
    }
  }

  func prepareRegistration(
    fingerprint: Data,
    state: URL,
    beforeRegister: () throws -> Void
  ) throws {
    let cached = state.appendingPathComponent("registration.json")
    let expected = BrowserRegistration(app: target, buildFingerprint: fingerprint)
    let previous: BrowserRegistration? = try readBrowserCache(cached)
    guard expected.needsRefresh(after: previous, missingHandler: missingRegistration() != nil)
    else { return }

    // The stock installers materialize the bundle. Refresh only the selected
    // app if discovery lagged or the managed build changed.
    try beforeRegister()
    let status = LSRegisterURL(target as CFURL, true)
    guard status == 0 else {
      throw BrowserError(
        "Could not refresh Launch Services registration at \(target.path): \(status)")
    }
    if let scheme = missingRegistration() {
      throw BrowserError("Installed browser is not registered for \(scheme) at \(target.path)")
    }
    try writeBrowserState(expected, to: cached)
  }

  @available(macOS 12.0, *)
  func requestDefault(for scheme: String) async throws {
    // The SDK's imported async overload is not main-actor isolated.
    try await withCheckedThrowingContinuation { (completion: CheckedContinuation<Void, Error>) in
      workspace.setDefaultApplication(at: target, toOpenURLsWithScheme: scheme) { error in
        if let error {
          completion.resume(throwing: error)
        } else {
          completion.resume()
        }
      }
    }
  }
}
