import Darwin
import Foundation
import Security

@main
private struct DefaultBrowser {
  @MainActor
  static func main() async {
    let args = CommandLine.arguments
    do {
      if args.count == 6, args[1] == "--dispatch" {
        let handoff = BrowserHandoff(
          active: URL(fileURLWithPath: args[3]), state: URL(fileURLWithPath: args[4]))
        try handoff.dispatch(app: args[2], manifest: URL(fileURLWithPath: args[5]))
      } else if args.count == 3 {
        guard #available(macOS 12.0, *) else {
          throw BrowserError("macOS 12 or newer is required")
        }
        let handoff = BrowserHandoff(
          active: URL(fileURLWithPath: args[1]), state: URL(fileURLWithPath: args[2]))
        try await handoff.processLatest()
      } else {
        logBrowser("usage: home-manager-default-browser ACTIVE STATE")
        exit(2)
      }
    } catch {
      logBrowser(error.localizedDescription)
      exit(1)
    }
  }
}

@available(macOS 12.0, *)
@MainActor
func applyBrowserRequest(
  handoff: BrowserHandoff,
  activation: BrowserActivation,
  session: SecuritySessionId
) async throws {
  let selection = try BrowserSelection(manifest: activation.manifest)
  let routes = BrowserRoutes(target: selection.app)

  func requireCurrentActivation() throws {
    guard try handoff.current() == activation, graphicalConsoleSession() == session else {
      throw BrowserError("Active declaration or graphical session changed")
    }
  }

  func validateBeforeMutation() throws {
    try selection.validate(verifySignature: true)
    try requireCurrentActivation()
  }

  try requireCurrentActivation()
  try routes.prepareRegistration(fingerprint: selection.fingerprint, state: handoff.state) {
    try validateBeforeMutation()
  }
  if routes.isDefault { return }

  let consent = BrowserConsent(state: handoff.state)
  if try consent.isUnresolved(in: session) {
    logBrowser(
      "An earlier request did not complete. Resolve the macOS dialog or sign out before retrying.")
    return
  }

  do {
    try await requestBrowserHandlers(
      matches: routes.matchesScheme,
      set: { scheme in
        try validateBeforeMutation()
        try await consent.request(in: session) {
          try requireCurrentActivation()
          try await routes.requestDefault(for: scheme)
        }
        try requireCurrentActivation()
        try selection.validate(verifySignature: false)
      }
    )
  } catch {
    _ = routes.verifyDefaults()
    if case BrowserOfferError.unexpectedHandler(let scheme) = error {
      throw BrowserError("macOS selected another handler for \(scheme)")
    }
    throw error
  }
  guard routes.verifyDefaults() else { throw BrowserError("Both routes did not converge") }
}

struct BrowserError: LocalizedError {
  let message: String

  init(_ message: String) {
    self.message = message
  }

  var errorDescription: String? { message }
}

func logBrowser(_ message: String) {
  FileHandle.standardError.write(Data(("home-manager-default-browser: " + message + "\n").utf8))
}
