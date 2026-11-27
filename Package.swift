// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "social-connect-lib",
    platforms: [
        .iOS(.v16),
        .macOS(.v13),
    ],
    products: [
        .library(name: "SocialConnect", targets: ["SocialConnect"]),
    ],
    targets: [
        .target(name: "SocialConnect"),
        .testTarget(name: "SocialConnectTests", dependencies: ["SocialConnect"]),
    ],
    swiftLanguageVersions: [.v5]
)
