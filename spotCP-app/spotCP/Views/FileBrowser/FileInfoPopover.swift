import SwiftUI

// MARK: - File Info Popover

struct FileInfoPopover: View {
    let entry: RemoteEntry
    let onDelete: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header with icon and name
            HStack(spacing: 10) {
                Image(systemName: iconName)
                    .font(.system(size: 28))
                    .foregroundColor(iconColor)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.name)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(2)
                    Text(typeDescription)
                        .font(.system(size: 11))
                        .foregroundColor(Color(nsColor: .secondaryLabelColor))
                }
            }
            
            Divider()
            
            // Details grid
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                if entry.entryType == .file {
                    GridRow {
                        Text("Größe:")
                            .font(.system(size: 11))
                            .foregroundColor(Color(nsColor: .secondaryLabelColor))
                        Text(formatSize(entry.size))
                            .font(.system(size: 11))
                    }
                }
                
                GridRow {
                    Text("Eigentümer:")
                        .font(.system(size: 11))
                        .foregroundColor(Color(nsColor: .secondaryLabelColor))
                    Text(entry.owner)
                        .font(.system(size: 11))
                }
                
                GridRow {
                    Text("Rechte:")
                        .font(.system(size: 11))
                        .foregroundColor(Color(nsColor: .secondaryLabelColor))
                    Text(entry.permissions)
                        .font(.system(size: 11, design: .monospaced))
                }
                
                GridRow {
                    Text("Geändert:")
                        .font(.system(size: 11))
                        .foregroundColor(Color(nsColor: .secondaryLabelColor))
                    Text(formatDate(entry.modifiedAt))
                        .font(.system(size: 11))
                }
            }
            
            Divider()
            
            // Delete button
            Button(action: onDelete) {
                HStack {
                    Image(systemName: "trash")
                        .font(.system(size: 11))
                    Text(entry.entryType == .directory ? "Ordner löschen…" : "Datei löschen…")
                        .font(.system(size: 11))
                }
                .foregroundColor(.red)
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .frame(minWidth: 200)
    }
    
    private var iconName: String {
        switch entry.entryType {
        case .directory:
            return "folder.fill"
        case .file:
            return "doc.fill"
        case .symlink:
            return "arrow.triangle.turn.up.right.diamond.fill"
        }
    }
    
    private var iconColor: Color {
        switch entry.entryType {
        case .directory:
            return .blue
        case .file:
            return Color(nsColor: .systemGray)
        case .symlink:
            return .purple
        }
    }
    
    private var typeDescription: String {
        switch entry.entryType {
        case .directory:
            return "Ordner"
        case .file:
            return "Datei"
        case .symlink:
            return "Symbolischer Link"
        }
    }
    
    private func formatSize(_ bytes: UInt64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(bytes))
    }
    
    private func formatDate(_ timestamp: Int64) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.locale = Locale.current
        return formatter.string(from: date)
    }
}
