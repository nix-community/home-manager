import Foundation

enum TestError: Error {
  case declined
}

@main
struct OfferTests {
  @MainActor
  static func main() async throws {
    try testRegistration()
    try await testConsentRecovery()
    try await testRequests()
  }

  private static func testRegistration() throws {
    let app = URL(fileURLWithPath: "/Applications/Browser.app")
    let first = BrowserRegistration(app: app, buildFingerprint: Data([1]))
    let updated = BrowserRegistration(app: app, buildFingerprint: Data([2]))
    precondition(first.needsRefresh(after: nil, missingHandler: false))
    precondition(!first.needsRefresh(after: first, missingHandler: false))
    precondition(updated.needsRefresh(after: first, missingHandler: false))
    precondition(first.needsRefresh(after: updated, missingHandler: false))
    precondition(first.needsRefresh(after: first, missingHandler: true))

    let marker = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: marker) }
    try Data("incomplete".utf8).write(to: marker, options: .atomic)
    let malformedCache: BrowserRegistration? = try readBrowserCache(marker)
    precondition(malformedCache == nil)
  }

  @MainActor
  private static func testConsentRecovery() async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: root) }
    let marker = root.appendingPathComponent("pending.json")
    let consent = BrowserConsent(state: root)
    let session: UInt32 = 20

    func expectPending(_ expected: Bool, in session: UInt32) throws {
      let unresolved = try consent.isUnresolved(in: session)
      precondition(unresolved == expected)
    }

    try expectPending(false, in: session)
    try await consent.request(in: session) {
      try expectPending(true, in: session)
    }
    try expectPending(false, in: session)

    do {
      try await consent.request(in: session) {
        try expectPending(true, in: session)
        throw TestError.declined
      }
      preconditionFailure("Expected refusal")
    } catch TestError.declined {
      try expectPending(false, in: session)
    }

    try writeBrowserState(session, to: marker)
    try expectPending(true, in: session)
    try expectPending(false, in: session + 1)

    try Data("incomplete".utf8).write(to: marker, options: .atomic)
    do {
      _ = try consent.isUnresolved(in: session)
      preconditionFailure("A malformed consent marker must prevent another offer")
    } catch is DecodingError {}
  }

  @MainActor
  private static func testRequests() async throws {
    var selected: Set<String> = ["http", "https"]
    var requests: [String] = []

    func run(_ update: (String) throws -> Void) async throws {
      requests = []
      try await requestBrowserHandlers(
        matches: { selected.contains($0) },
        set: { scheme in
          requests.append(scheme)
          try update(scheme)
        })
    }

    try await run { _ in preconditionFailure("Already configured") }
    precondition(requests.isEmpty)

    selected = ["http"]
    try await run { selected.insert($0) }
    precondition(requests == ["https"])

    selected = []
    try await run { _ in selected = ["http", "https"] }
    precondition(requests == ["http"])

    selected = []
    do {
      try await run { _ in throw TestError.declined }
      preconditionFailure("Expected refusal")
    } catch TestError.declined {
      precondition(requests == ["http"])
    }

    // A new activation rechecks both routes following a completed refusal.
    try await run { selected.insert($0) }
    precondition(requests == ["http", "https"] && selected == ["http", "https"])

    selected = []
    do {
      try await run { _ in }
      preconditionFailure("Expected unexpected handler")
    } catch BrowserOfferError.unexpectedHandler("http") {
      precondition(requests == ["http"])
    }

    do {
      try await run {
        if $0 == "https" { throw TestError.declined }
        selected.insert($0)
      }
      preconditionFailure("Expected partial success")
    } catch TestError.declined {
      precondition(requests == ["http", "https"] && selected == ["http"])
    }

    try await run { selected.insert($0) }
    precondition(requests == ["https"] && selected == ["http", "https"])
  }
}
