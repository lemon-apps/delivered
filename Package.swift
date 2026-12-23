// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Unsent",
    platforms: [
        .iOS("26.0"),
    ],
    products: [
        // An xtool project contains exactly one library product,
        // which xtool packs into the iOS app.
        .library(
            name: "Unsent",
            targets: ["Unsent"]
        ),
    ],
    targets: [
        .target(
            name: "Unsent"
        ),
    ]
)
