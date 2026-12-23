// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "QuickQuota",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "QuickQuota", targets: ["QuickQuota"])],
    targets: [
        .executableTarget(name: "QuickQuota"),
        .testTarget(name: "QuickQuotaTests", dependencies: ["QuickQuota"]),
    ]
)
