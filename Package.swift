// swift-tools-version: 5.9
import PackageDescription
import Foundation

// В свежих SDK macOS @State и другие property wrappers SwiftUI — макросы,
// а @Test в swift-testing тоже. Не все макрос-плагины поставляет
// Command Line Tools (плагины SwiftUI — только полный Xcode), поэтому
// при активном CLT подключаем недостающие каталоги плагинов явно.
let pluginSearchPaths = [
    // libTestingMacros.dylib для swift-testing
    "/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing",
    // libSwiftUIMacros.dylib для SwiftUI
    "/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/usr/lib/swift/host/plugins",
]

let pluginFlags: [String] = pluginSearchPaths.flatMap { path in
    FileManager.default.fileExists(atPath: path)
        ? ["-Xfrontend", "-plugin-path", "-Xfrontend", path]
        : []
}

let pluginSettings: [SwiftSetting] =
    pluginFlags.isEmpty ? [] : [.unsafeFlags(pluginFlags)]

let package = Package(
    name: "AllApp",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "AllApp",
            path: "Sources/AllApp",
            swiftSettings: pluginSettings
        ),
        .testTarget(
            name: "AllAppTests",
            dependencies: ["AllApp"],
            path: "Tests/AllAppTests",
            swiftSettings: pluginSettings
        ),
    ]
)
