import ScrechKit

struct ArchiveActivityView: View {
    @Environment(ArchiveVM.self) private var vm
    
    let activity: ArchiveActivity
    
    var body: some View {
        HStack {
            ProgressView(value: activity.progress) {
                Text(activity.isExtracting ? "Extracting \(activity.fileName)" : "Archiving \(activity.fileName)")
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .progressViewStyle(.linear)
            
            Button("Cancel", role: .cancel) {
                vm.cancel()
            }
            .buttonStyle(.bordered)
        }
        .padding()
        .background(.bar)
    }
}

#Preview {
    ArchiveActivityView(
        activity: ArchiveActivity(fileName: "Photos.zip", isExtracting: true, progress: 0.4)
    )
    .environment(ArchiveVM())
}
