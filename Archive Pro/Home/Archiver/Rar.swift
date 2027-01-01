import Foundation

extension Archiver {
    static func createRarArchive(
        from sourceURL: URL,
        at saveLocation: URL,
        password: String? = nil,
        onProgress: @escaping (Double) -> Void
    ) async throws {
        
        let archiveURL = saveLocation.appending(path: "archive.rar")
        let encryption = password == nil ? [] : ["-hp"]
        
        try await ToolRunner.run(
            embeddedTool("rar"),
            ["a", "-ep1", "-idn"] + encryption + [archiveURL.path, sourceURL.lastPathComponent],
            in: sourceURL.deletingLastPathComponent(),
            input: password.map { $0 + "\n" },
            onProgress: onProgress
        ).requireSuccess()
    }
    
    static func extractRarArchive(
        at archiveURL: URL,
        to saveLocation: URL,
        password: String? = nil,
        onProgress: @escaping (Double) -> Void
    ) async throws {
        
        let result = try await ToolRunner.run(
            embeddedTool("unrar"),
            ["x", "-o+", "-idn", archiveURL.path, saveLocation.path + "/"],
            input: password.map { $0 + "\n" },
            onProgress: onProgress
        )
        
        if result.status != 0 {
            if password == nil, result.contains("Enter password") {
                throw ArchiveError.passwordRequired
            }
            
            if password != nil, result.contains("password is incorrect") || result.contains("wrong password") {
                throw ArchiveError.wrongPassword
            }
        }
        
        try result.requireSuccess()
    }
}
