import Foundation

extension Archiver {
    /// - Parameter compression: tar option such as `--gzip`, nil for a plain tar
    static func createTarArchive(
        from sourceURL: URL,
        at saveLocation: URL,
        fileExtension: String = "tar",
        compression: String? = nil
    ) async throws {
        
        let archiveURL = saveLocation.appending(path: "archive.\(fileExtension)")
        let options = compression.map { [$0] } ?? []
        
        try await ToolRunner.run(
            systemTool("tar"),
            ["-c"] + options + ["-f", archiveURL.path, sourceURL.lastPathComponent],
            in: sourceURL.deletingLastPathComponent()
        ).requireSuccess()
    }
    
    /// tar detects the compression by itself
    static func extractTarArchive(at archiveURL: URL, to saveLocation: URL) async throws {
        try await ToolRunner.run(
            systemTool("tar"),
            ["-xf", archiveURL.path, "-C", saveLocation.path]
        ).requireSuccess()
    }
}
