// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Luma",
    defaultLocalization: "zh-Hans",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "Luma", targets: ["Luma"])],
    targets: [
        .target(name: "LumaKit"),
        .executableTarget(name: "Luma", dependencies: ["LumaKit"]),
        .testTarget(name: "LumaKitTests", dependencies: ["LumaKit"])
    ]
)
