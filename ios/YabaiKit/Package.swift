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
        .library(name: "FeatureReaderPDF", targets: ["FeatureReaderPDF"]),
        .library(name: "FeatureDownloads", targets: ["FeatureDownloads"]),
        .library(name: "FeatureLibrary", targets: ["FeatureLibrary"]),
        .library(name: "FeatureReaderComics", targets: ["FeatureReaderComics"]),
        .library(name: "AppCore", targets: ["AppCore"]),
        .library(name: "FeatureSettings", targets: ["FeatureSettings"]),
        .library(name: "FeatureTranslation", targets: ["FeatureTranslation"]),
        .library(name: "FeatureReaderCore", targets: ["FeatureReaderCore"]),
        .library(name: "CoreCommon", targets: ["CoreCommon"]),
        .library(name: "FeatureReaderPreferences", targets: ["FeatureReaderPreferences"]),
        .library(name: "FeatureNavigation", targets: ["FeatureNavigation"]),
        .library(name: "CoreDatabase", targets: ["CoreDatabase"]),
        .library(name: "CoreModel", targets: ["CoreModel"]),
        .library(name: "CoreNetwork", targets: ["CoreNetwork"]),
        .library(name: "DataGrimmory", targets: ["DataGrimmory"]),
        .library(name: "DataKavita", targets: ["DataKavita"]),
        .library(name: "DataStump", targets: ["DataStump"]),
        .library(name: "DataRepository", targets: ["DataRepository"]),
        .library(name: "YabaiUI", targets: ["YabaiUI"]),
    ],
    dependencies: [
        // The only third-party dependency so far; approved by the user on 2026-12-08 (IOS_PORT_PLAN.md).
        .package(url: "https://github.com/groue/GRDB.swift", exact: "7.12.1"),
    ],
    targets: [
        .target(name: "FeatureReaderPDF", dependencies: ["YabaiUI", "CoreModel", "FeatureReaderCore", "FeatureReaderPreferences"]),
        .testTarget(name: "FeatureReaderPDFTests", dependencies: ["FeatureReaderPDF"]),
        .target(name: "FeatureDownloads", dependencies: ["CoreModel", "CoreCommon", "CoreDatabase", "DataRepository", "FeatureLibrary"]),
        .testTarget(name: "FeatureDownloadsTests", dependencies: ["FeatureDownloads"]),
        .target(name: "FeatureLibrary", dependencies: ["CoreModel", "CoreCommon", "CoreDatabase", "YabaiUI", "FeatureReaderPreferences", .product(name: "GRDB", package: "GRDB.swift")]),
        .testTarget(name: "FeatureLibraryTests", dependencies: ["FeatureLibrary"]),
        .target(name: "FeatureReaderComics", dependencies: ["CoreModel", "CoreCommon", "FeatureReaderPreferences", "FeatureReaderCore", "DataRepository", "YabaiUI"]),
        .testTarget(name: "FeatureReaderComicsTests", dependencies: ["FeatureReaderComics", "YabaiUI"]),
        .target(name: "AppCore", dependencies: ["CoreModel", "DataRepository", "FeatureSettings"]),
        .testTarget(name: "AppCoreTests", dependencies: ["AppCore"]),
        .target(name: "FeatureSettings", dependencies: ["CoreModel", "CoreCommon", "YabaiUI", "FeatureReaderPreferences"]),
        .testTarget(name: "FeatureSettingsTests", dependencies: ["FeatureSettings"]),
        .target(name: "FeatureTranslation", dependencies: ["CoreModel", "CoreCommon", "CoreNetwork"]),
        .testTarget(name: "FeatureTranslationTests", dependencies: ["FeatureTranslation"]),
        .target(name: "FeatureReaderCore", dependencies: ["CoreModel", "CoreCommon", "FeatureReaderPreferences", "YabaiUI"]),
        .testTarget(name: "FeatureReaderCoreTests", dependencies: ["FeatureReaderCore", "YabaiUI"]),
        .target(name: "CoreCommon", dependencies: ["CoreModel"]),
        .testTarget(name: "CoreCommonTests", dependencies: ["CoreCommon"]),
        .target(name: "FeatureReaderPreferences", dependencies: ["CoreModel", "CoreCommon"]),
        .testTarget(name: "FeatureReaderPreferencesTests", dependencies: ["FeatureReaderPreferences"]),
        .target(name: "FeatureNavigation", dependencies: ["CoreModel", "CoreCommon", "YabaiUI"]),
        .testTarget(name: "FeatureNavigationTests", dependencies: ["FeatureNavigation", "YabaiUI"]),
        .target(name: "CoreModel"),
        .target(
            name: "CoreDatabase",
            dependencies: ["CoreModel", .product(name: "GRDB", package: "GRDB.swift")]
        ),
        .testTarget(
            name: "CoreDatabaseTests", dependencies: ["CoreDatabase"],
            resources: [.copy("Fixtures")]
        ),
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
        .target(name: "DataStump", dependencies: ["CoreModel", "CoreNetwork"]),
        .testTarget(
            name: "DataStumpTests", dependencies: ["DataStump"],
            resources: [.copy("Fixtures")]
        ),
        .target(
            name: "DataRepository",
            dependencies: [
                "CoreModel", "CoreNetwork", "CoreDatabase", "DataStump",
                .product(name: "GRDB", package: "GRDB.swift"),
            ]
        ),
        .testTarget(
            name: "DataRepositoryTests",
            dependencies: ["DataRepository", .product(name: "GRDB", package: "GRDB.swift")]
        ),
        .target(name: "YabaiUI", dependencies: ["CoreModel"], resources: [.process("Resources")]),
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
