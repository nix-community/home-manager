import CryptoKit
import Darwin
import Foundation
import Security

struct BrowserSelection {
  let app: URL
  let fingerprint: Data

  private let destination: URL
  private let sourceSignature: Data?

  init(manifest: URL) throws {
    let request = try JSONDecoder().decode(Request.self, from: Data(contentsOf: manifest))
    destination = URL(fileURLWithPath: request.destination, isDirectory: true)
    let installed = try BrowserBundle(destination)
    guard Set(webSchemes).isSubset(of: installed.schemes) else {
      throw BrowserError("Selected app does not declare both HTTP and HTTPS")
    }
    app = installed.url
    fingerprint = try installed.buildFingerprint()

    if let sourcePath = request.source {
      let source = try BrowserBundle(URL(fileURLWithPath: sourcePath, isDirectory: true))
      guard try source.buildFingerprint() == fingerprint else {
        throw BrowserError("Installed browser does not match the package's identity and version")
      }
      sourceSignature = try source.codeIdentity(verify: false)
    } else {
      sourceSignature = nil
    }
  }

  func validate(verifySignature: Bool) throws {
    let current = try BrowserBundle(destination)
    guard current.url == app, try current.buildFingerprint() == fingerprint else {
      throw BrowserError("Installed browser changed")
    }
    if let sourceSignature, try current.codeIdentity(verify: verifySignature) != sourceSignature {
      throw BrowserError("Installed browser does not match the package's signed build")
    }
  }
}

private struct Request: Decodable {
  let source: String?
  let destination: String
}

private struct BrowserBundle {
  let url: URL
  private let executable: URL
  let schemes: Set<String>
  private let plistDigest: Data

  init(_ url: URL) throws {
    self.url = canonical(url)
    let contents = self.url.appendingPathComponent("Contents")
    let data = try Data(contentsOf: contents.appendingPathComponent("Info.plist"))
    guard
      let plist = try PropertyListSerialization.propertyList(
        from: data, format: nil
      ) as? [String: Any],
      plist["CFBundlePackageType"] as? String == "APPL",
      let identifier = plist["CFBundleIdentifier"] as? String, !identifier.isEmpty,
      let version = plist["CFBundleVersion"] as? String, !version.isEmpty,
      let executableName = plist["CFBundleExecutable"] as? String,
      !executableName.isEmpty, !executableName.contains("/")
    else {
      throw BrowserError("Invalid app bundle at \(self.url.path)")
    }

    executable = contents.appendingPathComponent("MacOS").appendingPathComponent(executableName)
    let executableFile = canonical(executable)
    guard try executableFile.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true,
      FileManager.default.isExecutableFile(atPath: executableFile.path),
      let architectures = Bundle(url: self.url)?.executableArchitectures
    else {
      throw BrowserError("App executable is missing or is not runnable code at \(executable.path)")
    }
    if !supportsHostArchitecture(architectures) {
      throw BrowserError("App executable is incompatible with this Mac at \(executable.path)")
    }
    plistDigest = Data(SHA256.hash(data: data))
    let urlTypes = plist["CFBundleURLTypes"] as? [[String: Any]] ?? []
    schemes = Set(
      urlTypes.flatMap { ($0["CFBundleURLSchemes"] as? [String] ?? []).map { $0.lowercased() } })
  }

  func buildFingerprint() throws -> Data {
    // Hash the whole executable, including every architecture of a universal binary.
    let executableData = try Data(contentsOf: executable, options: .mappedIfSafe)
    var digest = SHA256()
    digest.update(data: plistDigest)
    digest.update(data: executableData)
    return Data(digest.finalize())
  }

  func codeIdentity(verify: Bool) throws -> Data {
    var code: SecStaticCode?
    let defaultFlags = SecCSFlags()
    let createStatus = SecStaticCodeCreateWithPath(url as CFURL, defaultFlags, &code)
    guard createStatus == errSecSuccess, let code else {
      throw BrowserError("Cannot inspect signing identity at \(url.path): \(createStatus)")
    }
    if verify {
      let verifyFlags = SecCSFlags(
        rawValue: UInt32(kSecCSCheckAllArchitectures | kSecCSStrictValidate | kSecCSCheckNestedCode)
      )
      let verifyStatus = SecStaticCodeCheckValidity(code, verifyFlags, nil)
      guard verifyStatus == errSecSuccess else {
        throw BrowserError("App signature did not verify at \(url.path): \(verifyStatus)")
      }
    }
    var result: CFDictionary?
    let infoFlags = SecCSFlags(rawValue: UInt32(kSecCSSigningInformation))
    let infoStatus = SecCodeCopySigningInformation(code, infoFlags, &result)
    guard infoStatus == errSecSuccess,
      let info = result as? [String: Any],
      let hash = info[kSecCodeInfoUnique as String] as? Data
    else {
      throw BrowserError("Cannot read signed code identity at \(url.path): \(infoStatus)")
    }
    return hash
  }
}

private func supportsHostArchitecture(_ architectures: [NSNumber]) -> Bool {
  let available = Set(architectures.map { $0.int32Value })
  #if arch(arm64)
    // Intel apps may be runnable with Rosetta. Let macOS decide that case.
    return available.contains(CPU_TYPE_ARM64) || available.contains(CPU_TYPE_X86_64)
  #else
    return available.contains(CPU_TYPE_X86_64)
  #endif
}

func canonical(_ url: URL) -> URL {
  url.standardizedFileURL.resolvingSymlinksInPath()
}

func sameFile(_ lhs: URL, _ rhs: URL) -> Bool {
  let left = canonical(lhs)
  let right = canonical(rhs)
  if left.path == right.path { return true }
  var leftInfo = stat()
  var rightInfo = stat()
  return stat(left.path, &leftInfo) == 0 && stat(right.path, &rightInfo) == 0
    && leftInfo.st_dev == rightInfo.st_dev && leftInfo.st_ino == rightInfo.st_ino
}
