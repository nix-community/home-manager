import Foundation

struct BrowserActivation: Codable, Equatable {
  let manifest: URL
  let token: UUID
}

struct BrowserRegistration: Codable, Equatable {
  let app: URL
  let buildFingerprint: Data

  func needsRefresh(after previous: BrowserRegistration?, missingHandler: Bool) -> Bool {
    missingHandler || self != previous
  }
}

struct BrowserConsent {
  private let marker: URL

  init(state: URL) {
    marker = state.appendingPathComponent("pending.json")
  }

  func isUnresolved(in session: UInt32) throws -> Bool {
    let pending: UInt32? = try readBrowserState(marker)
    return pending == session
  }

  @MainActor
  func request(in session: UInt32, change: () async throws -> Void) async throws {
    // Keep the marker until macOS completes the request, including a refusal.
    try writeBrowserState(session, to: marker)
    do {
      try await change()
    } catch {
      try FileManager.default.removeItem(at: marker)
      throw error
    }
    try FileManager.default.removeItem(at: marker)
  }
}

func writeBrowserState<Value: Encodable>(_ value: Value, to marker: URL) throws {
  try JSONEncoder().encode(value).write(to: marker, options: .atomic)
}

func readBrowserState<Value: Decodable>(_ marker: URL) throws -> Value? {
  do {
    return try JSONDecoder().decode(Value.self, from: Data(contentsOf: marker))
  } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
    return nil
  }
}

// A malformed cache can be rebuilt. Consent markers use the strict reader.
func readBrowserCache<Value: Decodable>(_ marker: URL) throws -> Value? {
  do {
    return try readBrowserState(marker)
  } catch is DecodingError {
    return nil
  }
}
