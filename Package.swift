// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "REALFILMCorePackage",
    platforms: [
        .iOS(.v18),
        .macOS(.v15)
    ],
    products: [
        .library(name: "RealFilmCore", targets: ["RealFilmCore"])
    ],
    targets: [
        .target(
            name: "RealFilmCore",
            path: "Sources/RealFilmCore",
            resources: [
                .copy("Resources/Profiles")
            ]
        ),
        .testTarget(
            name: "RealFilmCoreTests",
            dependencies: ["RealFilmCore"],
            path: "tests/RealFilmCoreTests"
        )
    ]
)
