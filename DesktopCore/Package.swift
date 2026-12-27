// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DesktopCore",
    products: [.library(name: "DesktopCore", targets: ["DesktopCore"])],
    targets: [
        .target(name: "DesktopCore"),
        .testTarget(name: "DesktopCoreTests", dependencies: ["DesktopCore"]),
    ]
)
