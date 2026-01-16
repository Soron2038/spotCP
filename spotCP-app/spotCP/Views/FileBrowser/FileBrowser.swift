import SwiftUI
import UniformTypeIdentifiers

// MARK: - Notification Names for Context Menu Actions
extension Notification.Name {
    static let triggerDownload = Notification.Name("triggerDownload")
}

struct FileBrowser: View {
    @ObservedObject var appState: AppState
    @State private var isDropTargeted = false
    @State private var popoverAnchor: CGRect = .zero
    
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
                                    appState.showInfoPopover = false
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
                            .background(
                                GeometryReader { geo in
                                    Color.clear
                                        .onChange(of: appState.selectedIndex) { newIndex in
                                            if newIndex == index {
                                                popoverAnchor = geo.frame(in: .named("filelist"))
                                            }
                                        }
                                        .onAppear {
                                            if appState.selectedIndex == index {
                                                popoverAnchor = geo.frame(in: .named("filelist"))
                                            }
                                        }
                                }
                            )
                            .onTapGesture(count: 2) {
                                // Double-click: open folder or preview file
                                Task {
                                    await appState.openOrPreview(at: index)
                                }
                            }
                            .onTapGesture(count: 1) {
                                appState.selectedIndex = index
                            }
                            .contextMenu {
                                Button {
                                    appState.selectedIndex = index
                                    appState.showInfoPopover = true
                                } label: {
                                    Label("Informationen", systemImage: "info.circle")
                                }
                                
                                Divider()
                                
                                Button {
                                    appState.selectedIndex = index
                                    // Trigger download - need to call from window
                                    NotificationCenter.default.post(name: .triggerDownload, object: nil)
                                } label: {
                                    Label("Download", systemImage: "arrow.down.circle")
                                }
                                
                                Divider()
                                
                                Button(role: .destructive) {
                                    appState.selectedIndex = index
                                    appState.deleteSelected()
                                } label: {
                                    Label("Löschen", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
                .coordinateSpace(name: "filelist")
                .onChange(of: appState.selectedIndex) { newIndex in
                    withAnimation(.easeInOut(duration: 0.15)) {
                        proxy.scrollTo(newIndex, anchor: .center)
                    }
                    // Close popover when selection changes
                    appState.showInfoPopover = false
                }
            }
            .frame(maxHeight: 300)
            .popover(isPresented: $appState.showInfoPopover, arrowEdge: .trailing) {
                if let entry = appState.selectedEntry {
                    FileInfoPopover(entry: entry) {
                        appState.showInfoPopover = false
                        appState.deleteSelected()
                    }
                }
            }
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
        
        let hasCommand = event.modifierFlags.contains(.command)
        
        switch event.keyCode {
        case 126: // Arrow Up
            if hasCommand {
                // ⌘↑ - go up
                Task { @MainActor in
                    await appState.navigateUp()
                }
            } else {
                Task { @MainActor in
                    appState.moveSelectionUp()
                }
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
        case 34: // "i" key - ⌘I for info
            if hasCommand {
                Task { @MainActor in
                    appState.toggleInfoPopover()
                }
            } else {
                super.keyDown(with: event)
            }
        case 47: // "." key - ⌘⇧. for hidden files toggle
            if hasCommand && event.modifierFlags.contains(.shift) {
                Task { @MainActor in
                    appState.toggleHiddenFiles()
                }
            } else {
                super.keyDown(with: event)
            }
        default:
            super.keyDown(with: event)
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
