import Foundation
import Testing
@testable import Archive_Pro

/// Serialized because the tests check the shared staging folder
@Suite(.serialized, .timeLimit(.minutes(1)))
struct ArchiveVMTests {
    private let vm: ArchiveVM
    private let folder: TemporaryFolder
    
    init() throws {
        folder = try TemporaryFolder()
        vm = try ArchiveVM(saveLocation: folder.folder("saved")) { _ in }
    }
    
    @Test
    func keepsExistingFiles() async throws {
        let file = try folder.file("source/a.txt", "new")
        try folder.file("saved/a.txt", "old")
        
        _ = await vm.process([file, file], format: .tarGz, encrypts: false)
        #expect(try folder.contents("saved") == ["a.txt", "archive 2.tar.gz", "archive.tar.gz"])
        
        let archive = folder.url.appending(path: "saved/archive.tar.gz")
        #expect(await vm.process([archive], format: .zip, encrypts: false))
        #expect(folder.text("saved/a.txt") == "old")
        #expect(folder.text("saved/a 2.txt") == "new")
    }
    
    /// zip, 7zz and rar add to an archive that already exists
    @Test(arguments: [(ArchiveFormat.zip, "zip"), (.sevenZ, "7z"), (.rar, "rar")])
    func newArchiveIgnoresPreviousOne(_ format: ArchiveFormat, _ fileExtension: String) async throws {
        let oldFile = try folder.file("source/old.txt", "old")
        let newFile = try folder.file("source/new.txt", "new")
        
        _ = await vm.process([oldFile], format: format, encrypts: false)
        _ = await vm.process([newFile], format: format, encrypts: false)
        #expect(try folder.contents("saved") == ["archive 2.\(fileExtension)", "archive.\(fileExtension)"])
        
        for (name, content) in [("archive", "old.txt"), ("archive 2", "new.txt")] {
            let archive = folder.url.appending(path: "saved/\(name).\(fileExtension)")
            try await vm.unarchive(at: archive, to: folder.folder(name))
            
            #expect(try folder.contents(name) == [content])
        }
    }
    
    @Test(arguments: ["zip", "7z", "rar", "tar", "tar.gz", "aar", "xar", "cpio"])
    func reportsDamagedArchive(_ fileExtension: String) async throws {
        let file = try folder.file("broken.\(fileExtension)", TemporaryFolder.randomData(count: 2_000))
        
        #expect(await vm.process([file], format: .zip, encrypts: false) == false)
        #expect(vm.isShowingFailures)
        #expect(vm.failures.map(\.reason) == [ArchiveError.damagedArchive.localizedDescription])
        #expect(try folder.contents("saved").isEmpty)
        #expect(isStagingEmpty)
    }
    
    @Test
    func continuesAfterFailure() async throws {
        let files = [
            try folder.folder("a folder"),
            try folder.file("a.txt", "content")
        ]
        
        _ = await vm.process(files, format: .gzip, encrypts: false)
        
        #expect(vm.failures.map(\.fileName) == ["a folder"])
        #expect(try folder.contents("saved") == ["archive.gz"])
    }
    
    @Test
    func cancelLeavesNothingBehind() async throws {
        let file = try folder.file("big.bin", TemporaryFolder.randomData(count: 100_000_000))
        let job = Task { await vm.process([file], format: .sevenZ, encrypts: false) }
        
        try await wait { vm.activity?.progress != nil }
        vm.cancel()
        
        #expect(await job.value == false)
        #expect(vm.activity == nil)
        #expect(vm.failures.isEmpty)
        #expect(try folder.contents("saved").isEmpty)
        #expect(isStagingEmpty)
    }
    
    @Test
    func asksAgainAfterWrongPassword() async throws {
        let file = try folder.file("a.txt", "content")
        
        let creation = Task { await vm.process([file, file], format: .sevenZ, encrypts: true) }
        try await answer("secret") { $0.isCreating }
        _ = await creation.value
        #expect(try folder.contents("saved").count == 2, "One password must cover the whole batch")
        
        let archive = folder.url.appending(path: "saved/archive.7z")
        let extraction = Task { await vm.process([archive], format: .zip, encrypts: false) }
        try await answer("wrong") { !$0.isCreating && !$0.isRetry }
        try await answer("secret") { $0.isRetry }
        
        #expect(await extraction.value)
        #expect(folder.text("saved/a.txt") == "content")
    }
    
    @Test
    func cancelsPasswordPrompt() async throws {
        let file = try folder.file("a.txt", "content")
        let job = Task { await vm.process([file], format: .rar, encrypts: true) }
        
        try await wait { vm.passwordRequest != nil }
        vm.cancel()
        _ = await job.value
        
        #expect(vm.passwordRequest == nil)
        #expect(vm.failures.isEmpty)
        #expect(try folder.contents("saved").isEmpty)
    }
    
    private var isStagingEmpty: Bool {
        let items = try? FileManager.default.contentsOfDirectory(atPath: Staging.rootURL.path)
        return items?.isEmpty ?? true
    }
    
    private func answer(_ password: String, when condition: (PasswordRequest) -> Bool) async throws {
        try await wait { vm.passwordRequest.map(condition) ?? false }
        vm.submitPassword(password)
    }
    
    private func wait(until condition: () -> Bool) async throws {
        while !condition() {
            try await Task.sleep(for: .milliseconds(5))
        }
    }
}
