import SwiftUI

/// Shows active transfer progress with cancel button
struct TransferProgressView: View {
    @ObservedObject var transfer: TransferState
    
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                // Operation icon
                Image(systemName: transfer.operation.icon)
                    .font(.system(size: 16))
                    .foregroundColor(.accentColor)
                
                VStack(alignment: .leading, spacing: 2) {
                    // Label (file/folder name)
                    Text(transfer.label)
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                    
                    // Current file being transferred (for directories)
                    if !transfer.currentFile.isEmpty && transfer.currentFile != transfer.label {
                        Text(transfer.currentFile)
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
                
                Spacer()
                
                // Progress text
                Text(transfer.progressText)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(.secondary)
                
                // Cancel button
                Button(action: {
                    transfer.cancel()
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("Abbrechen")
            }
            
            // Progress bar
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    // Background
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color(nsColor: .separatorColor))
                        .frame(height: 4)
                    
                    // Progress
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.accentColor)
                        .frame(width: geometry.size.width * transfer.progress, height: 4)
                        .animation(.linear(duration: 0.1), value: transfer.progress)
                }
            }
            .frame(height: 4)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.5))
    }
}

/// Container for showing multiple active transfers
struct TransferListView: View {
    let transfers: [TransferState]
    
    var body: some View {
        VStack(spacing: 0) {
            ForEach(transfers) { transfer in
                if !transfer.isComplete {
                    TransferProgressView(transfer: transfer)
                    
                    if transfer.id != transfers.last?.id {
                        Divider()
                            .opacity(0.3)
                    }
                }
            }
        }
    }
}

#Preview {
    let transfer = TransferState(operation: .download, label: "example-folder")
    transfer.transferred = 1024 * 1024 * 50
    transfer.total = 1024 * 1024 * 100
    transfer.currentFile = "subdir/file.txt"
    
    return TransferProgressView(transfer: transfer)
        .frame(width: 680)
}
