// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "TRPortfolio",
    defaultLocalization: "es",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "TRPortfolioCore",
            targets: ["TRPortfolioCore"]
        ),
        .executable(
            name: "TRPortfolioApp",
            targets: ["TRPortfolioApp"]
        )
    ],
    targets: [
        .target(
            name: "TRPortfolioCore",
            path: "Sources/TRPortfolioCore"
        ),
        .executableTarget(
            name: "TRPortfolioApp",
            dependencies: ["TRPortfolioCore"],
            path: "Sources/TRPortfolioApp"
        ),
        .testTarget(
            name: "TRPortfolioCoreTests",
            dependencies: ["TRPortfolioCore"],
            path: "Tests/TRPortfolioCoreTests"
        )
    ]
)
