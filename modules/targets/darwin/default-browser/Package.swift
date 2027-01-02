// swift-tools-version: 6.0

import PackageDescription

let target = "HomeManagerDefaultBrowser"
let package = Package(
  name: target,
  platforms: Context.environment["MACOSX_DEPLOYMENT_TARGET"].map { [.macOS($0)] },
  products: [.executable(name: "home-manager-default-browser", targets: [target])],
  targets: [.executableTarget(name: target, path: ".")]
)
