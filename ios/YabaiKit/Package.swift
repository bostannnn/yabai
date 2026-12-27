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
        .library(name: "YabaiApp", targets: ["YabaiApp"]),
        .library(name: "FeatureLists", targets: ["FeatureLists"]),
        .library(name: "FeatureJournal", targets: ["FeatureJournal"]),
        .library(name: "DataLocal", targets: ["DataLocal"]),
        .library(name: "FeatureLibraryCovers", targets: ["FeatureLibraryCovers"]),
        .library(name: "FeatureLibraryShelves", targets: ["FeatureLibraryShelves"]),
        .library(name: "FeatureReaderEPUB", targets: ["FeatureReaderEPUB"]),
        .library(name: "FeatureReaderPDF", targets: ["FeatureReaderPDF"]),
        .library(name: "FeatureDownloads", targets: ["FeatureDownloads"]),
        .library(name: "FeatureLibrary", targets: ["FeatureLibrary"]),
        .library(name: "FeatureReaderComics", targets: ["FeatureReaderComics"]),
        .library(name: "AppCore", targets: ["AppCore"]),
        .library(name: "AppKavita", targets: ["AppKavita"]),
        .library(name: "AppGrimmory", targets: ["AppGrimmory"]),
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
        .library(name: "DataRepository", targets: ["DataRepository"]),
        .library(name: "YabaiUI", targets: ["YabaiUI"]),
    ],
    dependencies: [
        // Third-party dependencies, each approved by the user (IOS_PORT_PLAN.md, Decisions): GRDB on 2026-12-08,
        // the Readium Swift toolkit on 2026-12-09 (iOS only: its products are linked under an iOS condition),
        // Readium's ZIPFoundation fork (already pinned through Readium) and Unrar.swift on 2026-12-10.
        .package(url: "https://github.com/groue/GRDB.swift", exact: "7.12.1"),
        .package(url: "https://github.com/readium/swift-toolkit", exact: "3.11.1"),
        .package(url: "https://github.com/readium/ZIPFoundation.git", exact: "3.0.2"),
        .package(url: "https://github.com/mtgto/Unrar.swift", exact: "0.5.4"),
    ],
    targets: [
        .target(name: "YabaiApp", dependencies: [
            .product(name: "ReadiumZIPFoundation", package: "ZIPFoundation"),
            "CoreModel", "CoreCommon", "CoreNetwork", "CoreDatabase", "YabaiUI",
            "DataRepository", "DataLocal", "DataKavita", "DataGrimmory",
            "FeatureLibrary", "FeatureLibraryCovers", "FeatureLibraryShelves", "FeatureNavigation",
            "FeatureReaderCore", "FeatureReaderPreferences", "FeatureReaderComics", "FeatureReaderPDF",
            "FeatureReaderEPUB", "FeatureDownloads", "FeatureJournal", "FeatureLists",
            "FeatureSettings", "FeatureTranslation", "AppCore", "AppKavita", "AppGrimmory",
        ]),
        .testTarget(name: "YabaiAppTests", dependencies: ["PreferencesTestSupport",
            "DataLocal", "FeatureReaderCore", "FeatureReaderEPUB", "FeatureReaderComics", "FeatureReaderPDF",
            "YabaiApp", "AppCore", "AppKavita", "AppGrimmory", "CoreCommon", "CoreModel", "DataRepository",
            "CoreDatabase", "FeatureDownloads", "FeatureLibrary", "FeatureLists", "FeatureSettings",
        ]),
        .target(name: "FeatureLists", dependencies: ["CoreModel", "CoreDatabase", "FeatureLibrary", "DataRepository", "YabaiUI"]),
        .testTarget(name: "FeatureListsTests", dependencies: ["FeatureLists", "CoreDatabase", .product(name: "GRDB", package: "GRDB.swift")], resources: [.copy("Fixtures")]),
        .target(name: "FeatureJournal", dependencies: ["CoreModel", "CoreDatabase", "DataRepository", "FeatureLibrary", "YabaiUI"]),
        .testTarget(name: "FeatureJournalTests", dependencies: ["FeatureJournal", "CoreDatabase", .product(name: "GRDB", package: "GRDB.swift")]),
        .target(name: "DataLocal", dependencies: ["CoreModel", "CoreCommon", "CoreDatabase", "DataRepository", "FeatureReaderCore", "FeatureReaderComics"]),
        .testTarget(name: "DataLocalTests", dependencies: ["DataLocal",
            .product(name: "ReadiumZIPFoundation", package: "ZIPFoundation"),
        ]),
        .target(name: "FeatureLibraryCovers", dependencies: ["CoreModel", "DataRepository"]),
        .testTarget(name: "FeatureLibraryCoversTests", dependencies: ["FeatureLibraryCovers"]),
        .target(name: "FeatureLibraryShelves", dependencies: ["CoreModel", "FeatureLibrary", "YabaiUI"]),
        .testTarget(name: "FeatureLibraryShelvesTests", dependencies: ["FeatureLibraryShelves", "YabaiUI"]),
        .target(name: "FeatureReaderEPUB", dependencies: [
            "CoreModel", "FeatureReaderCore", "FeatureReaderPreferences", "FeatureTranslation", "YabaiUI",
            .product(name: "ReadiumShared", package: "swift-toolkit", condition: .when(platforms: [.iOS])),
            .product(name: "ReadiumStreamer", package: "swift-toolkit", condition: .when(platforms: [.iOS])),
            .product(name: "ReadiumNavigator", package: "swift-toolkit", condition: .when(platforms: [.iOS])),
        ]),
        .testTarget(name: "FeatureReaderEPUBTests", dependencies: [
            "FeatureReaderEPUB", "YabaiUI",
            .product(name: "ReadiumShared", package: "swift-toolkit", condition: .when(platforms: [.iOS])),
            .product(name: "ReadiumStreamer", package: "swift-toolkit", condition: .when(platforms: [.iOS])),
            .product(name: "ReadiumNavigator", package: "swift-toolkit", condition: .when(platforms: [.iOS])),
        ]),
        .target(name: "FeatureReaderPDF", dependencies: ["YabaiUI", "CoreModel", "FeatureReaderCore", "FeatureReaderPreferences"]),
        .testTarget(name: "FeatureReaderPDFTests", dependencies: ["FeatureReaderPDF"]),
        .target(name: "FeatureDownloads", dependencies: ["CoreNetwork", "CoreModel", "CoreCommon", "CoreDatabase", "DataRepository", "FeatureLibrary", "YabaiUI"]),
        .testTarget(name: "FeatureDownloadsTests", dependencies: ["FeatureDownloads"]),
        .target(name: "FeatureLibrary", dependencies: ["CoreModel", "CoreCommon", "CoreDatabase", "YabaiUI", "FeatureReaderPreferences", .product(name: "GRDB", package: "GRDB.swift")]),
        .testTarget(name: "FeatureLibraryTests", dependencies: ["FeatureLibrary", "YabaiUI", "PreferencesTestSupport"], resources: [.copy("Fixtures")]),
        .target(name: "FeatureReaderComics", dependencies: [
            "CoreModel", "CoreCommon", "FeatureReaderPreferences", "FeatureReaderCore", "DataRepository", "YabaiUI",
            .product(name: "ReadiumZIPFoundation", package: "ZIPFoundation"),
            .product(name: "Unrar", package: "Unrar.swift"),
        ]),
        .testTarget(name: "FeatureReaderComicsTests", dependencies: ["FeatureReaderComics", "YabaiUI",
            .product(name: "ReadiumZIPFoundation", package: "ZIPFoundation"),
            .product(name: "Unrar", package: "Unrar.swift"),
        ], resources: [.copy("Fixtures")]),
        .target(name: "AppCore", dependencies: ["CoreModel", "DataRepository", "FeatureSettings", "CoreCommon", "CoreDatabase", "FeatureReaderCore", "FeatureReaderComics", "FeatureLibrary", "FeatureLibraryCovers", "FeatureLibraryShelves", "DataLocal", "FeatureDownloads", "YabaiUI", "FeatureNavigation", "FeatureReaderPreferences", "FeatureLists", "FeatureJournal"]),
        .testTarget(name: "AppCoreTests", dependencies: ["AppCore", "PreferencesTestSupport", "CoreDatabase", .product(name: "ReadiumZIPFoundation", package: "ZIPFoundation"), .product(name: "GRDB", package: "GRDB.swift")]),
        .target(name: "AppKavita", dependencies: ["CoreModel", "CoreDatabase", "DataKavita", "DataRepository", "FeatureReaderCore", "FeatureReaderEPUB", "AppCore", "YabaiUI", "CoreCommon", "FeatureLibrary", "FeatureLibraryCovers", "FeatureReaderComics", "FeatureDownloads", "FeatureLists", "FeatureSettings"]),
        .target(name: "AppGrimmory", dependencies: ["CoreModel", "DataGrimmory", "DataRepository", "FeatureReaderCore", "AppCore", "YabaiUI", "FeatureLibrary", "FeatureLibraryCovers", "FeatureDownloads", "FeatureLists", "FeatureSettings"]),
        .testTarget(name: "AppKavitaTests", dependencies: ["AppKavita", "CoreModel", "CoreDatabase", "DataKavita", "DataRepository", "FeatureReaderCore", "FeatureSettings", "AppCore", "CoreCommon", "FeatureLibrary", "FeatureLibraryCovers", "FeatureReaderComics", "FeatureDownloads", "FeatureLists"]),
        .testTarget(name: "AppGrimmoryTests", dependencies: ["AppGrimmory", "CoreModel", "CoreDatabase", "DataGrimmory", "DataRepository", "FeatureReaderCore", "FeatureSettings", "AppCore", "FeatureLibrary", "FeatureLibraryCovers", "FeatureDownloads", "FeatureLists"]),
        .testTarget(name: "AppIntegrationTests", dependencies: [
            "AppCore", "AppKavita", "AppGrimmory", "CoreCommon", "CoreDatabase", "CoreModel",
            "DataKavita", "DataGrimmory", "DataLocal", "DataRepository", "FeatureDownloads",
            "FeatureLibrary", "FeatureLibraryCovers", "FeatureLibraryShelves", "FeatureNavigation",
            "FeatureReaderComics", "FeatureReaderCore", "FeatureReaderPreferences", "FeatureSettings",
            "YabaiUI", .product(name: "GRDB", package: "GRDB.swift"),
        ]),
        .target(name: "FeatureSettings", dependencies: [
            "CoreModel", "CoreCommon", "YabaiUI", "FeatureReaderPreferences", "FeatureNavigation", "FeatureTranslation",
        ], resources: [.copy("THIRD_PARTY_NOTICES.md")]),
        .testTarget(name: "FeatureSettingsTests", dependencies: ["FeatureSettings", "PreferencesTestSupport"]),
        .target(name: "FeatureTranslation", dependencies: ["CoreModel", "CoreCommon", "CoreNetwork", "YabaiUI"]),
        .testTarget(name: "FeatureTranslationTests", dependencies: ["FeatureTranslation"]),
        .target(name: "FeatureReaderCore", dependencies: ["CoreModel", "CoreCommon", "FeatureReaderPreferences", "YabaiUI"]),
        .testTarget(name: "FeatureReaderCoreTests", dependencies: ["FeatureReaderCore", "YabaiUI"]),
        .target(name: "CoreCommon", dependencies: ["CoreModel"]),
        .testTarget(name: "CoreCommonTests", dependencies: ["CoreCommon", "PreferencesTestSupport"]),
        // Preferences suites for the test targets. The app never links it.
        .target(name: "PreferencesTestSupport", path: "Tests/PreferencesTestSupport"),
        .target(name: "FeatureReaderPreferences", dependencies: ["CoreModel", "CoreCommon"]),
        .testTarget(name: "FeatureReaderPreferencesTests", dependencies: ["FeatureReaderPreferences", "PreferencesTestSupport"]),
        .target(name: "FeatureNavigation", dependencies: ["CoreModel", "CoreCommon", "YabaiUI"]),
        .testTarget(name: "FeatureNavigationTests", dependencies: ["FeatureNavigation", "YabaiUI", "PreferencesTestSupport"]),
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
        .target(
            name: "DataRepository",
            dependencies: [
                "CoreModel", "CoreNetwork", "CoreDatabase",
                .product(name: "GRDB", package: "GRDB.swift"),
            ]
        ),
        .testTarget(
            name: "DataRepositoryTests",
            dependencies: ["DataRepository", .product(name: "GRDB", package: "GRDB.swift")]
        ),
        .target(name: "YabaiUI", dependencies: ["CoreModel"], resources: [.process("Resources")]),
        .testTarget(name: "YabaiUITests", dependencies: ["YabaiUI"], resources: [.process("Fixtures")]),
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
