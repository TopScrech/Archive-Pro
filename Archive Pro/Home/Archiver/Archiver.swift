import Foundation

struct Archiver {
    static func makeExecutable(_ url: URL) throws {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        
        if (attributes[.posixPermissions] as? Int ?? 0) & 0o111 == 0 {
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        }
    }
    
    static func embeddedToolURL(_ name: String) -> URL? {
        let fileManager = FileManager.default
        let candidateURLs = [
            Bundle.main.bundleURL.appendingPathComponent("Contents/Executables/Tools/\(name)"),
            Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/Tools/\(name)"),
            Bundle.main.executableURL?.deletingLastPathComponent().appendingPathComponent("Tools/\(name)")
        ].compactMap { $0 }
        
        for candidateURL in candidateURLs where fileManager.fileExists(atPath: candidateURL.path) {
            return candidateURL
        }
        
        if let toolURL = Bundle.main.url(forResource: name, withExtension: nil, subdirectory: "Tools") {
            return toolURL
        }
        
        return Bundle.main.url(forResource: name, withExtension: nil)
    }
    
    static func embeddedTool(_ name: String) throws -> URL {
        guard let url = embeddedToolURL(name) else {
            throw ArchiveError.toolMissing(name)
        }
        
        try makeExecutable(url)
        
        return url
    }
    
    static func systemTool(_ name: String) -> URL {
        URL(filePath: "/usr/bin/\(name)")
    }
}
