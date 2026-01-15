import SwiftUI
import AppKit

// Pure AppKit entry point - no SwiftUI App protocol
@main
struct AppMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        
        // Don't show in Dock
        app.setActivationPolicy(.accessory)
        
        app.run()
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    var overlayWindow: OverlayWindow?
    var statusItem: NSStatusItem?
    private var hotkeyObserver: Any?
    private var toggleMenuItem: NSMenuItem?
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenuBarIcon()
        setupGlobalHotkey()
        setupHotkeyObserver()
        setupApplicationMenu()
        setupOverlayWindow()
    }
    
    func setupMenuBarIcon() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: "arrow.up.arrow.down.circle", accessibilityDescription: "spotCP")
            button.action = #selector(toggleOverlay)
            button.target = self
        }
        
        // Create menu
        let menu = NSMenu()
        
        // Store reference to update hotkey display dynamically
        let config = SettingsManager.shared.hotkeyConfig
        toggleMenuItem = NSMenuItem(
            title: "Overlay ein-/ausblenden",
            action: #selector(toggleOverlay),
            keyEquivalent: config.keyEquivalent
        )
        toggleMenuItem?.keyEquivalentModifierMask = config.keyEquivalentModifierMask
        menu.addItem(toggleMenuItem!)
        
        menu.addItem(NSMenuItem.separator())
        
        let settingsItem = NSMenuItem(title: "Einstellungen…", action: #selector(openSettings), keyEquivalent: ",")
        menu.addItem(settingsItem)
        
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Beenden", action: #selector(quitApp), keyEquivalent: "q"))
        
        statusItem?.menu = menu
    }
    
    func setupGlobalHotkey() {
        updateHotkeyRegistration()
    }
    
    private func setupHotkeyObserver() {
        hotkeyObserver = NotificationCenter.default.addObserver(
            forName: .hotkeySettingsChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.updateHotkeyRegistration()
            self?.updateMenuHotkeyDisplay()
        }
    }
    
    private func updateHotkeyRegistration() {
        let settings = SettingsManager.shared
        
        if settings.globalHotkeyEnabled {
            let success = HotkeyManager.shared.register(config: settings.hotkeyConfig) { [weak self] in
                self?.toggleOverlay()
            }
            if !success {
                print("AppDelegate: Failed to register hotkey")
            }
        } else {
            HotkeyManager.shared.unregister()
        }
    }
    
    private func updateMenuHotkeyDisplay() {
        let settings = SettingsManager.shared
        if settings.globalHotkeyEnabled {
            toggleMenuItem?.keyEquivalent = settings.hotkeyConfig.keyEquivalent
            toggleMenuItem?.keyEquivalentModifierMask = settings.hotkeyConfig.keyEquivalentModifierMask
        } else {
            toggleMenuItem?.keyEquivalent = ""
            toggleMenuItem?.keyEquivalentModifierMask = []
        }
    }
    
    @objc func toggleOverlay() {
        overlayWindow?.toggle()
    }
    
    @objc func openSettings() {
        SettingsWindowController.shared.showSettings()
    }
    
    private func setupApplicationMenu() {
        // Create a minimal, hidden main menu so key equivalents like ⌘D work reliably
        let mainMenu = NSMenu()
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        
        let appMenu = NSMenu()
        appMenu.addItem(NSMenuItem(title: "Download…", action: #selector(downloadAction), keyEquivalent: "d"))
        appMenu.addItem(NSMenuItem(title: "Upload…", action: #selector(uploadAction), keyEquivalent: "u"))
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(NSMenuItem(title: "Einstellungen…", action: #selector(openSettings), keyEquivalent: ","))
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(NSMenuItem(title: "Beenden", action: #selector(quitApp), keyEquivalent: "q"))
        
        appMenuItem.submenu = appMenu
        NSApplication.shared.mainMenu = mainMenu
    }
    
    @objc func downloadAction() {
        overlayWindow?.promptAndDownloadSelected()
    }
    
    @objc func uploadAction() {
        overlayWindow?.promptAndUpload()
    }
    
    @objc func showOverlay() {
        overlayWindow?.centerOnScreen()
        overlayWindow?.show()
    }
    
    @objc func quitApp() {
        NSApplication.shared.terminate(nil)
    }
    
    func setupOverlayWindow() {
        overlayWindow = OverlayWindow()
        overlayWindow?.show()
    }
    
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }
}

// MARK: - Spotlight-Style Overlay Window

class OverlayWindow: NSPanel {
    private var hostingView: NSHostingView<OverlayContentView>?
    private var appState = AppState()
    
    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 680, height: 60),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        
        setupWindow()
        setupContent()
        setupKeyboardShortcuts()
        setupNotifications()
    }
    
    private func setupNotifications() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleDownloadNotification),
            name: .triggerDownload,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleConnectionError),
            name: .connectionError,
            object: nil
        )
    }
    
    @objc private func handleDownloadNotification() {
        promptAndDownloadSelected()
    }
    
    @objc private func handleConnectionError() {
        shake()
    }
    
    private func setupKeyboardShortcuts() {
        // Monitor keys
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self else { return event }
            
            // ESC - context-sensitive
            if event.keyCode == 53 {
                // First, close info popover if open
                if self.appState.showInfoPopover {
                    Task { @MainActor in
                        self.appState.showInfoPopover = false
                    }
                    return nil
                }
                
                if self.appState.isConnected {
                    if self.appState.currentPath == "/" {
                        self.confirmAndDisconnect()
                    } else {
                        Task { @MainActor in await self.appState.navigateUp() }
                    }
                } else {
                    // Only hide when not connected (in connection UI)
                    self.hide()
                }
                return nil
            }
            
            // ⌘Q - quit app
            if event.modifierFlags.contains(.command) && event.charactersIgnoringModifiers == "q" {
                NSApplication.shared.terminate(nil)
                return nil
            }
            
            // When connected, handle navigation keys
            if self.appState.isConnected {
                switch event.keyCode {
                case 126: // Up
                    Task { @MainActor in self.appState.moveSelectionUp() }
                    return nil
                case 125: // Down
                    Task { @MainActor in self.appState.moveSelectionDown() }
                    return nil
                case 36: // Return -> open or preview
                    Task { @MainActor in await self.appState.openOrPreview(at: self.appState.selectedIndex) }
                    return nil
                case 49: // Space -> open or preview
                    Task { @MainActor in await self.appState.openOrPreview(at: self.appState.selectedIndex) }
                    return nil
                case 2: // D key (without command) - ignore
                    break
                // case 51 handled by focused control (e.g., search field). ESC navigates up.
                default:
                    // ⌘↑
                    if event.modifierFlags.contains(.command) && event.keyCode == 126 {
                        Task { @MainActor in await self.appState.navigateUp() }
                        return nil
                    }
                    // ⌘D - download to chosen folder
                    if event.modifierFlags.contains(.command), let chars = event.charactersIgnoringModifiers?.lowercased(), chars == "d" {
                        self.promptAndDownloadSelected()
                        return nil
                    }
                    // ⌘U - upload
                    if event.modifierFlags.contains(.command), let chars = event.charactersIgnoringModifiers?.lowercased(), chars == "u" {
                        self.promptAndUpload()
                        return nil
                    }
                    // ⌘I - file info popover
                    if event.modifierFlags.contains(.command), let chars = event.charactersIgnoringModifiers?.lowercased(), chars == "i" {
                        Task { @MainActor in
                            self.appState.toggleInfoPopover()
                        }
                        return nil
                    }
                    // ⌘⇧. - toggle hidden files
                    if event.modifierFlags.contains([.command, .shift]) && event.keyCode == 47 {
                        Task { @MainActor in
                            self.appState.toggleHiddenFiles()
                        }
                        return nil
                    }
                }
            }
            
            return event
        }
    }
    
    @objc func promptAndDownloadSelected() {
        guard appState.isConnected, appState.selectedIndex >= 0 else {
            NSSound.beep()
            return
        }
        let panel = NSOpenPanel()
        panel.message = "Zielordner für Download wählen"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = "Wählen"
        
        if panel.runModal() == .OK, let url = panel.url {
            self.appState.downloadSelected(toDirectory: url)
        }
    }
    
    @objc func promptAndUpload() {
        guard appState.isConnected else { NSSound.beep(); return }
        let panel = NSOpenPanel()
        panel.message = "Dateien/Ordner für Upload wählen"
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = "Hochladen"
        if panel.runModal() == .OK {
            self.appState.upload(items: panel.urls)
        }
    }
    
    private func setupWindow() {
        // Floating level like Spotlight
        level = .floating
        
        // Transparent and borderless
        isOpaque = false
        backgroundColor = .clear
        
        // Allow key events
        isMovableByWindowBackground = false
        
        // Don't show in Dock or App Switcher
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        
        // Shadow for depth
        hasShadow = true
        
        // Accept mouse events
        acceptsMouseMovedEvents = true
        
        // Become key window
        becomesKeyOnlyIfNeeded = false
    }
    
    private func setupContent() {
        let contentView = OverlayContentView(appState: appState, window: self)
        hostingView = NSHostingView(rootView: contentView)
        hostingView?.translatesAutoresizingMaskIntoConstraints = false
        
        // Make hosting view transparent
        hostingView?.wantsLayer = true
        hostingView?.layer?.backgroundColor = .clear
        
        self.contentView = hostingView
        
        // Center on screen
        centerOnScreen()
    }
    
    func centerOnScreen() {
        guard let screen = NSScreen.main else { return }
        let screenFrame = screen.visibleFrame
        
        // Position in upper third of screen (like Spotlight)
        let windowFrame = frame
        let x = screenFrame.midX - windowFrame.width / 2
        let y = screenFrame.midY + screenFrame.height * 0.15
        
        setFrameOrigin(NSPoint(x: x, y: y))
    }
    
    func show() {
        alphaValue = 0
        
        // Start slightly scaled down
        if let contentView = contentView {
            contentView.wantsLayer = true
            contentView.layer?.anchorPoint = CGPoint(x: 0.5, y: 0.5)
            contentView.layer?.position = CGPoint(x: contentView.bounds.midX, y: contentView.bounds.midY)
            contentView.layer?.transform = CATransform3DMakeScale(0.95, 0.95, 1.0)
        }
        
        makeKeyAndOrderFront(nil)
        NSApplication.shared.activate(ignoringOtherApps: true)
        
        // Animate in: Fade + Scale (0.95 → 1.0), 150ms, easeOut
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            context.allowsImplicitAnimation = true
            self.animator().alphaValue = 1
            self.contentView?.layer?.transform = CATransform3DIdentity
        }
    }
    
    func hide() {
        // Animate out: Fade + Scale (1.0 → 0.95), 120ms, easeIn
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.12
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            context.allowsImplicitAnimation = true
            self.animator().alphaValue = 0
            self.contentView?.layer?.transform = CATransform3DMakeScale(0.95, 0.95, 1.0)
        }, completionHandler: {
            self.orderOut(nil)
            // Reset transform for next show
            self.contentView?.layer?.transform = CATransform3DIdentity
        })
    }
    
    func toggle() {
        if isVisible {
            hide()
        } else {
            centerOnScreen()
            show()
        }
    }
    
    func updateHeight(_ height: CGFloat) {
        let newFrame = NSRect(
            x: frame.origin.x,
            y: frame.origin.y - (height - frame.height),
            width: frame.width,
            height: height
        )
        setFrame(newFrame, display: true, animate: true)
    }
    
    /// Shake animation for errors - 3x horizontal shake, 300ms total
    func shake() {
        let originalX = frame.origin.x
        let shakeDistance: CGFloat = 10
        let shakeDuration: TimeInterval = 0.05 // 50ms per movement, 6 movements = 300ms
        
        // Sequence: right, left, right, left, right, center
        let sequence: [CGFloat] = [shakeDistance, -shakeDistance, shakeDistance, -shakeDistance, shakeDistance, 0]
        
        var delay: TimeInterval = 0
        for offset in sequence {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self = self else { return }
                NSAnimationContext.runAnimationGroup { context in
                    context.duration = shakeDuration
                    context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                    self.animator().setFrameOrigin(NSPoint(x: originalX + offset, y: self.frame.origin.y))
                }
            }
            delay += shakeDuration
        }
    }
    
    private func confirmAndDisconnect() {
        let alert = NSAlert()
        alert.messageText = "Verbindung trennen?"
        alert.informativeText = "Du bist im Wurzelverzeichnis. ESC trennt die Verbindung. Möchtest du wirklich trennen?"
        alert.addButton(withTitle: "Trennen")
        alert.addButton(withTitle: "Abbrechen")
        
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            Task { @MainActor in
                self.appState.disconnect()
                self.updateHeight(60)
            }
        }
    }
    
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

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
            
            // Password Entry (shown when key auth fails)
            if appState.needsPassword {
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
        } else if appState.needsPassword {
            newHeight = 140 // Extra space for keychain checkbox
        }
        
        window?.updateHeight(newHeight)
    }
}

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

// MARK: - Visual Effect (HUD Material with Vibrancy)

struct VisualEffectBackground: NSViewRepresentable {
    let cornerRadius: CGFloat
    
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        view.isEmphasized = true
        
        // Apply corner radius directly to the visual effect view
        view.wantsLayer = true
        view.layer?.cornerRadius = cornerRadius
        view.layer?.cornerCurve = .continuous
        view.layer?.masksToBounds = true
        
        return view
    }
    
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.layer?.cornerRadius = cornerRadius
    }
}
