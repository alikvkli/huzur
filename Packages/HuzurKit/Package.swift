// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HuzurKit",
    defaultLocalization: "tr",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [.library(name: "HuzurKit", targets: ["HuzurKit"])],
    targets: [
        .target(name: "HuzurKit"),
        .testTarget(name: "HuzurKitTests", dependencies: ["HuzurKit"], exclude: ["Fixtures/diyanet_81_il.json"], resources: [.copy("Fixtures/RemoteBundles")]),
    ]
)
