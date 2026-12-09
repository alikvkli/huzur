// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HuzurKit",
    defaultLocalization: "tr",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [.library(name: "HuzurKit", targets: ["HuzurKit"])],
    targets: [
        .target(name: "HuzurKit", plugins: ["EmbedDefaultBundles"]),
        .plugin(name: "EmbedDefaultBundles", capability: .buildTool()),
        .testTarget(name: "HuzurKitTests", dependencies: ["HuzurKit"], exclude: ["Fixtures"]),
    ]
)
