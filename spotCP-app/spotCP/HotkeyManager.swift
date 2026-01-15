import Carbon
import AppKit
import SwiftUI

// MARK: - Hotkey Configuration

struct HotkeyConfig: Equatable {
    var keyCode: UInt32
    var modifiers: UInt32
    
    // Default: ⌘⇧S
    static let `default` = HotkeyConfig(
        keyCode: UInt32(kVK_ANSI_S),
        modifiers: UInt32(cmdKey | shiftKey)
    )
    
    var displayString: String {
        var parts: [String] = []
        
        // Modifiers in macOS standard order
        if modifiers & UInt32(controlKey) != 0 { parts.append("⌃") }
        if modifiers & UInt32(optionKey) != 0 { parts.append("⌥") }
        if modifiers & UInt32(shiftKey) != 0 { parts.append("⇧") }
        if modifiers & UInt32(cmdKey) != 0 { parts.append("⌘") }
        
        // Key name
        if let keyName = keyCodeToString(keyCode) {
            parts.append(keyName)
        }
        
        return parts.joined()
    }
    
    private func keyCodeToString(_ keyCode: UInt32) -> String? {
        let keyMap: [UInt32: String] = [
            UInt32(kVK_ANSI_A): "A", UInt32(kVK_ANSI_B): "B", UInt32(kVK_ANSI_C): "C",
            UInt32(kVK_ANSI_D): "D", UInt32(kVK_ANSI_E): "E", UInt32(kVK_ANSI_F): "F",
            UInt32(kVK_ANSI_G): "G", UInt32(kVK_ANSI_H): "H", UInt32(kVK_ANSI_I): "I",
            UInt32(kVK_ANSI_J): "J", UInt32(kVK_ANSI_K): "K", UInt32(kVK_ANSI_L): "L",
            UInt32(kVK_ANSI_M): "M", UInt32(kVK_ANSI_N): "N", UInt32(kVK_ANSI_O): "O",
            UInt32(kVK_ANSI_P): "P", UInt32(kVK_ANSI_Q): "Q", UInt32(kVK_ANSI_R): "R",
            UInt32(kVK_ANSI_S): "S", UInt32(kVK_ANSI_T): "T", UInt32(kVK_ANSI_U): "U",
            UInt32(kVK_ANSI_V): "V", UInt32(kVK_ANSI_W): "W", UInt32(kVK_ANSI_X): "X",
            UInt32(kVK_ANSI_Y): "Y", UInt32(kVK_ANSI_Z): "Z",
            UInt32(kVK_ANSI_0): "0", UInt32(kVK_ANSI_1): "1", UInt32(kVK_ANSI_2): "2",
            UInt32(kVK_ANSI_3): "3", UInt32(kVK_ANSI_4): "4", UInt32(kVK_ANSI_5): "5",
            UInt32(kVK_ANSI_6): "6", UInt32(kVK_ANSI_7): "7", UInt32(kVK_ANSI_8): "8",
            UInt32(kVK_ANSI_9): "9",
            UInt32(kVK_Space): "␣",
            UInt32(kVK_Return): "↩",
            UInt32(kVK_Tab): "⇥",
            UInt32(kVK_Delete): "⌫",
            UInt32(kVK_Escape): "⎋",
            UInt32(kVK_F1): "F1", UInt32(kVK_F2): "F2", UInt32(kVK_F3): "F3",
            UInt32(kVK_F4): "F4", UInt32(kVK_F5): "F5", UInt32(kVK_F6): "F6",
            UInt32(kVK_F7): "F7", UInt32(kVK_F8): "F8", UInt32(kVK_F9): "F9",
            UInt32(kVK_F10): "F10", UInt32(kVK_F11): "F11", UInt32(kVK_F12): "F12",
        ]
        return keyMap[keyCode]
    }
    
    // Convert from NSEvent modifiers to Carbon modifiers
    static func carbonModifiers(from nsModifiers: NSEvent.ModifierFlags) -> UInt32 {
        var carbonMods: UInt32 = 0
        if nsModifiers.contains(.command) { carbonMods |= UInt32(cmdKey) }
        if nsModifiers.contains(.shift) { carbonMods |= UInt32(shiftKey) }
        if nsModifiers.contains(.option) { carbonMods |= UInt32(optionKey) }
        if nsModifiers.contains(.control) { carbonMods |= UInt32(controlKey) }
        return carbonMods
    }
    
    // MARK: - NSMenuItem compatibility
    
    /// Returns the key equivalent string for NSMenuItem (lowercase character)
    var keyEquivalent: String {
        let keyMap: [UInt32: String] = [
            UInt32(kVK_ANSI_A): "a", UInt32(kVK_ANSI_B): "b", UInt32(kVK_ANSI_C): "c",
            UInt32(kVK_ANSI_D): "d", UInt32(kVK_ANSI_E): "e", UInt32(kVK_ANSI_F): "f",
            UInt32(kVK_ANSI_G): "g", UInt32(kVK_ANSI_H): "h", UInt32(kVK_ANSI_I): "i",
            UInt32(kVK_ANSI_J): "j", UInt32(kVK_ANSI_K): "k", UInt32(kVK_ANSI_L): "l",
            UInt32(kVK_ANSI_M): "m", UInt32(kVK_ANSI_N): "n", UInt32(kVK_ANSI_O): "o",
            UInt32(kVK_ANSI_P): "p", UInt32(kVK_ANSI_Q): "q", UInt32(kVK_ANSI_R): "r",
            UInt32(kVK_ANSI_S): "s", UInt32(kVK_ANSI_T): "t", UInt32(kVK_ANSI_U): "u",
            UInt32(kVK_ANSI_V): "v", UInt32(kVK_ANSI_W): "w", UInt32(kVK_ANSI_X): "x",
            UInt32(kVK_ANSI_Y): "y", UInt32(kVK_ANSI_Z): "z",
            UInt32(kVK_ANSI_0): "0", UInt32(kVK_ANSI_1): "1", UInt32(kVK_ANSI_2): "2",
            UInt32(kVK_ANSI_3): "3", UInt32(kVK_ANSI_4): "4", UInt32(kVK_ANSI_5): "5",
            UInt32(kVK_ANSI_6): "6", UInt32(kVK_ANSI_7): "7", UInt32(kVK_ANSI_8): "8",
            UInt32(kVK_ANSI_9): "9",
        ]
        return keyMap[keyCode] ?? ""
    }
    
    /// Returns the modifier mask for NSMenuItem
    var keyEquivalentModifierMask: NSEvent.ModifierFlags {
        var mask: NSEvent.ModifierFlags = []
        if modifiers & UInt32(cmdKey) != 0 { mask.insert(.command) }
        if modifiers & UInt32(shiftKey) != 0 { mask.insert(.shift) }
        if modifiers & UInt32(optionKey) != 0 { mask.insert(.option) }
        if modifiers & UInt32(controlKey) != 0 { mask.insert(.control) }
        return mask
    }
}

// MARK: - Hotkey Manager
// Uses NSEvent global monitor with Accessibility permission for true global hotkeys

class HotkeyManager {
    static let shared = HotkeyManager()
    
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var currentConfig: HotkeyConfig?
    private var callback: (() -> Void)?
    private var registrationSucceeded = false
    
    private init() {}
    
    deinit {
        unregister()
    }
    
    // MARK: - Accessibility Permission
    
    static func checkAccessibilityPermission() -> Bool {
        // Check if we have accessibility permission
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: false] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }
    
    static func requestAccessibilityPermission() {
        // This will show the system prompt to grant accessibility access
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }
    
    static func showAccessibilityAlert() {
        let alert = NSAlert()
        alert.messageText = "Bedienungshilfen-Berechtigung erforderlich"
        alert.informativeText = "Damit der globale Hotkey funktioniert, muss spotCP Zugriff auf die Bedienungshilfen erhalten.\n\nKlicke auf \"Systemeinstellungen öffnen\" und aktiviere spotCP in der Liste."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Systemeinstellungen öffnen")
        alert.addButton(withTitle: "Später")
        
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            // Open System Settings > Privacy & Security > Accessibility
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                NSWorkspace.shared.open(url)
            }
        }
    }
    
    // MARK: - Public API
    
    func register(config: HotkeyConfig, callback: @escaping () -> Void) -> Bool {
        // First unregister any existing hotkey
        unregister()
        
        self.callback = callback
        self.currentConfig = config
        
        // Check accessibility permission
        if !HotkeyManager.checkAccessibilityPermission() {
            print("HotkeyManager: No accessibility permission")
            // Show alert on first launch or when explicitly registering
            DispatchQueue.main.async {
                HotkeyManager.showAccessibilityAlert()
            }
        }
        
        // Test if the hotkey is available using Carbon (just to detect conflicts)
        let conflictDetected = testForConflict(config: config)
        
        if conflictDetected {
            print("HotkeyManager: Conflict detected for \(config.displayString)")
            registrationSucceeded = false
            showConflictAlert(config: config)
        } else {
            registrationSucceeded = true
        }
        
        // Use NSEvent monitor - requires Accessibility permission for global events
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.handleKeyEvent(event)
        }
        
        // Also add local monitor for when our app is active
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if self?.handleKeyEvent(event) == true {
                return nil // Consume the event
            }
            return event
        }
        
        print("HotkeyManager: Registered hotkey \(config.displayString) (conflict: \(!registrationSucceeded))")
        return registrationSucceeded
    }
    
    func unregister() {
        if let monitor = globalMonitor {
            NSEvent.removeMonitor(monitor)
            globalMonitor = nil
        }
        if let monitor = localMonitor {
            NSEvent.removeMonitor(monitor)
            localMonitor = nil
        }
        currentConfig = nil
        callback = nil
        registrationSucceeded = false
    }
    
    func isRegistered() -> Bool {
        return globalMonitor != nil && registrationSucceeded
    }
    
    // MARK: - Private
    
    @discardableResult
    private func handleKeyEvent(_ event: NSEvent) -> Bool {
        guard let config = currentConfig else { return false }
        
        // Check if this event matches our hotkey
        let eventKeyCode = UInt32(event.keyCode)
        let eventModifiers = HotkeyConfig.carbonModifiers(from: event.modifierFlags)
        
        // Compare (mask out caps lock etc)
        let relevantMods = eventModifiers & UInt32(cmdKey | shiftKey | optionKey | controlKey)
        let configMods = config.modifiers & UInt32(cmdKey | shiftKey | optionKey | controlKey)
        
        if eventKeyCode == config.keyCode && relevantMods == configMods {
            callback?()
            return true
        }
        return false
    }
    
    private func testForConflict(config: HotkeyConfig) -> Bool {
        // Try to register with Carbon to see if there's a conflict
        var hotkeyRef: EventHotKeyRef?
        let hotkeyID = EventHotKeyID(signature: OSType(0x73704350), id: 1)
        var hotkeyIDCopy = hotkeyID
        
        let status = RegisterEventHotKey(
            config.keyCode,
            config.modifiers,
            hotkeyIDCopy,
            GetApplicationEventTarget(),
            0,
            &hotkeyRef
        )
        
        if status == noErr, let ref = hotkeyRef {
            // Successfully registered - no conflict. Unregister immediately.
            UnregisterEventHotKey(ref)
            return false
        }
        
        // Registration failed - likely a conflict
        return true
    }
    
    private func showConflictAlert(config: HotkeyConfig) {
        DispatchQueue.main.async {
            let alert = NSAlert()
            alert.messageText = "Hotkey-Konflikt"
            alert.informativeText = "Der Hotkey \(config.displayString) wird möglicherweise bereits von einer anderen App verwendet. Der Hotkey funktioniert eventuell nicht zuverlässig."
            alert.alertStyle = .warning
            alert.addButton(withTitle: "OK")
            alert.runModal()
        }
    }
}

// MARK: - Hotkey Recorder View

struct HotkeyRecorderView: View {
    @Binding var config: HotkeyConfig
    @State private var isRecording = false
    @State private var recordedConfig: HotkeyConfig?
    
    var body: some View {
        HStack {
            Text("Globaler Hotkey:")
            
            Spacer()
            
            Button(action: {
                isRecording.toggle()
            }) {
                if isRecording {
                    Text("Taste drücken…")
                        .foregroundColor(.accentColor)
                        .frame(minWidth: 100)
                } else {
                    Text(config.displayString)
                        .frame(minWidth: 100)
                }
            }
            .buttonStyle(.bordered)
            .background(
                HotkeyRecorderHelper(
                    isRecording: $isRecording,
                    onKeyPress: { keyCode, modifiers in
                        // Validate: must have at least ⌘ or ⌃
                        let hasCommandOrControl = (modifiers & UInt32(cmdKey) != 0) || (modifiers & UInt32(controlKey) != 0)
                        guard hasCommandOrControl else {
                            NSSound.beep()
                            return
                        }
                        
                        config = HotkeyConfig(keyCode: keyCode, modifiers: modifiers)
                        isRecording = false
                    }
                )
            )
            
            Button(action: {
                config = .default
            }) {
                Image(systemName: "arrow.counterclockwise")
            }
            .buttonStyle(.borderless)
            .help("Auf Standard zurücksetzen (⌘⇧S)")
        }
    }
}

// Helper to capture key events when recording
struct HotkeyRecorderHelper: NSViewRepresentable {
    @Binding var isRecording: Bool
    var onKeyPress: (UInt32, UInt32) -> Void
    
    func makeNSView(context: Context) -> NSView {
        let view = RecorderView()
        view.onKeyPress = onKeyPress
        return view
    }
    
    func updateNSView(_ nsView: NSView, context: Context) {
        if let recorderView = nsView as? RecorderView {
            recorderView.isRecording = isRecording
            recorderView.onKeyPress = onKeyPress
            if isRecording {
                recorderView.window?.makeFirstResponder(recorderView)
            }
        }
    }
    
    class RecorderView: NSView {
        var isRecording = false
        var onKeyPress: ((UInt32, UInt32) -> Void)?
        
        override var acceptsFirstResponder: Bool { isRecording }
        
        override func keyDown(with event: NSEvent) {
            guard isRecording else {
                super.keyDown(with: event)
                return
            }
            
            // Ignore modifier-only presses
            let modifierOnlyKeys: Set<UInt16> = [54, 55, 56, 57, 58, 59, 60, 61, 62, 63]
            guard !modifierOnlyKeys.contains(event.keyCode) else { return }
            
            // Escape cancels recording
            if event.keyCode == 53 {
                isRecording = false
                return
            }
            
            let carbonMods = HotkeyConfig.carbonModifiers(from: event.modifierFlags)
            onKeyPress?(UInt32(event.keyCode), carbonMods)
        }
    }
}
