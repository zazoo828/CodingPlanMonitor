// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CodingPlanMonitor",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "CodingPlanMonitorCore", targets: ["CodingPlanMonitorCore"]),
        .executable(name: "CodingPlanMonitor", targets: ["CodingPlanMonitor"]),
    ],
    targets: [
        .target(
            name: "CodingPlanMonitorCore",
            path: ".",
            exclude: ["docs", "scripts", "Tests", "App", "Resources", "dist", "PROVIDER_API_RESEARCH.md", "README.md", "Package.swift"],
            sources: ["Models", "Providers", "Services", "Storage", "Views"]
        ),
        .executableTarget(
            name: "CodingPlanMonitor",
            dependencies: ["CodingPlanMonitorCore"],
            path: "App"
        ),
        .testTarget(
            name: "CodingPlanMonitorCoreTests",
            dependencies: ["CodingPlanMonitorCore"],
            path: "Tests",
            resources: [.copy("Fixtures")]
        ),
    ],
    swiftLanguageModes: [.v5]
)
