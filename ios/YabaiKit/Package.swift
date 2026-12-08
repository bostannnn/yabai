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
        .library(name: "CoreNetwork", targets: ["CoreNetwork"]),
        .library(name: "DataGrimmory", targets: ["DataGrimmory"]),
        .library(name: "DataKavita", targets: ["DataKavita"]),
        .library(name: "YabaiUI", targets: ["YabaiUI"]),
    ],
    targets: [
        .target(name: "CoreModel"),
        .target(name: "CoreNetwork"),
        .target(name: "DataGrimmory", dependencies: ["CoreModel", "CoreNetwork"]),
        .testTarget(
            name: "DataGrimmoryTests", dependencies: ["DataGrimmory"],
            resources: [.copy("Fixtures")]
        ),
        .target(name: "DataKavita", dependencies: ["CoreModel", "CoreNetwork"]),
        .testTarget(
            name: "DataKavitaTests", dependencies: ["DataKavita"],
            resources: [.copy("Fixtures")]
        ),
        .target(name: "YabaiUI"),
        .testTarget(name: "YabaiUITests", dependencies: ["YabaiUI"]),
        .testTarget(
            name: "CoreNetworkTests", dependencies: ["CoreNetwork"],
            resources: [.copy("Fixtures")]
        ),
        .testTarget(
            name: "CoreModelTests", dependencies: ["CoreModel"],
            resources: [.copy("Fixtures")]
        ),
    ],
    swiftLanguageModes: [.v6]
)
