import Foundation

/// A folder that disappears together with the test that created it
final class TemporaryFolder {
    let url = URL.temporaryDirectory.appending(path: "Tests-\(UUID().uuidString)")
    
    init() throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
    
    deinit {
        try? FileManager.default.removeItem(at: url)
    }
    
    func folder(_ path: String) throws -> URL {
        let folderURL = url.appending(path: path)
        try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        
        return folderURL
    }
    
    @discardableResult
    func file(_ path: String, _ text: String) throws -> URL {
        try file(path, Data(text.utf8))
    }
    
    @discardableResult
    func file(_ path: String, _ data: Data) throws -> URL {
        let fileURL = url.appending(path: path)
        
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        
        try data.write(to: fileURL)
        
        return fileURL
    }
    
    func text(_ path: String) -> String? {
        try? String(contentsOf: url.appending(path: path), encoding: .utf8)
    }
    
    func contents(_ path: String = "") throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: url.appending(path: path).path).sorted()
    }
    
    static func randomData(count: Int) -> Data {
        var generator = SystemRandomNumberGenerator()
        
        return Data((0..<count / 8).flatMap { _ in
            withUnsafeBytes(of: generator.next(), Array.init)
        })
    }
}
