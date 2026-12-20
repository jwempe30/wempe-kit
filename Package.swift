// swift-tools-version: 6.4
// WempeKit (JOE-536, own repo since JOE-538): the house SwiftUI kit. Self-contained:
// no dependencies and nothing from any app. Latest OS only.
import PackageDescription

let package = Package(
    name: "WempeKit",
    platforms: [.iOS(.v27), .tvOS(.v27), .macOS(.v27)],
    products: [
        .library(name: "WempeKit", targets: ["WempeKit"]),
    ],
    targets: [
        .target(name: "WempeKit"),
        .testTarget(name: "WempeKitTests", dependencies: ["WempeKit"]),
    ]
)
