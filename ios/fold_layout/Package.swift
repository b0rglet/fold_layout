// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "fold_layout",
    platforms: [.iOS(.v15)],
    products: [.library(name: "fold-layout", targets: ["fold_layout"])],
    dependencies: [.package(name: "FlutterFramework", path: "../FlutterFramework")],
    targets: [
        .target(
            name: "fold_layout",
            dependencies: [.product(name: "FlutterFramework", package: "FlutterFramework")]
        )
    ]
)
