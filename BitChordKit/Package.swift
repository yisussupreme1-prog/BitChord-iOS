// swift-tools-version: 5.10
import PackageDescription

let core: Target.Dependency = "BitChordCore"
let onnxRuntime: Target.Dependency = .product(name: "onnxruntime", package: "onnxruntime-swift-package-manager")

let modules: [(name: String, dependencies: [Target.Dependency])] = [
    ("BitChordCore", []),
    ("InnerTube", [core]),
    ("StreamResolution", [core]),
    ("PlaybackQueue", [core]),
    ("AudioDSP", []),
    ("AudioCache", [core, "StreamResolution"]),
    ("PlaybackPolicy", [core]),
    ("Playback", [core, "PlaybackQueue", "AudioDSP", "AudioCache", "PlaybackPolicy"]),
    ("Automix", [core, "AudioDSP", "AutomixAnalyzer", onnxRuntime]),
    ("Lyrics", [core]),
    ("Downloads", [core]),
    ("Sources", [core]),
    ("NetworkLibrary", [core, .product(name: "AMSMB2", package: "AMSMB2")]),
    ("ListenTogether", [core]),
    ("Integrations", [core]),
    ("Replay", [core]),
    ("Canvas", [core]),
    ("Theming", [core]),
]

let extraTestDependencies: [String: [String]] = [
    "Downloads": ["StreamResolution"],
    "Playback": ["AudioDSP"],
]

let moduleResources: [String: [Resource]] = [
    "Automix": [.copy("Models")],
]

let package = Package(
    name: "BitChordKit",
    defaultLocalization: "en",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "BitChordKit", targets: modules.map(\.name)),
    ],
    dependencies: [
        .package(url: "https://github.com/amosavian/AMSMB2.git", from: "4.0.0"),
        .package(url: "https://github.com/jib63/onnxruntime-swift-package-manager", exact: "1.24.2"),
    ],
    targets: modules.map { module in
        .target(name: module.name, dependencies: module.dependencies, resources: moduleResources[module.name])
    } + [
        .target(name: "AutomixAnalyzer", cxxSettings: [.unsafeFlags(["-O3"])]),
        .target(name: "BitChordTestSupport", dependencies: [core]),
    ] + modules.map { module in
        let extra = extraTestDependencies[module.name] ?? []
        return .testTarget(
            name: "\(module.name)Tests",
            dependencies: [.target(name: module.name), "BitChordTestSupport"] + extra.map { Target.Dependency.target(name: $0) },
            resources: [.copy("Fixtures")],
            swiftSettings: extra.map { SwiftSetting.define("TEST_DEPENDENCY_\($0.uppercased())") }
        )
    },
    cxxLanguageStandard: .cxx17
)
