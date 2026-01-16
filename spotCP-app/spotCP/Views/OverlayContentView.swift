import SwiftUI

// MARK: - Overlay Content with Vibrancy

struct OverlayContentView: View {
    @ObservedObject var appState: AppState
    weak var window: OverlayWindow?
    
    init(appState: AppState, window: OverlayWindow?) {
        self.appState = appState
        self.window = window
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Connection Bar
            ConnectionBar(appState: appState)
            
            // Key Passphrase Entry (shown when encrypted key detected)
            if appState.needsKeyPassphrase {
                Divider()
                    .opacity(0.3)
                
                PassphraseEntryView(
                    passphrase: $appState.keyPassphrase,
                    saveToKeychain: $appState.savePassphraseToKeychain,
                    keyPath: appState.encryptedKeyPath,
                    onSubmit: {
                        Task {
                            await appState.connectWithKeyPassphrase()
                        }
                    },
                    onCancel: {
                        appState.cancelPassphraseEntry()
                    }
                )
            }
            
            // Password Entry (shown when key auth fails)
            if appState.needsPassword && !appState.needsKeyPassphrase {
                Divider()
                    .opacity(0.3)
                
                PasswordEntryView(appState: appState)
            }
            
            // File Browser (only shown when connected)
            if appState.isConnected {
                Divider()
                    .opacity(0.3)
                
                FileBrowser(appState: appState)
                
                // Active transfers progress
                if appState.hasActiveTransfers {
                    Divider()
                        .opacity(0.3)
                    
                    TransferListView(transfers: appState.activeTransfers)
                }
            }
            
            // Error message
            if let error = appState.errorMessage {
                Divider()
                    .opacity(0.3)
                
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                    Text(error)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    Spacer()
                    Button("Schließen") {
                        appState.errorMessage = nil
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
        }
        .frame(width: 680)
        .background(VisualEffectBackground(cornerRadius: 12))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.15), lineWidth: 0.5)
        )
        .onChange(of: appState.isConnected) { _ in
            updateWindowHeight()
        }
        .onChange(of: appState.needsPassword) { _ in
            updateWindowHeight()
        }
        .onChange(of: appState.needsKeyPassphrase) { _ in
            updateWindowHeight()
        }
        .onChange(of: appState.activeTransfers.count) { _ in
            updateWindowHeight()
        }
    }
    
    private func updateWindowHeight() {
        var newHeight: CGFloat = 60
        
        if appState.isConnected {
            newHeight = 400
            // Add space for active transfers
            let activeCount = appState.activeTransfers.filter { !$0.isComplete }.count
            if activeCount > 0 {
                newHeight += CGFloat(activeCount) * 60
            }
        } else if appState.needsKeyPassphrase {
            newHeight = 180 // Passphrase entry dialog
        } else if appState.needsPassword {
            newHeight = 140 // Extra space for keychain checkbox
        }
        
        window?.updateHeight(newHeight)
    }
}
