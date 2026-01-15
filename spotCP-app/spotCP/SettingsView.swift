import SwiftUI
import Carbon

// MARK: - Settings Manager

class SettingsManager: ObservableObject {
    static let shared = SettingsManager()
    
    private let defaults = UserDefaults.standard
    
    // Keys
    private let appearanceModeKey = "appearanceMode"
    private let defaultDownloadPathKey = "defaultDownloadPath"
    private let showHiddenFilesByDefaultKey = "showHiddenFilesByDefault"
    private let globalHotkeyEnabledKey = "globalHotkeyEnabled"
    private let hotkeyKeyCodeKey = "hotkeyKeyCode"
    private let hotkeyModifiersKey = "hotkeyModifiers"
    
    @Published var appearanceMode: AppearanceMode {
        didSet {
            defaults.set(appearanceMode.rawValue, forKey: appearanceModeKey)
            applyAppearance()
        }
    }
    
    @Published var defaultDownloadPath: URL {
        didSet {
            defaults.set(defaultDownloadPath.path, forKey: defaultDownloadPathKey)
        }
    }
    
    @Published var showHiddenFilesByDefault: Bool {
        didSet {
            defaults.set(showHiddenFilesByDefault, forKey: showHiddenFilesByDefaultKey)
        }
    }
    
    @Published var globalHotkeyEnabled: Bool {
        didSet {
            defaults.set(globalHotkeyEnabled, forKey: globalHotkeyEnabledKey)
            NotificationCenter.default.post(name: .hotkeySettingsChanged, object: nil)
        }
    }
    
    @Published var hotkeyConfig: HotkeyConfig {
        didSet {
            defaults.set(hotkeyConfig.keyCode, forKey: hotkeyKeyCodeKey)
            defaults.set(hotkeyConfig.modifiers, forKey: hotkeyModifiersKey)
            NotificationCenter.default.post(name: .hotkeySettingsChanged, object: nil)
        }
    }
    
    private init() {
        // Load saved settings or use defaults
        let savedAppearance = defaults.string(forKey: appearanceModeKey) ?? AppearanceMode.system.rawValue
        self.appearanceMode = AppearanceMode(rawValue: savedAppearance) ?? .system
        
        if let savedPath = defaults.string(forKey: defaultDownloadPathKey) {
            self.defaultDownloadPath = URL(fileURLWithPath: savedPath)
        } else {
            self.defaultDownloadPath = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first!
        }
        
        self.showHiddenFilesByDefault = defaults.bool(forKey: showHiddenFilesByDefaultKey)
        self.globalHotkeyEnabled = defaults.object(forKey: globalHotkeyEnabledKey) as? Bool ?? true
        
        // Load hotkey config
        if defaults.object(forKey: hotkeyKeyCodeKey) != nil {
            let keyCode = UInt32(defaults.integer(forKey: hotkeyKeyCodeKey))
            let modifiers = UInt32(defaults.integer(forKey: hotkeyModifiersKey))
            self.hotkeyConfig = HotkeyConfig(keyCode: keyCode, modifiers: modifiers)
        } else {
            self.hotkeyConfig = .default
        }
        
        applyAppearance()
    }
    
    func applyAppearance() {
        switch appearanceMode {
        case .system:
            NSApp.appearance = nil
        case .light:
            NSApp.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }
}

// Notification for hotkey changes
extension Notification.Name {
    static let hotkeySettingsChanged = Notification.Name("hotkeySettingsChanged")
}

enum AppearanceMode: String, CaseIterable {
    case system = "system"
    case light = "light"
    case dark = "dark"
    
    var displayName: String {
        switch self {
        case .system: return "System"
        case .light: return "Hell"
        case .dark: return "Dunkel"
        }
    }
}

// MARK: - Settings Window

class SettingsWindowController: NSWindowController {
    static let shared = SettingsWindowController()
    
    private init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 450, height: 280),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Einstellungen"
        window.center()
        window.isReleasedWhenClosed = false
        
        let hostingView = NSHostingView(rootView: SettingsView())
        window.contentView = hostingView
        
        super.init(window: window)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    func showSettings() {
        window?.center()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

// MARK: - Settings View

struct SettingsView: View {
    @ObservedObject private var settings = SettingsManager.shared
    @State private var hasAccessibilityPermission = HotkeyManager.checkAccessibilityPermission()
    
    var body: some View {
        Form {
            // Appearance Section
            Section {
                Picker("Erscheinungsbild:", selection: $settings.appearanceMode) {
                    ForEach(AppearanceMode.allCases, id: \.self) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            } header: {
                Label("Darstellung", systemImage: "paintbrush")
                    .font(.headline)
            }
            
            Divider()
                .padding(.vertical, 8)
            
            // Downloads Section
            Section {
                HStack {
                    Text("Standard Download-Ordner:")
                    Spacer()
                    Text(settings.defaultDownloadPath.lastPathComponent)
                        .foregroundColor(.secondary)
                    Button("Ändern…") {
                        selectDownloadFolder()
                    }
                }
            } header: {
                Label("Downloads", systemImage: "arrow.down.circle")
                    .font(.headline)
            }
            
            Divider()
                .padding(.vertical, 8)
            
            // File Browser Section
            Section {
                Toggle("Versteckte Dateien standardmäßig anzeigen", isOn: $settings.showHiddenFilesByDefault)
            } header: {
                Label("Dateibrowser", systemImage: "folder")
                    .font(.headline)
            }
            
            Divider()
                .padding(.vertical, 8)
            
            // Keyboard Section
            Section {
                Toggle("Globaler Hotkey aktiv", isOn: $settings.globalHotkeyEnabled)
                
                if settings.globalHotkeyEnabled {
                    HotkeyRecorderView(config: $settings.hotkeyConfig)
                    
                    // Accessibility permission status
                    HStack {
                        if hasAccessibilityPermission {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                            Text("Bedienungshilfen-Berechtigung erteilt")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        } else {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.orange)
                            Text("Bedienungshilfen-Berechtigung fehlt")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                            Spacer()
                            Button("Berechtigung erteilen") {
                                HotkeyManager.showAccessibilityAlert()
                            }
                            .font(.system(size: 11))
                        }
                    }
                }
                
                Text("Drücke den Hotkey um das Overlay von überall zu öffnen.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            } header: {
                Label("Tastatur", systemImage: "keyboard")
                    .font(.headline)
            }
        }
        .formStyle(.grouped)
        .padding()
        .frame(width: 450)
        .onAppear {
            hasAccessibilityPermission = HotkeyManager.checkAccessibilityPermission()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            // Refresh permission status when app becomes active (user might have granted permission)
            hasAccessibilityPermission = HotkeyManager.checkAccessibilityPermission()
        }
    }
    
    private func selectDownloadFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Auswählen"
        panel.message = "Wähle den Standard Download-Ordner"
        panel.directoryURL = settings.defaultDownloadPath
        
        if panel.runModal() == .OK, let url = panel.url {
            settings.defaultDownloadPath = url
        }
    }
}

#Preview {
    SettingsView()
}
