import Foundation

extension Archiver {
    static func createAppleArchive(
        from sourceURL: URL,
        at saveLocation: URL,
        password: String? = nil
    ) async throws {
        
        let archiveURL = saveLocation.appending(path: password == nil ? "archive.aar" : "archive.aea")
        
        var arguments = [
            "archive",
            "-d", sourceURL.deletingLastPathComponent().path,
            "-o", archiveURL.path,
            "-include-path", sourceURL.lastPathComponent
        ]
        
        if password != nil {
            arguments += ["-password", "-"]
        }
        
        try await ToolRunner.run(systemTool("aa"), arguments, input: password).requireSuccess()
    }
    
    static func extractAppleArchive(
        at archiveURL: URL,
        to saveLocation: URL,
        password: String? = nil
    ) async throws {
        
        var arguments = ["extract", "-i", archiveURL.path, "-d", saveLocation.path]
        
        if password != nil {
            arguments += ["-password", "-"]
        }
        
        let result = try await ToolRunner.run(systemTool("aa"), arguments, input: password)
        
        if result.status != 0, result.contains("unlock container") {
            throw ArchiveError.wrongPassword
        }
        
        try result.requireSuccess()
    }
}
