// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "BloodyTypo", platforms: [.macOS(.v14)],
    products: [.executable(name: "BloodyTypo", targets: ["BloodyTypo"])],
    targets: [
        .target(name: "TypingCore"),
        .executableTarget(name: "BloodyTypo", dependencies: ["TypingCore"],
                          resources: [.process("Resources")]),
        .testTarget(name: "TypingCoreTests", dependencies: ["TypingCore"])
    ])
