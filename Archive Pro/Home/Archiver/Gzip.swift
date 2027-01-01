import Foundation

extension Archiver {
    static func createGzipArchive(from sourceURL: URL, at saveLocation: URL) async throws {
        let isDirectory = try sourceURL.resourceValues(forKeys: [.isDirectoryKey]).isDirectory
        
        guard isDirectory != true else {
            throw ArchiveError.gzipNeedsSingleFile
        }
        
        try await ToolRunner.run(
            systemTool("gzip"),
            ["-c", sourceURL.path],
            outputURL: saveLocation.appending(path: "archive.gz")
        ).requireSuccess()
    }
}
