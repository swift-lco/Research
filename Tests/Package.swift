// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "ResearchTests",
    platforms: [
        .macOS(.v13),
    ],
    products: [
        .executable(
            name: "t_research",
            targets: ["ResearchTestFlows"]
        ),
    ],
    dependencies: [
        .package(path: ".."),
        .package(url: "https://github.com/swift-tooling/TestFlows.git", branch: "master"),
    ],
    targets: [
        .executableTarget(
            name: "ResearchTestFlows",
            dependencies: [
                .product(name: "Research", package: "Research"),
                .product(name: "TestFlows", package: "TestFlows"),
            ]
        ),
    ]
)
