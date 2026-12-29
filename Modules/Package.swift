// swift-tools-version: 6.2
import PackageDescription

// One package, a target per module, grouped in folders that depend downwards only:
//
//     App  ->  Features  ->  Shared  ->  Core
//
// The app wires everything. Features never import each other, DataLayer or AIConnect.

/// On the main actor by default, like the app.
let interface: [SwiftSetting] = [
    .defaultIsolation(MainActor.self),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
]

let logic: [SwiftSetting] = [
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
]

let package = Package(
    name: "Modules",
    defaultLocalization: "en",
    platforms: [.iOS("26.1")],
    products: [
        "Domain", "Navigation", "DataLayer", "AIConnect", "Library", "DesignSystem", "PreviewSupport",
        "Publishing", "RecordingsFeature", "BooksFeature", "OnboardingFeature",
    ].map { .library(name: $0, targets: [$0]) },
    dependencies: [
        // Whisper, which writes the stories down.
        .package(url: "https://github.com/argmaxinc/argmax-oss-swift", .upToNextMinor(from: "1.2.0")),
    ],
    targets: [
        // MARK: Core
        // Stories, books, the manuscript format and the AI's editing rules.
        .target(name: "Domain", path: "Core/Domain/Domain", swiftSettings: logic),
        .testTarget(
            name: "DomainTests", dependencies: ["Domain", "PreviewSupport"], path: "Core/Domain/DomainTests",
            swiftSettings: logic
        ),
        .target(name: "Navigation", path: "Core/Navigation/Navigation", swiftSettings: interface),

        // MARK: Shared
        // Files, microphone, playback, transcription and summaries.
        .target(
            name: "DataLayer", dependencies: ["Domain", .product(name: "WhisperKit", package: "argmax-oss-swift")],
            path: "Shared/DataLayer/DataLayer", swiftSettings: logic
        ),
        .testTarget(
            name: "DataLayerTests", dependencies: ["DataLayer", "Domain", "PreviewSupport"],
            path: "Shared/DataLayer/DataLayerTests", swiftSettings: logic
        ),
        // TensorPass's AI Connect SDK as Domain's WritingAssistant, with the "Connect your AI" screen. Its tests are in
        // the app's test target, because a web view needs an app to run in.
        .target(
            name: "AIConnect", dependencies: ["Domain"], path: "Shared/AIConnect/AIConnect",
            resources: [.process("Resources")], swiftSettings: interface
        ),
        // The recordings and books in memory, which every feature reads, and the sample book.
        .target(
            name: "Library", dependencies: ["Domain"], path: "Shared/Library/Library",
            resources: [.process("Resources")], swiftSettings: interface
        ),
        .testTarget(
            name: "LibraryTests", dependencies: ["Library", "PreviewSupport"], path: "Shared/Library/LibraryTests",
            swiftSettings: interface
        ),
        .target(
            name: "DesignSystem", path: "Shared/DesignSystem/DesignSystem", resources: [.process("Resources")],
            swiftSettings: interface
        ),
        // A book as pages: cover, page layout, print PDF and web copy.
        .target(
            name: "Publishing", dependencies: ["Domain", "DesignSystem"], path: "Shared/Publishing/Publishing",
            swiftSettings: interface
        ),
        .testTarget(
            name: "PublishingTests", dependencies: ["Publishing", "PreviewSupport"],
            path: "Shared/Publishing/PublishingTests", swiftSettings: interface
        ),

        // MARK: Features
        .target(
            name: "RecordingsFeature", dependencies: ["Domain", "Navigation", "Library", "DesignSystem"],
            path: "Features/Recordings/RecordingsFeature", swiftSettings: interface
        ),
        .testTarget(
            name: "RecordingsFeatureTests", dependencies: ["RecordingsFeature", "PreviewSupport"],
            path: "Features/Recordings/RecordingsFeatureTests", swiftSettings: interface
        ),
        .target(
            name: "BooksFeature", dependencies: ["Domain", "Navigation", "Library", "DesignSystem", "Publishing"],
            path: "Features/Books/BooksFeature", swiftSettings: interface
        ),
        .testTarget(
            name: "BooksFeatureTests", dependencies: ["BooksFeature", "PreviewSupport"],
            path: "Features/Books/BooksFeatureTests", swiftSettings: interface
        ),
        // What the app does, shown on one small story, while the speech model downloads.
        .target(
            name: "OnboardingFeature", dependencies: ["Library", "DesignSystem", "Publishing"],
            path: "Features/Onboarding/OnboardingFeature", swiftSettings: interface
        ),
        .testTarget(
            name: "OnboardingFeatureTests", dependencies: ["OnboardingFeature", "PreviewSupport"],
            path: "Features/Onboarding/OnboardingFeatureTests", swiftSettings: interface
        ),

        // MARK: Tools
        // Sample stories and played services, for previews, tests and `-mock` launches.
        .target(
            name: "PreviewSupport", dependencies: ["Domain"], path: "Tools/PreviewSupport/PreviewSupport",
            swiftSettings: logic
        ),
    ]
)
