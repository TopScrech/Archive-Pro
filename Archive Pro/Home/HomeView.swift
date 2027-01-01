import ScrechKit
import OSLog
import UniformTypeIdentifiers

struct HomeView: View {
    @Environment(ArchiveVM.self) private var archiveVM
    @EnvironmentObject private var store: ValueStore
    
    @State private var isTargeted = false
    
    var body: some View {
        DropZoneView(isTargeted: isTargeted)
            .padding(16)
            .onDrop(of: [.fileURL], isTargeted: $isTargeted) { providers in
                Task {
                    await handleDrop(providers)
                }
                
                return true
            }
    }
    
    private func handleDrop(_ providers: [NSItemProvider]) async {
        var urls: [URL] = []
        
        for provider in providers {
            if let url = await loadURL(from: provider) {
                urls.append(url)
            } else {
                archiveVM.report(ArchiveError.unreadableDrop)
            }
        }
        
        _ = await archiveVM.process(
            urls,
            format: store.archiveFormat,
            encrypts: store.encryptsArchives
        )
    }
    
    private func loadURL(from provider: NSItemProvider) async -> URL? {
        guard provider.canLoadObject(ofClass: URL.self) else {
            return nil
        }
        
        return await withCheckedContinuation { continuation in
            _ = provider.loadObject(ofClass: URL.self) { url, error in
                if let error {
                    Logger().error("\(error)")
                }
                
                continuation.resume(returning: url)
            }
        }
    }
}

#Preview {
    HomeView()
        .environment(ArchiveVM())
        .environmentObject(ValueStore())
}
