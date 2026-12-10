// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "VakitKit",
    defaultLocalization: "tr",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [.library(name: "VakitKit", targets: ["VakitKit"])],
    targets: [
        .target(name: "VakitKit"),
        .testTarget(name: "VakitKitTests", dependencies: ["VakitKit"], exclude: ["Fixtures/diyanet_81_il.json"], resources: [.copy("Fixtures/RemoteBundles")]),
    ]
)
