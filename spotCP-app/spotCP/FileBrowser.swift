import SwiftUI
import UniformTypeIdentifiers

struct FileBrowser: View {
    @ObservedObject var appState: AppState
    @State private var isDropTargeted = false
    
    var body: some View {
        VStack(spacing: 0) {
            // Breadcrumb navigation bar with server name
            BreadcrumbBar(appState: appState, serverName: extractServerName(from: appState.connectionString))
            
            Divider()
                .opacity(0.3)
            
            // File list with drop support
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        // Parent directory row ".."
                        if appState.currentPath != "/" {
                            ParentRow(isSelected: appState.selectedIndex == -1)
                                .id(-1)
                                .contentShape(Rectangle())
                                .onTapGesture(count: 2) {
                                    Task { await appState.navigateUp() }
                                }
                                .onTapGesture(count: 1) {
                                    appState.selectedIndex = -1
                                }
                        }
                        
                        // Entries
                        ForEach(Array(appState.visibleEntries.enumerated()), id: \.offset) { index, entry in
                            FileRow(
                                entry: entry,
                                isSelected: index == appState.selectedIndex
                            )
                            .id(index)
                            .contentShape(Rectangle())
                            .onTapGesture(count: 2) {
                                // Double-click: open folder or preview file
                                Task {
                                    await appState.openOrPreview(at: index)
                                }
                            }
                            .onTapGesture(count: 1) {
                                appState.selectedIndex = index
                            }
                        }
                    }
                }
                .onChange(of: appState.selectedIndex) { newIndex in
                    withAnimation(.easeInOut(duration: 0.15)) {
                        proxy.scrollTo(newIndex, anchor: .center)
                    }
                }
            }
            .frame(maxHeight: 300)
            // Drop zone for uploads
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(Color.accentColor, lineWidth: 2)
                    .background(Color.accentColor.opacity(0.1))
                    .opacity(isDropTargeted ? 1 : 0)
                    .animation(.easeInOut(duration: 0.15), value: isDropTargeted)
                    .allowsHitTesting(false)
            )
            .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                handleDrop(providers: providers)
                return true
            }
            
            Divider()
                .opacity(0.3)
            
            // Shortcut hints footer
            ShortcutHintsFooter()
        }
        .background(KeyboardHandler(appState: appState))
    }
    
    /// Extracts the server/host part from a connection string like "user@host" or "user@host:port"
    private func extractServerName(from connectionString: String) -> String {
        // Format: user@host or user@host:port
        guard let atIndex = connectionString.firstIndex(of: "@") else {
            return connectionString // fallback: return whole string
        }
        var host = String(connectionString[connectionString.index(after: atIndex)...])
        // Remove port if present
        if let colonIndex = host.firstIndex(of: ":") {
            host = String(host[..<colonIndex])
        }
        return host
    }
    
    private func handleDrop(providers: [NSItemProvider]) {
        var urls: [URL] = []
        let group = DispatchGroup()
        
        for provider in providers {
            // Check if provider can load URL
            if provider.canLoadObject(ofClass: URL.self) {
                group.enter()
                _ = provider.loadObject(ofClass: URL.self) { url, error in
                    defer { group.leave() }
                    if let url = url {
                        urls.append(url)
                    }
                }
            } else if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                // Fallback: try loading as file URL data
                group.enter()
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, error in
                    defer { group.leave() }
                    if let data = item as? Data,
                       let url = URL(dataRepresentation: data, relativeTo: nil, isAbsolute: true) {
                        urls.append(url)
                    } else if let urlString = item as? String,
                              let url = URL(string: urlString) {
                        urls.append(url)
                    } else if let url = item as? URL {
                        urls.append(url)
                    }
                }
            }
        }
        
        group.notify(queue: .main) {
            if !urls.isEmpty {
                self.appState.upload(items: urls)
            }
        }
    }
}

// MARK: - Breadcrumb Navigation Bar

struct BreadcrumbBar: View {
    @ObservedObject var appState: AppState
    let serverName: String
    
    var body: some View {
        HStack(spacing: 4) {
            // Back button
            Button(action: {
                Task {
                    await appState.navigateUp()
                }
            }) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(appState.currentPath == "/" ? Color(nsColor: .tertiaryLabelColor) : Color(nsColor: .secondaryLabelColor))
            }
            .buttonStyle(.plain)
            .disabled(appState.currentPath == "/")
            .help("Übergeordneter Ordner (⌫)")
            
            Divider()
                .frame(height: 16)
                .padding(.horizontal, 6)
            
            // Server name
            HStack(spacing: 4) {
                Image(systemName: "server.rack")
                    .font(.system(size: 10))
                    .foregroundColor(Color(nsColor: .tertiaryLabelColor))
                Text(serverName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Color(nsColor: .secondaryLabelColor))
            }
            
            Text(":")
                .font(.system(size: 12))
                .foregroundColor(Color(nsColor: .tertiaryLabelColor))
                .padding(.horizontal, 2)
            
            // Breadcrumb path
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    ForEach(Array(pathComponents.enumerated()), id: \.offset) { index, component in
                        if index > 0 {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 9))
                                .foregroundColor(Color(nsColor: .tertiaryLabelColor))
                        }
                        
                        Button(action: {
                            Task {
                                await navigateToComponent(at: index)
                            }
                        }) {
                            Text(component.name)
                                .font(.system(size: 12))
                                .foregroundColor(index == pathComponents.count - 1 ? Color(nsColor: .labelColor) : Color(nsColor: .secondaryLabelColor))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            
            Spacer()
            
            // Item count
            Text("\(appState.visibleEntries.count) Objekte")
                .font(.system(size: 11))
                .foregroundColor(Color(nsColor: .tertiaryLabelColor))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
    
    private var pathComponents: [(name: String, path: String)] {
        var components: [(name: String, path: String)] = []
        let parts = appState.currentPath.split(separator: "/").map(String.init)
        
        // Root
        components.append((name: "/", path: "/"))
        
        // Build path for each component
        var currentPath = ""
        for part in parts {
            currentPath += "/" + part
            components.append((name: part, path: currentPath))
        }
        
        return components
    }
    
    private func navigateToComponent(at index: Int) async {
        let targetPath = pathComponents[index].path
        if targetPath != appState.currentPath {
            await appState.loadDirectory(path: targetPath)
        }
    }
}

// MARK: - Keyboard Handler

struct KeyboardHandler: NSViewRepresentable {
    @ObservedObject var appState: AppState
    
    func makeNSView(context: Context) -> KeyboardView {
        let view = KeyboardView()
        view.appState = appState
        return view
    }
    
    func updateNSView(_ nsView: KeyboardView, context: Context) {
        nsView.appState = appState
    }
}

class KeyboardView: NSView {
    var appState: AppState?
    
    override var acceptsFirstResponder: Bool { true }
    
    override func keyDown(with event: NSEvent) {
        guard let appState = appState else {
            super.keyDown(with: event)
            return
        }
        
        switch event.keyCode {
        case 126: // Arrow Up
            Task { @MainActor in
                appState.moveSelectionUp()
            }
        case 125: // Arrow Down
            Task { @MainActor in
                appState.moveSelectionDown()
            }
        case 36: // Enter/Return - open directory
            Task { @MainActor in
                await appState.openDirectory(at: appState.selectedIndex)
            }
        case 51: // Backspace - go up
            Task { @MainActor in
                await appState.navigateUp()
            }
        default:
            // ⌘↑ - go up
            if event.modifierFlags.contains(.command) && event.keyCode == 126 {
                Task { @MainActor in
                    await appState.navigateUp()
                }
            } else {
                super.keyDown(with: event)
            }
        }
    }
}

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

// MARK: - Shortcut Hints Footer

struct ShortcutHintsFooter: View {
    var body: some View {
        HStack(spacing: 16) {
            Spacer()
            
            // Download shortcut
            ShortcutHint(shortcut: "⌘D", action: "Download")
            
            // Upload shortcut
            ShortcutHint(shortcut: "⌘U", action: "Upload")
            
            // Info shortcut
            ShortcutHint(shortcut: "⌘I", action: "Info")
            
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }
}

struct ShortcutHint: View {
    let shortcut: String
    let action: String
    
    var body: some View {
        HStack(spacing: 4) {
            Text(shortcut)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundColor(Color(nsColor: .tertiaryLabelColor))
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
                .background(
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color(nsColor: .quaternaryLabelColor).opacity(0.5))
                )
            Text(action)
                .font(.system(size: 10))
                .foregroundColor(Color(nsColor: .tertiaryLabelColor))
        }
    }
}

#Preview {
    FileBrowser(appState: {
        let state = AppState()
        state.isConnected = true
        state.currentPath = "/home/user"
        return state
    }())
    .frame(width: 680)
}
