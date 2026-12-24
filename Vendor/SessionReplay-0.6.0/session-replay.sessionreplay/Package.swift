// swift-tools-version: 5.9
import PackageDescription

let package = Package(
  name: "SessionReplay", platforms: [.iOS(.v15)],
  products: [.library(name: "SessionReplay", targets: ["SessionReplay"])],
  targets: [
    .target(name: "SessionReplay", path: "ios/Sources"),
    .testTarget(name: "SessionReplayTests", dependencies: ["SessionReplay"], path: "ios/Tests"),
  ])
