import Foundation

struct ArchiveActivity {
    let fileName: String
    let isExtracting: Bool
    
    /// Stays nil for tools that do not report progress
    var progress: Double?
}
