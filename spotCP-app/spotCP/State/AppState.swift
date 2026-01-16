import SwiftUI
import Combine

@MainActor
class AppState: ObservableObject {
    @Published var connectionString: String = ""
    @Published var isConnected: Bool = false
    @Published var currentPath: String = "/"
    @Published var entries: [RemoteEntry] = []
    @Published var errorMessage: String?
    @Published var isLoading: Bool = false
    @Published var selectedIndex: Int = 0
    
    // Search within current directory when connected
    @Published var searchQuery: String = ""
    
    // Password authentication
    @Published var needsPassword: Bool = false
    @Published var password: String = ""
    @Published var savePasswordToKeychain: Bool = false
    
    // Key passphrase authentication
    @Published var needsKeyPassphrase: Bool = false
    @Published var keyPassphrase: String = ""
    @Published var encryptedKeyPath: String = ""
    @Published var savePassphraseToKeychain: Bool = false
    
    // Active transfers
    @Published var activeTransfers: [TransferState] = []
    
    // File Info Popover
    @Published var showInfoPopover: Bool = false
    
    // Hidden files toggle
    @Published var showHiddenFiles: Bool = false
    
    // Session is internal so drag operations can access it from background threads
    // This is safe because SftpSession is thread-safe
    private(set) var sftpSession: SftpSession?
    
    init() {
        // Load settings defaults
        showHiddenFiles = SettingsManager.shared.showHiddenFilesByDefault
    }
    
    // MARK: - Connection Management
    
    func connectToServer() async {
        guard !connectionString.isEmpty else {
            errorMessage = "Bitte Verbindungsstring eingeben (user@host)"
            return
        }
        
        isLoading = true
        errorMessage = nil
        
        do {
            // Try SSH key authentication first
            sftpSession = try connect(connectionString: connectionString)
            isConnected = true
            needsPassword = false
            currentPath = "/"
            
            // Save to connection history
            ConnectionHistoryManager.shared.saveConnection(connectionString)
            
            // Load initial directory
            await loadDirectory(path: currentPath)
        } catch let error as SftpError {
            // Check if encrypted key needs passphrase
            if case .KeyPassphraseRequired(let keyPath) = error {
                // Check if we have a saved passphrase in Keychain
                let keychainKey = "passphrase:\(keyPath)"
                if let savedPassphrase = KeychainManager.shared.getPassword(for: keychainKey) {
                    keyPassphrase = savedPassphrase
                    encryptedKeyPath = keyPath
                    await connectWithKeyPassphrase()
                    return
                }
                encryptedKeyPath = keyPath
                needsKeyPassphrase = true
                errorMessage = nil
            }
            // Check if auth failed - need password
            else if case .AuthenticationFailed = error {
                // Check if we have a saved password in Keychain
                if let savedPassword = KeychainManager.shared.getPassword(for: connectionString) {
                    password = savedPassword
                    await connectUsingPassword()
                    return
                }
                needsPassword = true
                errorMessage = nil
            } else {
                handleError(error)
            }
            isConnected = false
        } catch {
            setError("Verbindungsfehler: \(error.localizedDescription)")
            isConnected = false
        }
        
        isLoading = false
    }
    
    func connectUsingPassword() async {
        guard !connectionString.isEmpty else {
            errorMessage = "Bitte Verbindungsstring eingeben"
            return
        }
        
        guard !password.isEmpty else {
            errorMessage = "Bitte Passwort eingeben"
            return
        }
        
        isLoading = true
        errorMessage = nil
        
        let passwordToSave = password // Keep for potential Keychain save
        
        do {
            // Use the global UniFFI function
            sftpSession = try connectWithPassword(connectionString: connectionString, password: password)
            isConnected = true
            needsPassword = false
            currentPath = "/"
            
            // Save to connection history
            ConnectionHistoryManager.shared.saveConnection(connectionString)
            
            // Save password to Keychain if requested
            if savePasswordToKeychain {
                _ = KeychainManager.shared.savePassword(passwordToSave, for: connectionString)
                savePasswordToKeychain = false
            }
            
            password = "" // Clear password from memory
            
            // Load initial directory
            await loadDirectory(path: currentPath)
        } catch let error as SftpError {
            handleError(error)
            isConnected = false
        } catch {
            setError("Verbindungsfehler: \(error.localizedDescription)")
            isConnected = false
        }
        
        isLoading = false
    }
    
    func cancelPasswordEntry() {
        needsPassword = false
        password = ""
        connectionString = ""
    }
    
    func connectWithKeyPassphrase() async {
        guard !connectionString.isEmpty else {
            errorMessage = "Bitte Verbindungsstring eingeben"
            return
        }
        
        guard !keyPassphrase.isEmpty else {
            errorMessage = "Bitte Passphrase eingeben"
            return
        }
        
        guard !encryptedKeyPath.isEmpty else {
            errorMessage = "Kein Schlüssel ausgewählt"
            return
        }
        
        isLoading = true
        errorMessage = nil
        
        let passphraseToSave = keyPassphrase
        let keyPath = encryptedKeyPath
        
        do {
            sftpSession = try spotCP.connectWithKeyPassphrase(
                connectionString: connectionString,
                keyPath: keyPath,
                passphrase: keyPassphrase
            )
            isConnected = true
            needsKeyPassphrase = false
            currentPath = "/"
            
            // Save to connection history
            ConnectionHistoryManager.shared.saveConnection(connectionString)
            
            // Save passphrase to Keychain if requested
            if savePassphraseToKeychain {
                let keychainKey = "passphrase:\(keyPath)"
                _ = KeychainManager.shared.savePassword(passphraseToSave, for: keychainKey)
                savePassphraseToKeychain = false
            }
            
            keyPassphrase = "" // Clear passphrase from memory
            encryptedKeyPath = ""
            
            // Load initial directory
            await loadDirectory(path: currentPath)
        } catch let error as SftpError {
            handleError(error)
            isConnected = false
        } catch {
            setError("Verbindungsfehler: \(error.localizedDescription)")
            isConnected = false
        }
        
        isLoading = false
    }
    
    func cancelPassphraseEntry() {
        needsKeyPassphrase = false
        keyPassphrase = ""
        encryptedKeyPath = ""
        // Fall back to password auth
        needsPassword = true
    }
    
    func disconnect() {
        sftpSession = nil
        isConnected = false
        entries = []
        currentPath = "/"
        selectedIndex = 0
    }
    
    // MARK: - Directory Navigation
    
    func loadDirectory(path: String) async {
        guard let session = sftpSession else {
            errorMessage = "Nicht verbunden"
            return
        }
        
        isLoading = true
        errorMessage = nil
        
        do {
            entries = try session.listDirectory(path: path)
            currentPath = path
            // Reset selection: include parent '..' as -1 when not root
            resetSelectionForCurrentState()
        } catch let error as SftpError {
            handleError(error)
        } catch {
            setError("Fehler beim Laden: \(error.localizedDescription)")
        }
        
        isLoading = false
    }
    
    func openDirectory(at index: Int) async {
        // Parent row '..'
        if index < 0 {
            await navigateUp()
            return
        }
        guard index < visibleEntries.count else { return }
        let entry = visibleEntries[index]
        guard entry.entryType == .directory else { return }
        searchQuery = ""
        let newPath = joinRemotePath(name: entry.name)
        await loadDirectory(path: newPath)
    }
    
    // Open directory or preview file depending on entry type
    func openOrPreview(at index: Int) async {
        if index < 0 {
            await navigateUp()
            return
        }
        guard index < entries.count else { return }
        let entry = entries[index]
        if entry.entryType == .directory {
            await openDirectory(at: index)
        } else {
            await previewFile(at: index)
        }
    }
    
    private func joinRemotePath(name: String) -> String {
        return currentPath.hasSuffix("/") ? "\(currentPath)\(name)" : "\(currentPath)/\(name)"
    }
    
    // MARK: - Preview (download to temp and open)
    func previewFile(at index: Int) async {
        guard let session = sftpSession else { return }
        guard index >= 0 && index < entries.count else { return }
        let entry = entries[index]
        guard entry.entryType == .file else { return }
        
        isLoading = true
        defer { isLoading = false }
        
        let remotePath = joinRemotePath(name: entry.name)
        let tmpBase = FileManager.default.temporaryDirectory
            .appendingPathComponent("spotCP-Preview", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: tmpBase, withIntermediateDirectories: true)
            let destURL = tmpBase.appendingPathComponent(entry.name)
            try session.downloadFile(remotePath: remotePath, localPath: destURL.path)
            NSWorkspace.shared.open(destURL)
        } catch let err as SftpError {
            handleError(err)
        } catch {
            setError("Vorschau fehlgeschlagen: \(error.localizedDescription)")
        }
    }
    
    // MARK: - Download for Drag & Drop
    /// Creates the remote path for a given entry name - can be called from any thread
    func remotePathForEntry(name: String) -> String {
        return currentPath.hasSuffix("/") ? "\(currentPath)\(name)" : "\(currentPath)/\(name)"
    }
    
    // MARK: - Download selected entry to directory (with progress)
    func downloadSelected(toDirectory destination: URL) {
        guard let session = sftpSession else { return }
        guard selectedIndex >= 0 && selectedIndex < visibleEntries.count else { return }
        let entry = visibleEntries[selectedIndex]
        
        let isDirectory = entry.entryType == .directory
        let localURL = isDirectory 
            ? destination.appendingPathComponent(entry.name, isDirectory: true)
            : destination.appendingPathComponent(entry.name)
        
        // Check if file/folder already exists
        if FileManager.default.fileExists(atPath: localURL.path) {
            let confirmed = showOverwriteConfirmation(
                name: entry.name,
                isUpload: false
            )
            guard confirmed else { return }
        }
        
        let transfer = TransferState(operation: .download, label: entry.name)
        activeTransfers.append(transfer)
        
        let remotePath = joinRemotePath(name: entry.name)
        let localPath = localURL.path
        
        // Run transfer on background thread - don't block UI
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let bridge = TransferProgressBridge(state: transfer)
            do {
                if isDirectory {
                    try session.downloadDirectoryWithProgress(remotePath: remotePath, localDir: localPath, listener: bridge)
                } else {
                    try session.downloadFileWithProgress(remotePath: remotePath, localPath: localPath, listener: bridge)
                }
                DispatchQueue.main.async {
                    transfer.isComplete = true
                    self?.cleanupCompletedTransfers()
                }
            } catch let err as SftpError {
                DispatchQueue.main.async {
                    transfer.isComplete = true
                    if case .Cancelled = err {
                        transfer.error = "Abgebrochen"
                    } else {
                        self?.handleError(err)
                    }
                    self?.cleanupCompletedTransfers()
                }
            } catch {
                DispatchQueue.main.async {
                    transfer.isComplete = true
                    self?.errorMessage = "Download fehlgeschlagen: \(error.localizedDescription)"
                    self?.cleanupCompletedTransfers()
                }
            }
        }
    }
    
    // MARK: - Upload items (with progress)
    func upload(items: [URL]) {
        guard let session = sftpSession else { return }
        let currentPathCopy = currentPath
        
        for url in items {
            let name = url.lastPathComponent
            let remotePath = joinRemotePath(name: name)
            let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            
            // Check if remote file/folder already exists
            if remotePathExists(session: session, path: remotePath) {
                let confirmed = showOverwriteConfirmation(
                    name: name,
                    isUpload: true
                )
                guard confirmed else { continue }
            }
            
            let transfer = TransferState(operation: .upload, label: name)
            activeTransfers.append(transfer)
            
            // Run transfer on background thread - don't block UI
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                let bridge = TransferProgressBridge(state: transfer)
                do {
                    if isDirectory {
                        try session.uploadDirectoryWithProgress(localDir: url.path, remotePath: remotePath, listener: bridge)
                    } else {
                        try session.uploadFileWithProgress(localPath: url.path, remotePath: remotePath, listener: bridge)
                    }
                    DispatchQueue.main.async {
                        transfer.isComplete = true
                        self?.cleanupCompletedTransfers()
                        // Refresh directory to show uploaded file
                        Task { @MainActor in
                            await self?.loadDirectory(path: currentPathCopy)
                        }
                    }
                } catch let err as SftpError {
                    DispatchQueue.main.async {
                        transfer.isComplete = true
                        if case .Cancelled = err {
                            transfer.error = "Abgebrochen"
                        } else {
                            self?.handleError(err)
                        }
                        self?.cleanupCompletedTransfers()
                    }
                } catch {
                    DispatchQueue.main.async {
                        transfer.isComplete = true
                        self?.errorMessage = "Upload fehlgeschlagen: \(error.localizedDescription)"
                        self?.cleanupCompletedTransfers()
                    }
                }
            }
        }
    }
    
    // MARK: - Transfer Management
    
    /// Check if a remote path exists
    private func remotePathExists(session: SftpSession, path: String) -> Bool {
        do {
            _ = try session.listDirectory(path: path)
            return true // It's a directory
        } catch {
            // Try to check parent directory for file
            let parentPath = (path as NSString).deletingLastPathComponent
            let fileName = (path as NSString).lastPathComponent
            do {
                let entries = try session.listDirectory(path: parentPath)
                return entries.contains { $0.name == fileName }
            } catch {
                return false
            }
        }
    }
    
    /// Show confirmation dialog for overwriting existing files
    private func showOverwriteConfirmation(name: String, isUpload: Bool) -> Bool {
        let alert = NSAlert()
        alert.messageText = "Datei existiert bereits"
        if isUpload {
            alert.informativeText = "\"\(name)\" existiert bereits auf dem Server. Möchtest du die Datei überschreiben?"
        } else {
            alert.informativeText = "\"\(name)\" existiert bereits lokal. Möchtest du die Datei überschreiben?"
        }
        alert.addButton(withTitle: "Überschreiben")
        alert.addButton(withTitle: "Abbrechen")
        alert.alertStyle = .warning
        
        return alert.runModal() == .alertFirstButtonReturn
    }
    
    /// Removes completed transfers from the list after a short delay
    private func cleanupCompletedTransfers() {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_000_000_000) // 2 seconds
            activeTransfers.removeAll { $0.isComplete }
        }
    }
    
    /// Check if there are any active (non-complete) transfers
    var hasActiveTransfers: Bool {
        activeTransfers.contains { !$0.isComplete }
    }
    
    func navigateUp() async {
        guard currentPath != "/" else { return }
        
        let components = currentPath.split(separator: "/")
        searchQuery = ""
        if components.count > 1 {
            let parentPath = "/" + components.dropLast().joined(separator: "/")
            await loadDirectory(path: parentPath)
        } else {
            await loadDirectory(path: "/")
        }
    }
    
    // MARK: - Selection Management
    
    /// Returns the currently selected entry, or nil if none selected
    var selectedEntry: RemoteEntry? {
        guard selectedIndex >= 0 && selectedIndex < visibleEntries.count else {
            return nil
        }
        return visibleEntries[selectedIndex]
    }
    
    func toggleInfoPopover() {
        // Only show if there's a valid selection (not parent "..")
        guard selectedEntry != nil else {
            showInfoPopover = false
            return
        }
        showInfoPopover.toggle()
    }
    
    // MARK: - Delete
    
    func deleteSelected() {
        guard let session = sftpSession else { return }
        guard let entry = selectedEntry else { return }
        
        let isDirectory = entry.entryType == .directory
        let remotePath = joinRemotePath(name: entry.name)
        
        // Show confirmation dialog
        let alert = NSAlert()
        alert.messageText = isDirectory ? "Ordner löschen?" : "Datei löschen?"
        alert.informativeText = isDirectory 
            ? "\"\(entry.name)\" und alle enthaltenen Dateien werden unwiderruflich gelöscht."
            : "\"\(entry.name)\" wird unwiderruflich gelöscht."
        alert.addButton(withTitle: "Löschen")
        alert.addButton(withTitle: "Abbrechen")
        alert.alertStyle = .critical
        
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        
        // Perform delete
        isLoading = true
        let currentPathCopy = currentPath
        
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                if isDirectory {
                    try session.deleteDirectory(remotePath: remotePath)
                } else {
                    try session.deleteFile(remotePath: remotePath)
                }
                DispatchQueue.main.async {
                    self?.isLoading = false
                    // Refresh directory
                    Task { @MainActor in
                        await self?.loadDirectory(path: currentPathCopy)
                    }
                }
            } catch let err as SftpError {
                DispatchQueue.main.async {
                    self?.isLoading = false
                    self?.handleError(err)
                }
            } catch {
                DispatchQueue.main.async {
                    self?.isLoading = false
                    self?.errorMessage = "Löschen fehlgeschlagen: \(error.localizedDescription)"
                }
            }
        }
    }
    
    func moveSelectionUp() {
        // allow selecting parent '..' as -1
        let minIndex = currentPath == "/" ? 0 : -1
        if selectedIndex > minIndex {
            selectedIndex -= 1
        }
    }
    
    func moveSelectionDown() {
        // from '..' go to first item 0
        let count = visibleEntries.count
        let maxIndex = max(count - 1, (currentPath == "/" ? 0 : -1))
        if selectedIndex < maxIndex {
            selectedIndex += 1
        }
    }
    
    // MARK: - Error Handling
    
    // MARK: - Visible Entries (search + hidden files filter)
    
    var visibleEntries: [RemoteEntry] {
        var result = entries
        
        // Filter hidden files (starting with ".")
        if !showHiddenFiles {
            result = result.filter { !$0.name.hasPrefix(".") }
        }
        
        // Apply search filter if active
        if !searchQuery.isEmpty && isConnected {
            let q = searchQuery.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            result = result.filter { e in
                e.name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current).contains(q)
            }
        }
        
        return result
    }
    
    func toggleHiddenFiles() {
        showHiddenFiles.toggle()
        resetSelectionForCurrentState()
    }
    
    func resetSelectionForCurrentState() {
        // If there are visible entries after filter, select first item, otherwise '..' or 0
        if !visibleEntries.isEmpty {
            selectedIndex = 0
        } else {
            selectedIndex = (currentPath == "/") ? 0 : -1
        }
    }
    
    private func handleError(_ error: SftpError) {
        switch error {
        case .ConnectionFailed(let message):
            setError("Verbindung fehlgeschlagen: \(message)")
        case .AuthenticationFailed(let message):
            setError("Authentifizierung fehlgeschlagen: \(message)")
        case .PathNotFound(let message):
            setError("Pfad nicht gefunden: \(message)")
        case .PermissionDenied(let message):
            setError("Zugriff verweigert: \(message)")
        case .IoError(let message):
            setError("I/O Fehler: \(message)")
        case .InvalidPath(let message):
            setError("Ungültiger Pfad: \(message)")
        case .KeyPassphraseRequired(let message):
            // This should trigger passphrase dialog, but handle as error if reached here
            setError("Passphrase erforderlich: \(message)")
        case .Cancelled:
            // Don't show error or shake for user-initiated cancellation
            break
        }
    }
    
    /// Sets error message and triggers shake animation
    private func setError(_ message: String) {
        errorMessage = message
        NotificationCenter.default.post(name: .connectionError, object: nil)
    }
}

// MARK: - Notifications

extension Notification.Name {
    static let connectionError = Notification.Name("connectionError")
}
