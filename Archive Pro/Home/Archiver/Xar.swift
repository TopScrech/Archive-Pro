import Foundation

extension Archiver {
    static func createXarArchive(from sourceURL: URL, at saveLocation: URL) async throws {
        let archiveURL = saveLocation.appending(path: "archive.xar")
        
        try await ToolRunner.run(
            systemTool("xar"),
            ["-cf", archiveURL.path, sourceURL.lastPathComponent],
            in: sourceURL.deletingLastPathComponent()
        ).requireSuccess()
    }
    
    static func extractXarArchive(at archiveURL: URL, to saveLocation: URL) async throws {
        try await ToolRunner.run(
            systemTool("xar"),
            ["-xf", archiveURL.path, "-C", saveLocation.path]
        ).requireSuccess()
    }
}
