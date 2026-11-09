// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "LumaMU",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "LumaCore", targets: ["LumaCore"]),
        .library(name: "LumaProtocols", targets: ["LumaProtocols"]),
        .library(name: "LumaPersistence", targets: ["LumaPersistence"]),
        .library(name: "LumaAutomation", targets: ["LumaAutomation"]),
        .library(name: "LumaUI", targets: ["LumaUI"]),
        .library(name: "LumaScriptRuntime", targets: ["LumaScriptRuntime"]),
        .executable(name: "LumaWorkspaceBenchmark", targets: ["LumaWorkspaceBenchmark"]),
    ],
    targets: [
        .target(name: "LumaCore"),
        .target(
            name: "LumaProtocols",
            dependencies: ["LumaCore"],
            linkerSettings: [.linkedFramework("Network"), .linkedFramework("Security")]
        ),
        .target(name: "LumaPersistence", dependencies: ["LumaCore", "LumaAutomation"]),
        .target(name: "LumaAutomation", dependencies: ["LumaCore"]),
        .target(
            name: "LumaScriptRuntime",
            dependencies: ["LumaCore"],
            linkerSettings: [.linkedFramework("JavaScriptCore"), .linkedFramework("Network")]
        ),
        .target(
            name: "LumaUI",
            dependencies: ["LumaCore", "LumaProtocols", "LumaPersistence", "LumaAutomation", "LumaScriptRuntime"],
            resources: [.process("Resources")],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("WebKit"),
                .linkedFramework("UserNotifications"),
            ]
        ),
        .target(
            name: "LumaTestSupport",
            dependencies: ["LumaCore"],
            path: "Tests/Support",
            linkerSettings: [.linkedFramework("Network"), .linkedFramework("Security")]
        ),
        .executableTarget(
            name: "LumaWorkspaceBenchmark",
            dependencies: ["LumaCore"],
            path: "Benchmarks/WorkspaceBenchmark"
        ),
        .testTarget(name: "LumaCoreTests", dependencies: ["LumaCore"]),
        .testTarget(name: "LumaProtocolsTests", dependencies: ["LumaProtocols", "LumaCore", "LumaTestSupport"]),
        .testTarget(name: "LumaPersistenceTests", dependencies: ["LumaPersistence", "LumaCore", "LumaAutomation", "LumaProtocols"]),
        .testTarget(name: "LumaAutomationTests", dependencies: ["LumaAutomation", "LumaCore", "LumaTestSupport"]),
        .testTarget(name: "LumaScriptRuntimeTests", dependencies: ["LumaScriptRuntime", "LumaTestSupport"]),
        .testTarget(name: "LumaUITests", dependencies: ["LumaUI", "LumaTestSupport"]),
    ]
)
