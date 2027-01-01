import Foundation

struct ArchiveFailure {
    let fileName: String?
    let reason: String
    
    var message: String {
        if let fileName {
            "\(fileName)\n\(reason)"
        } else {
            reason
        }
    }
}
