import Foundation

extension Archiver {
    static func create7zArchive(
        from sourceURL: URL,
        at saveLocation: URL,
        password: String? = nil,
        onProgress: @escaping (Double) -> Void
    ) async throws {
        
        try await compressWith7zz(
            sourceURL,
            to: saveLocation.appending(path: "archive.7z"),
            options: password == nil ? [] : ["-p", "-mhe=on"],
            password: password,
            onProgress: onProgress
        )
    }
    
    static func compressWith7zz(
        _ sourceURL: URL,
        to archiveURL: URL,
        options: [String],
        password: String?,
        onProgress: @escaping (Double) -> Void
    ) async throws {
        
        try await ToolRunner.run(
            embeddedTool("7zz"),
            ["a", "-bso0", "-bsp1"] + options + [archiveURL.path, sourceURL.lastPathComponent],
            in: sourceURL.deletingLastPathComponent(),
            input: password.map { $0 + "\n" },
            onProgress: onProgress
        ).requireSuccess()
    }
    
    static func extract7zArchive(
        at archiveURL: URL,
        to saveLocation: URL,
        password: String? = nil,
        onProgress: @escaping (Double) -> Void
    ) async throws {
        
        let result = try await ToolRunner.run(
            embeddedTool("7zz"),
            ["x", archiveURL.path, "-o" + saveLocation.path, "-y", "-bso0", "-bsp1"],
            input: password.map { $0 + "\n" },
            onProgress: onProgress
        )
        
        if result.status != 0 {
            // 7zz breaks with 255 when it asks for a password and stdin is empty
            if password == nil, result.status == 255 {
                throw ArchiveError.passwordRequired
            }
            
            if password != nil, result.contains("Wrong password") {
                throw ArchiveError.wrongPassword
            }
        }
        
        try result.requireSuccess()
    }
}
