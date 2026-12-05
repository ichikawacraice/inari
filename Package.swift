// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Inari",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "InariMidia", type: .dynamic, targets: ["InariMidia"]),
    ],
    targets: [
        .target(
            name: "InariMidia",
            cSettings: [.unsafeFlags(["-fobjc-arc"])],
            linkerSettings: [.linkedFramework("Foundation")]
        ),
        .target(name: "InariNucleo"),
        .executableTarget(name: "inari-hook", dependencies: ["InariNucleo"]),
        .executableTarget(name: "inari-cofre", dependencies: ["InariNucleo"]),
        .executableTarget(
            name: "Inari",
            dependencies: ["InariNucleo"],
            resources: [.copy("Recursos")]
        ),
        .testTarget(name: "InariNucleoTests", dependencies: ["InariNucleo"]),
        .testTarget(name: "InariTests", dependencies: ["Inari", "InariNucleo"]),
    ]
)
