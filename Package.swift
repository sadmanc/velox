// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Velox",
    platforms: [.macOS("26.0")],
    products: [
        .executable(name: "Velox", targets: ["Velox"]),
        .executable(name: "gate-asr", targets: ["GateASR"]),
        .executable(name: "gate-fm", targets: ["GateFM"]),
    ],
    dependencies: [
        .package(url: "https://github.com/FluidInference/FluidAudio.git", from: "0.12.0")
    ],
    targets: [
        .executableTarget(
            name: "Velox",
            dependencies: [
                .product(name: "FluidAudio", package: "FluidAudio")
            ]
        ),
        .executableTarget(
            name: "GateASR",
            dependencies: [
                .product(name: "FluidAudio", package: "FluidAudio")
            ]
        ),
        .executableTarget(name: "GateFM"),
        .testTarget(name: "VeloxTests", dependencies: ["Velox"]),
    ]
)
