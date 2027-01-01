import Foundation

enum ArchiveError: LocalizedError {
    case toolMissing(String)
    case toolFailed(String, status: Int32, details: String)
    case passwordRequired
    case wrongPassword
    case damagedArchive
    case gzipNeedsSingleFile
    case unsupportedFormat
    case unreadableDrop
    
    var errorDescription: String? {
        switch self {
        case .toolMissing(let name):
            String(localized: "The \(name) tool is missing from the app")
            
        case .toolFailed(let name, let status, let details):
            if details.isEmpty {
                String(localized: "\(name) failed with code \(Int(status))")
            } else {
                "\(name): \(details)"
            }
            
        case .passwordRequired:
            String(localized: "This archive needs a password")
            
        case .wrongPassword:
            String(localized: "Wrong password")
            
        case .damagedArchive:
            String(localized: "The file is damaged or is not a valid archive")
            
        case .gzipNeedsSingleFile:
            String(localized: "Gzip can only compress a single file, choose another format for folders")
            
        case .unsupportedFormat:
            String(localized: "This format is not supported")
            
        case .unreadableDrop:
            String(localized: "Could not read the dropped item")
        }
    }
}
