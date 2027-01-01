import Foundation

extension Archiver {
    static func createZipArchive(
        from sourceURL: URL,
        at saveLocation: URL,
        password: String? = nil,
        onProgress: @escaping (Double) -> Void
    ) async throws {
        
        let archiveURL = saveLocation.appending(path: "archive.zip")
        
        // The system zip only has the weak ZipCrypto encryption and takes passwords as arguments
        if let password {
            try await compressWith7zz(
                sourceURL,
                to: archiveURL,
                options: ["-tzip", "-mem=AES256", "-p"],
                password: password,
                onProgress: onProgress
            )
            
            return
        }
        
        // -y stores symbolic links as links, copies would break signed app bundles
        try await ToolRunner.run(
            systemTool("zip"),
            ["-q", "-r", "-y", archiveURL.path, sourceURL.lastPathComponent],
            in: sourceURL.deletingLastPathComponent()
        ).requireSuccess()
    }
    
    static func extractZipArchive(
        at archiveURL: URL,
        to saveLocation: URL,
        password: String? = nil,
        onProgress: @escaping (Double) -> Void
    ) async throws {
        
        if password == nil {
            let result = try await ToolRunner.run(
                systemTool("unzip"),
                ["-q", "-o", archiveURL.path, "-d", saveLocation.path]
            )
            
            if result.contains("unable to get password") {
                throw ArchiveError.passwordRequired
            }
            
            // 1 means finished with warnings
            if result.status == 0 || result.status == 1 {
                return
            }
            
            // 81 means unsupported compression or encryption such as AES, which 7zz can handle
            guard result.status == 81 else {
                return try result.requireSuccess()
            }
        }
        
        try await extract7zArchive(
            at: archiveURL,
            to: saveLocation,
            password: password,
            onProgress: onProgress
        )
    }
}
