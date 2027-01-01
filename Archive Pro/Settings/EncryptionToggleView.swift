import ScrechKit

struct EncryptionToggleView: View {
    @Binding var encryptsArchives: Bool
    let archiveFormat: ArchiveFormat
    
    var body: some View {
        Section {
            Toggle("Protect new archives with a password", systemImage: "lock", isOn: $encryptsArchives)
                .disabled(!archiveFormat.hasOptionalPassword)
        } footer: {
            Text("Works with Zip, 7z and Rar, Apple Encrypted Archive always needs a password")
                .secondary()
        }
    }
}

#Preview {
    Form {
        EncryptionToggleView(encryptsArchives: .constant(true), archiveFormat: .zip)
    }
    .formStyle(.grouped)
}
