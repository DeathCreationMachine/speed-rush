// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SpeedRushCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "SpeedRushCore", targets: ["SpeedRushCore"])],
    targets: [
        .target(name: "SpeedRushCore", path: "Sources/SpeedRushCore"),
        .testTarget(name: "SpeedRushCoreTests", dependencies: ["SpeedRushCore"], path: "Tests/SpeedRushCoreTests")
    ]
)
