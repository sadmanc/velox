// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Velox",
    platforms: [.macOS("26.0")],
    products: [
        .executable(name: "Velox", targets: ["Velox"]),
        .executable(name: "velox-dev", targets: ["VeloxDev"]),
        .executable(name: "gate-asr", targets: ["GateASR"]),
        .executable(name: "gate-fm", targets: ["GateFM"]),
        .executable(name: "velox-checks", targets: ["VeloxChecks"]),
    ],
    dependencies: [
        .package(url: "https://github.com/FluidInference/FluidAudio.git", from: "0.12.0")
    ],
    targets: [
        .target(
            name: "VeloxKit",
            dependencies: [
                .product(name: "FluidAudio", package: "FluidAudio")
            ]
        ),
        .executableTarget(name: "Velox", dependencies: ["VeloxKit"]),
        .executableTarget(name: "VeloxDev", dependencies: ["VeloxKit"]),
        .executableTarget(
            name: "GateASR",
            dependencies: [
                .product(name: "FluidAudio", package: "FluidAudio")
            ]
        ),
        .executableTarget(name: "GateFM"),
        .executableTarget(name: "VeloxChecks", dependencies: ["VeloxKit"]),
    ]
)
