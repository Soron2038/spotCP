import SwiftUI

// MARK: - Password Entry View

struct PasswordEntryView: View {
    @ObservedObject var appState: AppState
    @FocusState private var isPasswordFocused: Bool
    
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 16) {
                Image(systemName: "key.fill")
                    .font(.system(size: 18))
                    .foregroundColor(Color(nsColor: .tertiaryLabelColor))
                
                SecureField("Passwort für \(appState.connectionString)", text: $appState.password)
                    .textFieldStyle(.plain)
                    .font(.system(size: 16))
                    .focused($isPasswordFocused)
                    .onSubmit {
                        Task {
                            await appState.connectUsingPassword()
                        }
                    }
                
                if appState.isLoading {
                    ProgressView()
                        .scaleEffect(0.7)
                } else {
                    Button(action: {
                        appState.cancelPasswordEntry()
                    }) {
                        Text("Abbrechen")
                            .font(.system(size: 12))
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(Color(nsColor: .secondaryLabelColor))
                }
            }
            
            // Keychain save option
            HStack {
                Spacer()
                    .frame(width: 38) // Align with text field
                
                Toggle(isOn: $appState.savePasswordToKeychain) {
                    Text("Passwort im Schlüsselbund speichern")
                        .font(.system(size: 11))
                        .foregroundColor(Color(nsColor: .secondaryLabelColor))
                }
                .toggleStyle(.checkbox)
                .controlSize(.small)
                
                Spacer()
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                isPasswordFocused = true
            }
        }
    }
}
