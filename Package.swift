// swift-tools-version: 6.3
import PackageDescription

let package = Package(
    name: "nochnoch",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .executable(
            name: "NochNoch",
            targets: ["nochnoch"]
        ),
    ],
    targets: [
        .executableTarget(
            name: "nochnoch"
        ),
        .testTarget(
            name: "nochnochTests",
            dependencies: ["nochnoch"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
