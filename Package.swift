// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "DawnMac",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "DawnMac", targets: ["DawnMac"])
    ],
    targets: [
        .executableTarget(
            name: "DawnMac",
            path: "Sources/DawnMac",
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("AppKit"),
                .linkedFramework("ServiceManagement")
            ]
        )
    ]
)
