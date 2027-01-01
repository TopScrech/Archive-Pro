import Foundation

struct ToolResult {
    let name: String
    let status: Int32
    let output: String
    
    private static let damagedArchiveMessages = [
        "Is not archive",
        "Bad archive",
        "End-of-central-directory signature not found",
        "Unrecognized archive format",
        "Error opening xar archive",
        "Invalid/non-supported archive stream"
    ]
    
    func contains(_ text: String) -> Bool {
        output.localizedCaseInsensitiveContains(text)
    }
    
    func requireSuccess() throws {
        guard status == 0 else {
            if Self.damagedArchiveMessages.contains(where: contains) {
                throw ArchiveError.damagedArchive
            }
            
            throw ArchiveError.toolFailed(name, status: status, details: details)
        }
    }
    
    /// The most useful line of the tool output, preferring explicit errors
    private var details: String {
        let lines = output
            .split { $0.isNewline || $0 == "\u{8}" } // Progress is erased with backspaces
            .map { $0.trimmingCharacters(in: .whitespaces.union(.controlCharacters)) }
            .map { $0.hasPrefix("\(name): ") ? String($0.dropFirst(name.count + 2)) : $0 }
            .filter { !$0.isEmpty }
        
        let keywords = ["error", "cannot", "can't", "not found", "no such file", "failed"]
        
        let line = lines.first { line in
            keywords.contains { line.localizedCaseInsensitiveContains($0) }
        }
        
        return String((line ?? lines.last ?? "").prefix(300))
    }
}
