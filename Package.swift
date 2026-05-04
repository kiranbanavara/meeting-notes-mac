// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "MeetingNotesMac",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "MeetingNotesMac", targets: ["MeetingNotesMac"])
    ],
    targets: [
        .executableTarget(
            name: "MeetingNotesMac",
            path: "Sources/MeetingNotesMac",
            resources: [.process("Resources")]
        )
    ]
)
