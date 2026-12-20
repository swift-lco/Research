// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "Research",
    platforms: [
        .macOS(.v13),
    ],
    products: [
        .library(
            name: "Research",
            targets: [
                "Research"
            ]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/swift-lco/Primitives.git", branch: "master"),
    ],
    targets: [
        .target(
            name: "Research",
            dependencies: [
                .product(name: "Primitives", package: "Primitives"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)
