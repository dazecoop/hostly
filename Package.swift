// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Hostly",
    platforms: [.macOS("15.0")],
    products: [.executable(name: "Hostly", targets: ["Hostly"])],
    targets: [
        .executableTarget(name: "Hostly"),
    ]
)
