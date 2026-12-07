// swift-tools-version: 6.2
import PackageDescription

// One target per Android module (see ../AGENTS.md). Pure-logic targets also build for macOS so
// their tests run on the Mac without a simulator.
let package = Package(
    name: "YabaiKit",
    platforms: [
        .iOS("26.0"),
        .macOS("26.0"),
    ],
    products: [
        .library(name: "CoreModel", targets: ["CoreModel"]),
    ],
    targets: [
        .target(name: "CoreModel"),
        .testTarget(
            name: "CoreModelTests", dependencies: ["CoreModel"],
            resources: [.copy("Fixtures")]
        ),
    ],
    swiftLanguageModes: [.v6]
)
