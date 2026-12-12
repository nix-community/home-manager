let webSchemes = ["http", "https"]

enum BrowserOfferError: Error {
  case unexpectedHandler(String)
}

// Re-read each scheme before requesting it. macOS may update HTTPS when
// changing HTTP, and a declined HTTP request must never trigger another offer.
@MainActor
func requestBrowserHandlers(
  matches: (String) -> Bool,
  set: (String) async throws -> Void
) async throws {
  for scheme in webSchemes where !matches(scheme) {
    try await set(scheme)
    guard matches(scheme) else {
      throw BrowserOfferError.unexpectedHandler(scheme)
    }
  }
}
