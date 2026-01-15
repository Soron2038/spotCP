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
    
    private var sftpSession: SftpSession?
    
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
            
            // Load initial directory
            await loadDirectory(path: currentPath)
        } catch let error as SftpError {
            // Check if auth failed - need password
            if case .AuthenticationFailed = error {
                needsPassword = true
                errorMessage = nil
            } else {
                handleError(error)
            }
            isConnected = false
        } catch {
            errorMessage = "Verbindungsfehler: \(error.localizedDescription)"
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
        
        do {
            // Use the global UniFFI function
            sftpSession = try connectWithPassword(connectionString: connectionString, password: password)
            isConnected = true
            needsPassword = false
            password = "" // Clear password from memory
            currentPath = "/"
            
            // Load initial directory
            await loadDirectory(path: currentPath)
        } catch let error as SftpError {
            handleError(error)
            isConnected = false
        } catch {
            errorMessage = "Verbindungsfehler: \(error.localizedDescription)"
            isConnected = false
        }
        
        isLoading = false
    }
    
    func cancelPasswordEntry() {
        needsPassword = false
        password = ""
        connectionString = ""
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
            errorMessage = "Fehler beim Laden: \(error.localizedDescription)"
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
            errorMessage = "Vorschau fehlgeschlagen: \(error.localizedDescription)"
        }
    }
    
    // MARK: - Download selected entry to directory
    func downloadSelected(toDirectory destination: URL) async {
        guard let session = sftpSession else { return }
        guard selectedIndex >= 0 && selectedIndex < visibleEntries.count else { return }
        let entry = visibleEntries[selectedIndex]
        
        isLoading = true
        defer { isLoading = false }
        
        if entry.entryType == .directory {
            let localDir = destination.appendingPathComponent(entry.name, isDirectory: true)
            do {
                try session.downloadDirectory(remotePath: joinRemotePath(name: entry.name), localDir: localDir.path)
            } catch let err as SftpError {
                handleError(err)
            } catch {
                errorMessage = "Download fehlgeschlagen: \(error.localizedDescription)"
            }
        } else {
            let localPath = destination.appendingPathComponent(entry.name).path
            do {
                try session.downloadFile(remotePath: joinRemotePath(name: entry.name), localPath: localPath)
            } catch let err as SftpError {
                handleError(err)
            } catch {
                errorMessage = "Download fehlgeschlagen: \(error.localizedDescription)"
            }
        }
    }
    
    // MARK: - Upload items
    func upload(items: [URL]) async {
        guard let session = sftpSession else { return }
        isLoading = true
        defer { isLoading = false }
        
        for url in items {
            let name = url.lastPathComponent
            let remotePath = joinRemotePath(name: name)
            if (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false {
                do {
                    try session.uploadDirectory(localDir: url.path, remotePath: remotePath)
                } catch let err as SftpError {
                    handleError(err)
                } catch {
                    errorMessage = "Upload fehlgeschlagen: \(error.localizedDescription)"
                }
            } else {
                do {
                    try session.uploadFile(localPath: url.path, remotePath: remotePath)
                } catch let err as SftpError {
                    handleError(err)
                } catch {
                    errorMessage = "Upload fehlgeschlagen: \(error.localizedDescription)"
                }
            }
        }
        // refresh directory to show new items
        await loadDirectory(path: currentPath)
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
    
    // MARK: - Visible Entries (search)
    
    var visibleEntries: [RemoteEntry] {
        guard !searchQuery.isEmpty, isConnected else { return entries }
        let q = searchQuery.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        return entries.filter { e in
            e.name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current).contains(q)
        }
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
            errorMessage = "Verbindung fehlgeschlagen: \(message)"
        case .AuthenticationFailed(let message):
            errorMessage = "Authentifizierung fehlgeschlagen: \(message)"
        case .PathNotFound(let message):
            errorMessage = "Pfad nicht gefunden: \(message)"
        case .PermissionDenied(let message):
            errorMessage = "Zugriff verweigert: \(message)"
        case .IoError(let message):
            errorMessage = "I/O Fehler: \(message)"
        case .InvalidPath(let message):
            errorMessage = "Ungültiger Pfad: \(message)"
        }
    }
}
