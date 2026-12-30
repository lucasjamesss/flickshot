// swift-tools-version:5.9
// Only for `swift test`. The apps are built from Flickshot.xcodeproj, which compiles the same Shared folder.
import PackageDescription

let package = Package(
    name: "FlickshotShared",
    platforms: [.macOS(.v14), .iOS(.v17)],
    targets: [
        .target(name: "Shared", path: "Shared"),
        .testTarget(name: "SharedTests", dependencies: ["Shared"], path: "Tests/SharedTests"),
    ]
)
