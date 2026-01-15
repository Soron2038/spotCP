import SwiftUI

struct ConnectionBar: View {
    @ObservedObject var appState: AppState
    @FocusState private var isFocused: Bool
    
    var body: some View {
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
                // Connection input field
                TextField("user@host oder user@host:port", text: $appState.connectionString)
                    .textFieldStyle(.plain)
                    .font(.system(size: 22, weight: .light))
                    .foregroundColor(Color(nsColor: .labelColor))
                    .focused($isFocused)
                    .onSubmit {
                        Task { await appState.connectToServer() }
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
        .onAppear {
            // Auto-focus on appear
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                isFocused = true
            }
        }
    }
}

#Preview {
    ConnectionBar(appState: AppState())
        .frame(width: 680)
}
