// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MetsubouCore",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "MetsubouCore", targets: ["MetsubouCore"])],
    targets: [
        .target(name: "MetsubouCore"),
        .testTarget(name: "MetsubouCoreTests", dependencies: ["MetsubouCore"]),
    ]
)
