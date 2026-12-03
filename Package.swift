// swift-tools-version: 6.0

//
//  Package.swift
//  Markdown
//
//  Copyright © 2026 Advandz Technologies, LLC.
//

import PackageDescription

let package = Package(
    name: "Markdown",
    platforms: [.macOS("26.0")],
    products: [
        .executable(name: "Markdown", targets: ["Markdown"]),
        .executable(name: "MarkdownQuickLook", targets: ["MarkdownQuickLook"]),
    ],
    targets: [
        // Rendering shared by the app and the QuickLook extension.
        .target(
            name: "MarkdownShared",
            path: "Sources/Shared",
            swiftSettings: [.unsafeFlags(["-application-extension"])]
        ),
        .executableTarget(
            name: "Markdown",
            dependencies: ["MarkdownShared"],
            path: "Sources/App"
        ),
        // The QuickLook preview extension. build-app.sh wraps it in an .appex inside the app.
        // Extensions start in NSExtensionMain rather than a main function, and may only use
        // extension-safe APIs.
        .executableTarget(
            name: "MarkdownQuickLook",
            dependencies: ["MarkdownShared"],
            path: "Sources/QuickLook",
            swiftSettings: [.unsafeFlags(["-application-extension"])],
            linkerSettings: [
                .linkedFramework("QuickLookUI"),
                .unsafeFlags(["-Xlinker", "-e", "-Xlinker", "_NSExtensionMain", "-application-extension"]),
            ]
        ),
        .testTarget(
            name: "MarkdownTests",
            dependencies: ["Markdown", "MarkdownShared"],
            path: "Tests/MarkdownTests"
        ),
    ],
    swiftLanguageModes: [.v5]
)
