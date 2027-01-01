import Foundation

extension Archiver {
    static func createCpioArchive(from sourceURL: URL, at saveLocation: URL) async throws {
        let archiveURL = saveLocation.appending(path: "archive.cpio")
        
        // tar adds folder contents, while cpio needs every path listed in stdin
        // The ./ prefix keeps names such as -x or @x from being read as options
        try await ToolRunner.run(
            systemTool("tar"),
            ["--format", "cpio", "-cf", archiveURL.path, "./" + sourceURL.lastPathComponent],
            in: sourceURL.deletingLastPathComponent()
        ).requireSuccess()
    }
    
    static func extractCpioArchive(at archiveURL: URL, to saveLocation: URL) async throws {
        try await ToolRunner.run(
            systemTool("cpio"),
            ["-id", "-F", archiveURL.path],
            in: saveLocation
        ).requireSuccess()
    }
}
