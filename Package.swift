// swift-tools-version: 6.0

import PackageDescription

let package = Package(
  name: "spm-licenses",
  platforms: [
    .macOS(.v15)
  ],
  products: [
    .executable(name: "spm-licenses", targets: ["spm-licenses"])
  ],
  dependencies: [
    .package(
      url: "https://github.com/apple/swift-argument-parser",
      exact: "1.8.2"
    ),
    .package(
      url: "https://github.com/pointfreeco/swift-custom-dump",
      exact: "1.7.0"
    ),
    .package(
      url: "https://github.com/pointfreeco/swift-dependencies",
      exact: "1.14.1"
    ),
  ],
  targets: [
    .target(
      name: "SPMLicensesCore",
      dependencies: [
        .product(name: "Dependencies", package: "swift-dependencies")
      ]
    ),
    .target(
      name: "SPMLicensesCLI",
      dependencies: [
        "SPMLicensesCore",
        .product(name: "ArgumentParser", package: "swift-argument-parser"),
      ]
    ),
    .executableTarget(
      name: "spm-licenses",
      dependencies: ["SPMLicensesCLI"]
    ),
    .testTarget(
      name: "SPMLicensesTests",
      dependencies: [
        "SPMLicensesCLI",
        "SPMLicensesCore",
        .product(name: "CustomDump", package: "swift-custom-dump"),
        .product(name: "DependenciesTestSupport", package: "swift-dependencies"),
      ]
    ),
  ],
  swiftLanguageModes: [.v6]
)
