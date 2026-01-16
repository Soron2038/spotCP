import SwiftUI

// MARK: - Shortcut Hints Footer

struct ShortcutHintsFooter: View {
    var body: some View {
        HStack(spacing: 16) {
            ShortcutHint(keys: "↵", action: "Öffnen")
            ShortcutHint(keys: "⌘D", action: "Download")
            ShortcutHint(keys: "⌘U", action: "Upload")
            ShortcutHint(keys: "⌘I", action: "Info")
            ShortcutHint(keys: "⌫", action: "Zurück")
            Spacer()
            ShortcutHint(keys: "⌘⇧.", action: "Versteckte")
        }
        .font(.system(size: 10))
        .foregroundColor(Color(nsColor: .tertiaryLabelColor))
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }
}

// MARK: - Individual Shortcut Hint

struct ShortcutHint: View {
    let keys: String
    let action: String
    
    var body: some View {
        HStack(spacing: 3) {
            Text(keys)
                .fontWeight(.medium)
            Text(action)
        }
    }
}

#Preview {
    ShortcutHintsFooter()
        .frame(width: 680)
        .background(Color(nsColor: .windowBackgroundColor))
}
