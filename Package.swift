// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Delivered",
    platforms: [
        .iOS("26.0"),
    ],
    products: [
        // An xtool project contains exactly one library product,
        // which xtool packs into the iOS app.
        .library(
            name: "Delivered",
            targets: ["Delivered"]
        ),
    ],
    targets: [
        .target(
            name: "Delivered"
        ),
    ]
)
