// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "StudyBuddyFinder",
    platforms: [
        .macOS(.v13),
    ],
    dependencies: [
        .package(name: "social-connect-lib", path: "../"),
    ],
    targets: [
        .executableTarget(
            name: "StudyBuddyFinder",
            dependencies: [
                .product(name: "SocialConnect", package: "social-connect-lib"),
            ]
        ),
    ]
)
