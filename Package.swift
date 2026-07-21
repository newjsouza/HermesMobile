// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "HermesMobile",
    defaultLocalization: "pt-BR",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .library(name: "HermesCore", targets: ["HermesCore"]),
        .library(name: "HermesUI", targets: ["HermesUI"]),
    ],
    dependencies: [
        .package(url: "https://github.com/ml-explore/mlx-swift", from: "0.8.0"),
        .package(url: "https://github.com/ml-explore/mlx-swift-examples", from: "0.8.0"),
        .package(url: "https://github.com/stephencelis/SQLite.swift", from: "0.15.0"),
        .package(url: "https://github.com/apple/swift-async-algorithms", from: "1.0.0"),
    ],
    targets: [
        // MARK: - Core Framework
        .target(
            name: "HermesCore",
            dependencies: [
                .product(name: "MLX", package: "mlx-swift"),
                .product(name: "MLXLLM", package: "mlx-swift-examples"),
                .product(name: "MLXEmbeddings", package: "mlx-swift-examples"),
                .product(name: "SQLite", package: "SQLite.swift"),
                .product(name: "AsyncAlgorithms", package: "swift-async-algorithms"),
            ],
            resources: [
                .process("Resources")
            ]
        ),

        // MARK: - UI Framework
        .target(
            name: "HermesUI",
            dependencies: ["HermesCore"]
        ),

        // MARK: - Tests
        .testTarget(
            name: "HermesCoreTests",
            dependencies: ["HermesCore"]
        ),
    ]
)
