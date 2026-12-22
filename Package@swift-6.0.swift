// swift-tools-version:6.0
// Swift 6 and later build with this manifest, in the Swift 6 language mode. Swift 5.9 and 5.10 use Package.swift, which
// is the same apart from the language mode: keep the two in step.

import PackageDescription

let package = Package(
    name: "OleDataTypes",
    products: [
        .library(name: "OleDataTypes", targets: ["OleDataTypes"]),
    ],
    dependencies: [
        .package(url: "https://github.com/hughbe/CodePages", from: "1.0.2"),
        .package(url: "https://github.com/hughbe/DataStream", from: "2.1.5"),
        .package(url: "https://github.com/hughbe/WmfReader", from: "1.0.9"),
        .package(url: "https://github.com/hughbe/WindowsDataTypes", from: "1.2.3"),
    ],
    targets: [
        .target(name: "OleDataTypes", dependencies: ["CodePages", "DataStream", "WmfReader", "WindowsDataTypes"]),
        .testTarget(name: "OleDataTypesTests", dependencies: ["OleDataTypes"]),
    ],
    swiftLanguageModes: [.v6]
)
