import Foundation

extension Archiver {
    static func extractXipArchive(at archiveURL: URL, to saveLocation: URL) async throws {
        try await ToolRunner.run(
            systemTool("xip"),
            ["--expand", archiveURL.path],
            in: saveLocation
        ).requireSuccess()
    }
}
