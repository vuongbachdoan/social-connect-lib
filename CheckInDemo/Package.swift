// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "CheckInDemo",
    platforms: [
        .macOS(.v13),
    ],
    dependencies: [
        .package(name: "social-connect-lib", path: "../"),
    ],
    targets: [
        .executableTarget(
            name: "CheckInDemo",
            dependencies: [
                .product(name: "SocialConnect", package: "social-connect-lib"),
            ]
        ),
    ]
)
