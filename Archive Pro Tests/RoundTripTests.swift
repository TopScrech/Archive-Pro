import Foundation
import Testing
@testable import Archive_Pro

/// Creates an archive with the real tools and extracts it again
struct RoundTripTests {
    private static let password = "Correct horse $x \"battery\" 42"
    private static let protectedFormats: [ArchiveFormat] = [.zip, .sevenZ, .rar, .appleEncryptedArchive]
    private static let plainFormats = ArchiveFormat.creatableCases.filter { $0 != .appleEncryptedArchive }
    private static let folderFormats = plainFormats.filter { $0 != .gzip }
    
    private let vm = ArchiveVM()
    private let folder: TemporaryFolder
    
    init() throws {
        folder = try TemporaryFolder()
    }
    
    @Test(arguments: folderFormats)
    func keepsFolderStructure(_ format: ArchiveFormat) async throws {
        try await checkFolderStructure(format, password: nil)
    }
    
    @Test(arguments: protectedFormats)
    func keepsFolderStructureWithPassword(_ format: ArchiveFormat) async throws {
        try await checkFolderStructure(format, password: Self.password)
    }
    
    @Test(arguments: plainFormats, ["my file.txt", "файл.txt", "it's \"quoted\".txt", "$(touch PWNED).txt"])
    func keepsFile(_ format: ArchiveFormat, named name: String) async throws {
        let file = try folder.file("source/\(name)", "content")
        let output = try await roundTrip(file, format: format)
        
        // Gzip archives are not named after their source
        let extractedName = try format == .gzip ? #require(folder.contents(output).first) : name
        
        #expect(folder.text("\(output)/\(extractedName)") == "content")
        #expect(try folder.contents("source") == [name], "File names must never run as commands")
    }
    
    @Test
    func zipKeepsSymbolicLinks() async throws {
        try folder.file("source/docs/real.txt", "content")
        
        try FileManager.default.createSymbolicLink(
            atPath: folder.url.appending(path: "source/docs/link.txt").path,
            withDestinationPath: "real.txt"
        )
        
        let output = try await roundTrip(folder.url.appending(path: "source/docs"), format: .zip)
        let link = folder.url.appending(path: "\(output)/docs/link.txt")
        
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: link.path) == "real.txt")
        #expect(folder.text("\(output)/docs/link.txt") == "content")
    }
    
    @Test(arguments: protectedFormats)
    func rejectsWrongPassword(_ format: ArchiveFormat) async throws {
        let archive = try await create(format, from: folder.file("source/a.txt", "content"), password: Self.password)
        let output = try folder.folder("output")
        
        await #expect {
            try await vm.unarchive(at: archive, to: output, password: "definitely the wrong one")
        } throws: {
            guard case ArchiveError.wrongPassword = $0 else { return false }
            return true
        }
    }
    
    @Test(arguments: [ArchiveFormat.zip, .sevenZ, .rar])
    func asksForMissingPassword(_ format: ArchiveFormat) async throws {
        let archive = try await create(format, from: folder.file("source/a.txt", "content"), password: Self.password)
        let output = try folder.folder("output")
        
        await #expect {
            try await vm.unarchive(at: archive, to: output)
        } throws: {
            guard case ArchiveError.passwordRequired = $0 else { return false }
            return true
        }
    }
    
    @Test(arguments: [ArchiveFormat.sevenZ, .rar])
    func acceptsNonLatinPassword(_ format: ArchiveFormat) async throws {
        let file = try folder.file("source/a.txt", "content")
        let output = try await roundTrip(file, format: format, password: "пароль")
        
        #expect(folder.text("\(output)/a.txt") == "content")
    }
    
    private func checkFolderStructure(_ format: ArchiveFormat, password: String?) async throws {
        // The same name twice, flattening cannot go unnoticed
        try folder.file("source/my docs/index.txt", "outer")
        try folder.file("source/my docs/sub folder/index.txt", "inner")
        
        let output = try await roundTrip(
            folder.url.appending(path: "source/my docs"),
            format: format,
            password: password
        )
        
        #expect(folder.text("\(output)/my docs/index.txt") == "outer")
        #expect(folder.text("\(output)/my docs/sub folder/index.txt") == "inner")
    }
    
    private func roundTrip(_ sourceURL: URL, format: ArchiveFormat, password: String? = nil) async throws -> String {
        let archive = try await create(format, from: sourceURL, password: password)
        try await vm.unarchive(at: archive, to: folder.folder("output"), password: password)
        
        return "output"
    }
    
    private func create(_ format: ArchiveFormat, from sourceURL: URL, password: String?) async throws -> URL {
        let location = try folder.folder("archive")
        try await vm.createArchive(from: sourceURL, at: location, format: format, password: password)
        
        return try location.appending(path: #require(folder.contents("archive").first))
    }
}
