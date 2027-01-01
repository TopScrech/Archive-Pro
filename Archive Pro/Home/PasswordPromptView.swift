import ScrechKit

struct PasswordPromptView: View {
    @Environment(ArchiveVM.self) private var vm
    
    let request: PasswordRequest
    
    @State private var password = ""
    @State private var confirmation = ""
    
    var body: some View {
        let problem = request.problem(with: password, confirmation: confirmation)
        
        Form {
            Section {
                SecureField("Password", text: $password)
                
                if request.isCreating {
                    SecureField("Repeat password", text: $confirmation)
                }
            } header: {
                Text(request.isCreating ? "Choose a password for the new archive" : "Enter the password for \(request.fileName)")
            } footer: {
                if request.isRetry, password.isEmpty {
                    Text("Wrong password, try again")
                        .foregroundStyle(.red)
                } else if let problem {
                    Text(problem)
                        .secondary()
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 400)
        .fixedSize(horizontal: false, vertical: true)
        .interactiveDismissDisabled()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel", role: .cancel) {
                    vm.cancel()
                }
            }
            
            ToolbarItem(placement: .confirmationAction) {
                Button("Continue") {
                    vm.submitPassword(password)
                }
                .disabled(problem != nil)
            }
        }
    }
}

#Preview {
    PasswordPromptView(
        request: PasswordRequest(fileName: "Photos.zip", format: .zip, isCreating: true)
    )
    .environment(ArchiveVM())
}
