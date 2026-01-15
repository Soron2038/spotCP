import SwiftUI

struct ConnectionBar: View {
    @ObservedObject var appState: AppState
    @FocusState private var isFocused: Bool
    @State private var suggestions: [ConnectionHistoryEntry] = []
    @State private var selectedSuggestionIndex: Int = -1
    @State private var showSuggestions: Bool = false
    
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                // Magnifying glass icon like Spotlight
                Image(systemName: appState.isConnected ? "magnifyingglass" : "bolt.horizontal.circle")
                    .font(.system(size: 22, weight: .light))
                    .foregroundColor(Color(nsColor: .tertiaryLabelColor))
                
                if appState.isConnected {
                    // Search field when connected
                    TextField("Suchen…", text: $appState.searchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 22, weight: .light))
                        .foregroundColor(Color(nsColor: .labelColor))
                        .focused($isFocused)
                        .onChange(of: appState.searchQuery) { _ in
                            appState.resetSelectionForCurrentState()
                        }
                } else {
                    // Connection input field with autocomplete
                    TextField("user@host oder user@host:port", text: $appState.connectionString)
                        .textFieldStyle(.plain)
                        .font(.system(size: 22, weight: .light))
                        .foregroundColor(Color(nsColor: .labelColor))
                        .focused($isFocused)
                        .onChange(of: appState.connectionString) { newValue in
                            updateSuggestions(for: newValue)
                        }
                        .onSubmit {
                            if selectedSuggestionIndex >= 0 && selectedSuggestionIndex < suggestions.count {
                                // Select from suggestions
                                selectSuggestion(suggestions[selectedSuggestionIndex])
                            } else {
                                Task { await appState.connectToServer() }
                            }
                        }
                }
                
                Spacer()
                
                // Status indicator
                if appState.isLoading {
                    ProgressView()
                        .scaleEffect(0.8)
                        .frame(width: 20, height: 20)
                } else if appState.isConnected {
                    // Connected indicator and disconnect button
                    HStack(spacing: 8) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 8, height: 8)
                        
                        Button(action: {
                            appState.disconnect()
                        }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 18))
                                .foregroundColor(Color(nsColor: .tertiaryLabelColor))
                        }
                        .buttonStyle(.plain)
                        .help("Verbindung trennen")
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            
            // Autocomplete suggestions dropdown
            if showSuggestions && !suggestions.isEmpty && !appState.isConnected {
                Divider()
                    .opacity(0.3)
                
                VStack(spacing: 0) {
                    ForEach(Array(suggestions.enumerated()), id: \.element.id) { index, entry in
                        SuggestionRow(
                            entry: entry,
                            isSelected: index == selectedSuggestionIndex,
                            hasKeychainPassword: KeychainManager.shared.hasPassword(for: entry.connectionString)
                        )
                        .contentShape(Rectangle())
                        .onTapGesture {
                            selectSuggestion(entry)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .onAppear {
            // Auto-focus on appear
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                isFocused = true
            }
            // Load initial suggestions
            updateSuggestions(for: "")
        }
        .background(SuggestionKeyboardHandler(
            suggestions: suggestions,
            selectedIndex: $selectedSuggestionIndex,
            onSelect: { entry in selectSuggestion(entry) },
            isActive: showSuggestions && !suggestions.isEmpty && !appState.isConnected
        ))
    }
    
    private func updateSuggestions(for query: String) {
        suggestions = ConnectionHistoryManager.shared.searchConnections(query)
        showSuggestions = !suggestions.isEmpty
        selectedSuggestionIndex = -1
    }
    
    private func selectSuggestion(_ entry: ConnectionHistoryEntry) {
        appState.connectionString = entry.connectionString
        showSuggestions = false
        selectedSuggestionIndex = -1
        
        // Auto-connect
        Task { await appState.connectToServer() }
    }
}

// MARK: - Suggestion Row

struct SuggestionRow: View {
    let entry: ConnectionHistoryEntry
    let isSelected: Bool
    let hasKeychainPassword: Bool
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 14))
                .foregroundColor(Color(nsColor: .tertiaryLabelColor))
            
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.connectionString)
                    .font(.system(size: 14))
                    .foregroundColor(Color(nsColor: .labelColor))
                
                Text(entry.lastUsedFormatted)
                    .font(.system(size: 11))
                    .foregroundColor(Color(nsColor: .tertiaryLabelColor))
            }
            
            Spacer()
            
            // Keychain indicator
            if hasKeychainPassword {
                Image(systemName: "key.fill")
                    .font(.system(size: 11))
                    .foregroundColor(Color(nsColor: .tertiaryLabelColor))
                    .help("Passwort in Schlüsselbund gespeichert")
            }
            
            // Usage count badge
            if entry.useCount > 1 {
                Text("\(entry.useCount)×")
                    .font(.system(size: 10))
                    .foregroundColor(Color(nsColor: .tertiaryLabelColor))
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .background(isSelected ? Color.accentColor.opacity(0.2) : Color.clear)
    }
}

// MARK: - Keyboard Handler for Suggestions

struct SuggestionKeyboardHandler: NSViewRepresentable {
    let suggestions: [ConnectionHistoryEntry]
    @Binding var selectedIndex: Int
    let onSelect: (ConnectionHistoryEntry) -> Void
    let isActive: Bool
    
    func makeNSView(context: Context) -> SuggestionKeyView {
        let view = SuggestionKeyView()
        view.handler = self
        return view
    }
    
    func updateNSView(_ nsView: SuggestionKeyView, context: Context) {
        nsView.handler = self
    }
}

class SuggestionKeyView: NSView {
    var handler: SuggestionKeyboardHandler?
    
    override var acceptsFirstResponder: Bool { false }
    
    override func keyDown(with event: NSEvent) {
        guard let handler = handler, handler.isActive else {
            super.keyDown(with: event)
            return
        }
        
        switch event.keyCode {
        case 125: // Down arrow
            let newIndex = min(handler.selectedIndex + 1, handler.suggestions.count - 1)
            handler.selectedIndex = newIndex
        case 126: // Up arrow
            let newIndex = max(handler.selectedIndex - 1, -1)
            handler.selectedIndex = newIndex
        case 36: // Return
            if handler.selectedIndex >= 0 && handler.selectedIndex < handler.suggestions.count {
                handler.onSelect(handler.suggestions[handler.selectedIndex])
            }
        default:
            super.keyDown(with: event)
        }
    }
}

#Preview {
    ConnectionBar(appState: AppState())
        .frame(width: 680)
}
