import SwiftUI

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
            
            // Hidden files toggle button
            Button(action: {
                appState.toggleHiddenFiles()
            }) {
                Image(systemName: appState.showHiddenFiles ? "eye" : "eye.slash")
                    .font(.system(size: 11))
                    .foregroundColor(appState.showHiddenFiles ? Color(nsColor: .secondaryLabelColor) : Color(nsColor: .tertiaryLabelColor))
            }
            .buttonStyle(.plain)
            .help(appState.showHiddenFiles ? "Versteckte Dateien ausblenden (⌘⇧.)" : "Versteckte Dateien anzeigen (⌘⇧.)")
            
            Divider()
                .frame(height: 12)
                .padding(.horizontal, 4)
            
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
