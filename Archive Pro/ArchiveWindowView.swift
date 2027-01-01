import ScrechKit

struct ArchiveWindowView: View {
    @Environment(ArchiveVM.self) private var archiveVM
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: ValueStore
    
    var body: some View {
        @Bindable var archiveVM = archiveVM
        
        VStack(spacing: 0) {
            AppContainer()
            
            if let activity = archiveVM.activity {
                ArchiveActivityView(activity: activity)
            }
        }
        .sheet(item: $archiveVM.passwordRequest) {
            PasswordPromptView(request: $0)
        }
        .alert("Some items could not be processed", isPresented: $archiveVM.isShowingFailures) {
            Button("OK", action: archiveVM.clearFailures)
        } message: {
            Text(archiveVM.failureMessage)
        }
        .onOpenURL { url in
            Task {
                let didExtractArchive = await archiveVM.process(
                    [url],
                    format: store.archiveFormat,
                    encrypts: store.encryptsArchives
                )
                
                if didExtractArchive {
                    dismiss()
                }
            }
        }
    }
}
