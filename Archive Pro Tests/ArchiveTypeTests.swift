import Foundation
import Testing
@testable import Archive_Pro

struct ArchiveTypeTests {
    private let vm = ArchiveVM()
    
    @Test(arguments: [
        ("a.zip", ArchiveFormat.zip), ("a.ZIP", .zip), ("a.docx", .zip),
        ("a.7z", .sevenZ), ("a.gz", .sevenZ), ("a.iso", .sevenZ),
        ("a.tar", .tar), ("a.tar.gz", .tarGz), ("a.tgz", .tarGz),
        ("a.tar.bz2", .tarBz2), ("a.tar.xz", .tarXz), ("a.tar.lzma", .tarLzma),
        ("a.rar", .rar), ("a.cpio", .cpio), ("a.pkg", .xar), ("a.xip", .xip),
        ("a.aea", .appleEncryptedArchive)
    ])
    func detectsFormat(_ name: String, _ format: ArchiveFormat) {
        #expect(vm.archiveType(URL(filePath: "/\(name)")) == format)
    }
    
    @Test(arguments: ["a.txt", "zip", "tar.gz.txt"])
    func ignoresOtherFiles(_ name: String) {
        #expect(vm.isArchive(URL(filePath: "/\(name)")) == false)
    }
    
    @Test
    func tellsAndroidAndAppleAarApart() throws {
        let folder = try TemporaryFolder()
        let android = try folder.file("android.aar", Data([0x50, 0x4B, 0x03, 0x04]))
        let apple = try folder.file("apple.aar", "AA01")
        
        #expect(vm.archiveType(android) == .zip)
        #expect(vm.archiveType(apple) == .appleArchive)
    }
}
