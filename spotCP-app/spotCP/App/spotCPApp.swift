import SwiftUI
import AppKit

// MARK: - App Entry Point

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

// MARK: - App Delegate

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
    
    // MARK: - Menu Bar
    
    func setupMenuBarIcon() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: "arrow.up.arrow.down.circle", accessibilityDescription: "spotCP")
            button.action = #selector(toggleOverlay)
            button.target = self
        }
        
        let menu = NSMenu()
        
        let config = SettingsManager.shared.hotkeyConfig
        toggleMenuItem = NSMenuItem(
            title: "Overlay ein-/ausblenden",
            action: #selector(toggleOverlay),
            keyEquivalent: config.keyEquivalent
        )
        toggleMenuItem?.keyEquivalentModifierMask = config.keyEquivalentModifierMask
        menu.addItem(toggleMenuItem!)
        
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Einstellungen…", action: #selector(openSettings), keyEquivalent: ","))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Beenden", action: #selector(quitApp), keyEquivalent: "q"))
        
        statusItem?.menu = menu
    }
    
    private func setupApplicationMenu() {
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
    
    // MARK: - Hotkey
    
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
    
    // MARK: - Actions
    
    @objc func toggleOverlay() {
        overlayWindow?.toggle()
    }
    
    @objc func openSettings() {
        SettingsWindowController.shared.showSettings()
    }
    
    @objc func downloadAction() {
        overlayWindow?.promptAndDownloadSelected()
    }
    
    @objc func uploadAction() {
        overlayWindow?.promptAndUpload()
    }
    
    @objc func quitApp() {
        NSApplication.shared.terminate(nil)
    }
    
    // MARK: - Window Setup
    
    func setupOverlayWindow() {
        overlayWindow = OverlayWindow()
        overlayWindow?.show()
    }
    
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }
}
