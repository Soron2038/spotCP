import SwiftUI

/// View for entering SSH key passphrase
struct PassphraseEntryView: View {
    @Binding var passphrase: String
    @Binding var saveToKeychain: Bool
    let keyPath: String
    let onSubmit: () -> Void
    let onCancel: () -> Void
    
    @FocusState private var isPassphraseFocused: Bool
    
    var body: some View {
        VStack(spacing: 16) {
            // Header
            HStack(spacing: 8) {
                Image(systemName: "key.fill")
                    .font(.system(size: 24))
                    .foregroundColor(.orange)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Passphrase erforderlich")
                        .font(.system(size: 14, weight: .semibold))
                    Text(keyFileName)
                        .font(.system(size: 11))
                        .foregroundColor(Color(nsColor: .secondaryLabelColor))
                }
                
                Spacer()
            }
            
            // Passphrase field
            SecureField("Passphrase eingeben", text: $passphrase)
                .textFieldStyle(.roundedBorder)
                .focused($isPassphraseFocused)
                .onSubmit {
                    if !passphrase.isEmpty {
                        onSubmit()
                    }
                }
            
            // Save to keychain option
            HStack {
                Toggle(isOn: $saveToKeychain) {
                    Text("Im Schlüsselbund speichern")
                        .font(.system(size: 12))
                }
                .toggleStyle(.checkbox)
                
                Spacer()
            }
            
            // Buttons
            HStack(spacing: 12) {
                Button("Abbrechen") {
                    onCancel()
                }
                .keyboardShortcut(.cancelAction)
                
                Spacer()
                
                Button("Entsperren") {
                    onSubmit()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(passphrase.isEmpty)
            }
        }
        .padding(16)
        .frame(width: 340)
        .onAppear {
            isPassphraseFocused = true
        }
    }
    
    private var keyFileName: String {
        (keyPath as NSString).lastPathComponent
    }
}

#Preview {
    PassphraseEntryView(
        passphrase: .constant(""),
        saveToKeychain: .constant(false),
        keyPath: "/Users/test/.ssh/id_ed25519",
        onSubmit: {},
        onCancel: {}
    )
    .background(Color(nsColor: .windowBackgroundColor))
}
