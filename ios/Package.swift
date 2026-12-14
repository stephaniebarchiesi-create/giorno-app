// swift-tools-version: 5.9
import Foundation
import PackageDescription

// Optional local checkout for Linux CI. Apple builds always use system CryptoKit.
var packages: [Package.Dependency] = []
var dependencies: [Target.Dependency] = []
var flags: [SwiftSetting] = []
#if os(Linux)
  if let path = ProcessInfo.processInfo.environment["SWIFT_CRYPTO_PATH"] {
    packages.append(.package(name: "swift-crypto", path: path))
    dependencies.append(.product(name: "Crypto", package: "swift-crypto"))
    flags.append(.define("CRYPTO_TEST"))
  }
#endif
let package = Package(
  name: "GiornoCore", platforms: [.iOS(.v17), .macOS(.v14)],
  dependencies: packages,
  targets: [
    .target(name: "GiornoCore", dependencies: dependencies, path: "Core"),
    .testTarget(
      name: "GiornoCoreTests", dependencies: ["GiornoCore"], path: "Tests",
      swiftSettings: flags),
  ])
