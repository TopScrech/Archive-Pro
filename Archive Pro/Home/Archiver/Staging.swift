import Foundation

/// Temporary folders for unfinished work, so failed and cancelled jobs leave nothing behind
struct Staging {
    static let rootURL = URL.temporaryDirectory.appending(path: "Staging")
    
    static func create() throws -> URL {
        let url = rootURL.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        
        return url
    }
    
    /// Removes folders left by a crash or a forced quit
    static func removeLeftovers() {
        try? FileManager.default.removeItem(at: rootURL)
    }
    
    @concurrent
    nonisolated static func remove(_ url: URL) async {
        try? FileManager.default.removeItem(at: url)
    }
    
    /// Moves finished items to the destination without replacing existing files
    @concurrent
    nonisolated static func moveContents(of stagingURL: URL, to destinationURL: URL) async throws {
        let fm = FileManager.default
        try fm.createDirectory(at: destinationURL, withIntermediateDirectories: true)
        
        for item in try fm.contentsOfDirectory(at: stagingURL, includingPropertiesForKeys: nil) {
            try Task.checkCancellation()
            try fm.moveItem(at: item, to: availableURL(for: item.lastPathComponent, in: destinationURL))
        }
    }
    
    nonisolated private static func availableURL(for name: String, in folderURL: URL) -> URL {
        var stem = name as NSString
        var suffix = ""
        
        if stem.pathExtension != "" {
            suffix = "." + stem.pathExtension
            stem = stem.deletingPathExtension as NSString
        }
        
        if stem.pathExtension == "tar" {
            suffix = ".tar" + suffix
            stem = stem.deletingPathExtension as NSString
        }
        
        var url = folderURL.appending(path: name)
        var number = 2
        
        // attributesOfItem also finds broken symlinks, unlike fileExists
        while (try? FileManager.default.attributesOfItem(atPath: url.path)) != nil {
            url = folderURL.appending(path: "\(stem) \(number)\(suffix)")
            number += 1
        }
        
        return url
    }
}
