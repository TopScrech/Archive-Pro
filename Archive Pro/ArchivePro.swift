import ScrechKit

@main
struct ArchivePro: App {
    @StateObject private var store = ValueStore()
    @State private var archiveVM = ArchiveVM()
    private var nav: NavModel = .shared
    
    init() {
        Staging.removeLeftovers()
    }
    
    var body: some Scene {
        Window("Archive Pro", id: "main") {
            ArchiveWindowView()
                .environment(nav)
                .environment(archiveVM)
                .environmentObject(store)
        }
        .commands {
            ArchiveProCommands(nav: nav)
        }
    }
}
