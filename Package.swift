// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "FormaCore",
  platforms: [.iOS(.v18), .macOS(.v14)],
  products: [.library(name: "FormaCore", targets: ["FormaCore"])],
  targets: [
    .target(name: "FormaCore", resources: [.process("Resources")]),
    .testTarget(name: "FormaCoreTests", dependencies: ["FormaCore"]),
  ]
)
