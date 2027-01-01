import ScrechKit
import OSLog

@Observable
final class ArchiveVM {
    private(set) var activity: ArchiveActivity?
    private(set) var failures: [ArchiveFailure] = []
    var passwordRequest: PasswordRequest?
    var isShowingFailures = false
    
    /// The first batch is running, the rest wait for their turn
    private var batches: [Task<Bool, Never>] = []
    private var passwordContinuation: CheckedContinuation<String?, Never>?
    
    private let customSaveLocation: URL?
    private let reveal: (URL) -> Void
    
    /// - Parameters:
    ///   - saveLocation: Replaces the location from the settings
    ///   - reveal: Shows the folder with the results
    init(
        saveLocation: URL? = nil,
        reveal: @escaping (URL) -> Void = { openInFinder(rootedAt: $0.path) }
    ) {
        customSaveLocation = saveLocation
        self.reveal = reveal
        
        // Tools would outlive the app otherwise
        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.cancelAll()
            }
        }
    }
    
    /// Extracts archives and packs everything else
    /// - Returns: true when every item was an extracted archive and nothing else needs attention
    func process(_ urls: [URL], format: ArchiveFormat, encrypts: Bool) async -> Bool {
        let previousBatch = batches.last
        
        let batch = Task {
            _ = await previousBatch?.value
            let didExtractAll = await runBatch(urls, format: format, encrypts: encrypts)
            batches.removeFirst()
            
            return didExtractAll
        }
        
        batches.append(batch)
        
        return await batch.value && batches.isEmpty && failures.isEmpty
    }
    
    /// Stops the running batch
    func cancel() {
        batches.first?.cancel()
        submitPassword(nil)
    }
    
    func submitPassword(_ password: String?) {
        passwordRequest = nil
        passwordContinuation?.resume(returning: password)
        passwordContinuation = nil
    }
    
    func report(_ error: Error, fileName: String? = nil) {
        Logger().error("\(error)")
        failures.append(ArchiveFailure(fileName: fileName, reason: error.localizedDescription))
        isShowingFailures = true
    }
    
    func clearFailures() {
        failures = []
    }
    
    /// A long list would push the alert buttons off screen
    var failureMessage: String {
        let limit = 5
        var messages = failures.prefix(limit).map(\.message)
        
        if failures.count > limit {
            messages.append(String(localized: "And \(failures.count - limit) more"))
        }
        
        return messages.joined(separator: "\n\n")
    }
    
    private func cancelAll() {
        batches.forEach { $0.cancel() }
        submitPassword(nil)
    }
    
    private func runBatch(_ urls: [URL], format: ArchiveFormat, encrypts: Bool) async -> Bool {
        defer {
            activity = nil
        }
        
        var didExtractAll = true
        var newArchivePassword: String?
        
        for url in urls {
            do {
                try Task.checkCancellation()
                
                if isArchive(url) {
                    try await extract(url)
                    continue
                }
                
                didExtractAll = false
                activity = ArchiveActivity(fileName: url.lastPathComponent, isExtracting: false)
                
                let needsPassword = format == .appleEncryptedArchive || (encrypts && format.hasOptionalPassword)
                
                // One password for the whole batch
                if needsPassword, newArchivePassword == nil {
                    newArchivePassword = try await askForPassword(
                        PasswordRequest(fileName: url.lastPathComponent, format: format, isCreating: true)
                    )
                }
                
                try await archive(url, format: format, password: newArchivePassword)
            } catch is CancellationError {
                return false
            } catch {
                didExtractAll = false
                report(error, fileName: url.lastPathComponent)
            }
        }
        
        return didExtractAll
    }
    
    private func extract(_ url: URL) async throws {
        guard let format = archiveType(url) else {
            throw ArchiveError.unsupportedFormat
        }
        
        var request = PasswordRequest(fileName: url.lastPathComponent, format: format, isCreating: false)
        var password: String?
        
        activity = ArchiveActivity(fileName: url.lastPathComponent, isExtracting: true)
        
        if format == .appleEncryptedArchive {
            password = try await askForPassword(request)
        }
        
        while true {
            do {
                let saveLocation = try await withStaging {
                    try await unarchive(at: url, to: $0, password: password)
                }
                
                reveal(saveLocation)
                return
            } catch ArchiveError.passwordRequired {
                password = try await askForPassword(request)
            } catch ArchiveError.wrongPassword {
                request = PasswordRequest(
                    fileName: request.fileName,
                    format: format,
                    isCreating: false,
                    isRetry: true
                )
                
                password = try await askForPassword(request)
            }
        }
    }
    
    private func archive(_ url: URL, format: ArchiveFormat, password: String?) async throws {
        let saveLocation = try await withStaging {
            try await createArchive(from: url, at: $0, format: format, password: password)
        }
        
        reveal(saveLocation)
    }
    
    /// Saves the results only if the whole operation succeeds
    private func withStaging(_ operation: (URL) async throws -> Void) async throws -> URL {
        let stagingURL = try Staging.create()
        activity?.progress = nil
        
        do {
            try await operation(stagingURL)
            
            let saveLocation = try customSaveLocation ?? getSaveLocation()
            try await Staging.moveContents(of: stagingURL, to: saveLocation)
            await Staging.remove(stagingURL)
            
            return saveLocation
        } catch {
            await Staging.remove(stagingURL)
            throw error
        }
    }
    
    private func askForPassword(_ request: PasswordRequest) async throws -> String {
        try Task.checkCancellation()
        
        let password = await withCheckedContinuation {
            passwordContinuation = $0
            passwordRequest = request
        }
        
        guard let password else {
            throw CancellationError()
        }
        
        return password
    }
    
    private func updateProgress(_ progress: Double) {
        activity?.progress = progress
    }
    
    func isArchive(_ url: URL) -> Bool {
        archiveType(url) != nil
    }
    
    func archiveType(_ url: URL) -> ArchiveFormat? {
        let ext = url.pathExtension.lowercased()
        let parentExt = url.deletingPathExtension().pathExtension.lowercased()
        
        switch ext {
        case "7z", "ar", "arj", "cab", "chm", "cramfs", "deb", "dmg", "fat", "hfs", "img", "iso", "lzh", "msi", "ntfs", "qcow", "qcow2", "rpm", "squashfs", "udf", "vdi", "vhd", "vhdx", "vmdk", "wim", "z", "zst": return .sevenZ
        case "apk", "appx", "cbz", "docx", "ear", "epub", "ipa", "jar", "odp", "ods", "odt", "pptx", "vsix", "war", "whl", "xlsx": return .zip
        case "aar": return archiveTypeForAar(url)
        case "aea": return .appleEncryptedArchive
        case "cpio": return .cpio
        case "pkg", "xar": return .xar
        case "rar": return .rar
        case "tar": return .tar
        case "taz": return .tarGz
        case "tbz": return .tarBz2
        case "tbz2": return .tarBz2
        case "tgz": return .tarGz
        case "tlz", "tlzma": return .tarLzma
        case "txz": return .tarXz
        case "xip": return .xip
        case "zip": return .zip
        case "lzma" where parentExt == "tar": return .tarLzma
        case "bz2" where parentExt == "tar": return .tarBz2
        case "gz" where parentExt == "tar": return .tarGz
        case "xz" where parentExt == "tar": return .tarXz
        case "bz2", "gz", "lzma", "xz": return .sevenZ
        default: return nil
        }
    }
    
    func unarchive(at archiveURL: URL, to saveLocation: URL, password: String? = nil) async throws {
        switch archiveType(archiveURL) {
        case .sevenZ: try await Archiver.extract7zArchive(at: archiveURL, to: saveLocation, password: password, onProgress: updateProgress)
        case .zip: try await Archiver.extractZipArchive(at: archiveURL, to: saveLocation, password: password, onProgress: updateProgress)
        case .rar: try await Archiver.extractRarArchive(at: archiveURL, to: saveLocation, password: password, onProgress: updateProgress)
        case .tar, .tarGz, .tarBz2, .tarXz, .tarLzma: try await Archiver.extractTarArchive(at: archiveURL, to: saveLocation)
        case .cpio: try await Archiver.extractCpioArchive(at: archiveURL, to: saveLocation)
        case .appleArchive, .appleEncryptedArchive: try await Archiver.extractAppleArchive(at: archiveURL, to: saveLocation, password: password)
        case .xar: try await Archiver.extractXarArchive(at: archiveURL, to: saveLocation)
        case .xip: try await Archiver.extractXipArchive(at: archiveURL, to: saveLocation)
        case .gzip, nil: throw ArchiveError.unsupportedFormat
        }
    }
    
    func createArchive(
        from sourceURL: URL,
        at saveLocation: URL,
        format: ArchiveFormat,
        password: String? = nil
    ) async throws {
        
        switch format {
        case .tar: try await Archiver.createTarArchive(from: sourceURL, at: saveLocation)
        case .zip: try await Archiver.createZipArchive(from: sourceURL, at: saveLocation, password: password, onProgress: updateProgress)
        case .gzip: try await Archiver.createGzipArchive(from: sourceURL, at: saveLocation)
        case .tarGz: try await Archiver.createTarArchive(from: sourceURL, at: saveLocation, fileExtension: "tar.gz", compression: "--gzip")
        case .tarBz2: try await Archiver.createTarArchive(from: sourceURL, at: saveLocation, fileExtension: "tar.bz2", compression: "--bzip2")
        case .tarXz: try await Archiver.createTarArchive(from: sourceURL, at: saveLocation, fileExtension: "tar.xz", compression: "--xz")
        case .tarLzma: try await Archiver.createTarArchive(from: sourceURL, at: saveLocation, fileExtension: "tar.lzma", compression: "--lzma")
        case .cpio: try await Archiver.createCpioArchive(from: sourceURL, at: saveLocation)
        case .rar: try await Archiver.createRarArchive(from: sourceURL, at: saveLocation, password: password, onProgress: updateProgress)
        case .sevenZ: try await Archiver.create7zArchive(from: sourceURL, at: saveLocation, password: password, onProgress: updateProgress)
        case .appleArchive, .appleEncryptedArchive: try await Archiver.createAppleArchive(from: sourceURL, at: saveLocation, password: password)
        case .xar: try await Archiver.createXarArchive(from: sourceURL, at: saveLocation)
        case .xip: throw ArchiveError.unsupportedFormat
        }
    }
    
    private func archiveTypeForAar(_ url: URL) -> ArchiveFormat {
        looksLikeZipContainer(url) ? .zip : .appleArchive
    }

    private func looksLikeZipContainer(_ url: URL) -> Bool {
        guard let magic = fileMagic(for: url) else {
            return false
        }

        return magic == [0x50, 0x4B, 0x03, 0x04]
            || magic == [0x50, 0x4B, 0x05, 0x06]
            || magic == [0x50, 0x4B, 0x07, 0x08]
    }

    private func fileMagic(for url: URL) -> [UInt8]? {
        guard let fileHandle = try? FileHandle(forReadingFrom: url) else {
            return nil
        }

        defer {
            try? fileHandle.close()
        }

        guard
            let data = try? fileHandle.read(upToCount: 4),
            data.count == 4
        else {
            return nil
        }

        return [UInt8](data)
    }
    
    func getSaveLocation() throws -> URL {
        switch ValueStore().savingLocation {
        case .tmpDir:
            try createTmpDir()
            
        case .downloads:
            URL.downloadsDirectory
        }
    }
    
    private func isDirectory(_ url: URL) -> Bool {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        
        fm.fileExists(
            atPath: url.path,
            isDirectory: &isDir
        )
        
        return isDir.boolValue
    }
    
    func fileSize(_ url: URL) {
        let fm = FileManager.default
        
        let attributes = try? fm.attributesOfItem(atPath: url.path)
        let size = attributes?[.size] as? Int ?? 0
        
        print(formatBytes(size))
        //        return formatBytes(size)
    }
    
    func createTmpDir() throws -> URL {
        let tmpDir = URL.temporaryDirectory.appending(path: UUID().uuidString)
        
        try FileManager.default.createDirectory(
            at: tmpDir,
            withIntermediateDirectories: true
        )
        
        return tmpDir
    }
}
