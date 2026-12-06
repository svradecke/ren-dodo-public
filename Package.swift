// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "RenDodoKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "RenameKit", targets: ["RenameKit"]),
    ],
    targets: [
        // Regeln, Vorschau und das Umbenennen auf der Platte – ohne Oberfläche, vollständig testbar.
        .target(name: "RenameKit"),
        .testTarget(name: "RenameKitTests", dependencies: ["RenameKit"]),
    ]
)
