import Testing
@testable import Archive_Pro

struct PasswordRequestTests {
    @Test(arguments: [
        (ArchiveFormat.zip, true, "secret", "secret", true),
        (.zip, true, "secret", "other", false),
        (.zip, true, "", "", false),
        (.zip, true, "пароль", "пароль", false),
        (.zip, false, "пароль", "", true),
        (.rar, true, "пароль", "пароль", true),
        (.appleEncryptedArchive, true, "too short", "too short", false),
        (.appleEncryptedArchive, false, "exactly 20 character", "", true)
    ])
    func validates(
        _ format: ArchiveFormat,
        isCreating: Bool,
        password: String,
        confirmation: String,
        isValid: Bool
    ) {
        let request = PasswordRequest(fileName: "a", format: format, isCreating: isCreating)
        #expect((request.problem(with: password, confirmation: confirmation) == nil) == isValid)
    }
}
