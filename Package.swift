// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "TabSwitcher",
    platforms: [.macOS(.v12)],
    targets: [
        .executableTarget(
            name: "TabSwitcher",
            path: "Sources/TabSwitcher"
        ),
        .testTarget(
            name: "TabSwitcherTests",
            dependencies: ["TabSwitcher"],
            path: "Tests/TabSwitcherTests"
        )
    ]
)
