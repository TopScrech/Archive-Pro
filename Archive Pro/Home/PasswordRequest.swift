import SwiftUI

struct PasswordRequest: Identifiable {
    let id = UUID()
    let fileName: String
    let format: ArchiveFormat
    let isCreating: Bool
    var isRetry = false
    
    var minimumLength: Int {
        format == .appleEncryptedArchive ? 20 : 1
    }
    
    /// 7zz refuses other characters when creating zip archives
    private var requiresASCII: Bool {
        isCreating && format == .zip
    }
    
    /// What prevents the password from being used, nil when it is fine
    func problem(with password: String, confirmation: String) -> LocalizedStringKey? {
        if password.count < minimumLength {
            minimumLength > 1 ? "Use at least \(minimumLength) characters" : "Enter a password"
        } else if requiresASCII, !password.allSatisfy(\.isASCII) {
            "Zip passwords can only contain Latin letters, digits and symbols"
        } else if isCreating, password != confirmation {
            "Passwords do not match"
        } else {
            nil
        }
    }
}
