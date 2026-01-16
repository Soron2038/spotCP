import SwiftUI
import AppKit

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
