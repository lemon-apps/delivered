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
            name: "Delivered",
            // Compiled into the app icon by actool (ship.sh); SwiftPM must not bundle it.
            exclude: ["Assets.xcassets"],
            resources: [
                .copy("PrivacyInfo.xcprivacy"),
                .copy("Resources/Fonts"),
                .copy("Resources/Themes"),
            ]
        ),
    ]
)
