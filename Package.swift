// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Tegami", platforms: [.macOS(.v13)],
    targets: [
        .target(name: "Post"),
        .executableTarget(name: "Mac", dependencies: ["Post"])
    ])
