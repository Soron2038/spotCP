import SwiftUI

// MARK: - File Row

struct FileRow: View {
    let entry: RemoteEntry
    let isSelected: Bool
    
    var body: some View {
        HStack(spacing: 12) {
            // Icon
            Image(systemName: iconName)
                .font(.system(size: 16))
                .foregroundColor(iconColor)
                .frame(width: 20)
            
            // Name
            Text(entry.name)
                .font(.system(size: 13))
                .lineLimit(1)
            
            Spacer()
            
            // Size (only for files)
            if entry.entryType == .file {
                Text(formatSize(entry.size))
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .frame(width: 80, alignment: .trailing)
            }
            
            // Permissions
            Text(entry.permissions)
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(.secondary)
                .frame(width: 90, alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(isSelected ? Color.accentColor.opacity(0.2) : Color.clear)
    }
    
    private var iconName: String {
        switch entry.entryType {
        case .directory:
            return "folder"
        case .file:
            return "doc"
        case .symlink:
            return "arrow.triangle.turn.up.right.diamond"
        }
    }
    
    private var iconColor: Color {
        switch entry.entryType {
        case .directory:
            return .blue
        case .file:
            return .primary
        case .symlink:
            return .purple
        }
    }
    
    private func formatSize(_ bytes: UInt64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(bytes))
    }
}

// MARK: - Parent Row

struct ParentRow: View {
    let isSelected: Bool
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "arrow.uturn.up")
                .font(.system(size: 14))
                .foregroundColor(.secondary)
                .frame(width: 20)
            Text("..")
                .font(.system(size: 13))
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(isSelected ? Color.accentColor.opacity(0.2) : Color.clear)
    }
}
