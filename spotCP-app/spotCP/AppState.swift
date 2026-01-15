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
            selectedIndex = 0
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
        guard index < entries.count else { return }
        let entry = entries[index]
        
        guard entry.entryType == .directory else {
            return
        }
        
        let newPath = currentPath.hasSuffix("/") 
            ? "\(currentPath)\(entry.name)"
            : "\(currentPath)/\(entry.name)"
        
        await loadDirectory(path: newPath)
    }
    
    func navigateUp() async {
        guard currentPath != "/" else { return }
        
        let components = currentPath.split(separator: "/")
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
        let maxIndex = max(entries.count - 1, (currentPath == "/" ? 0 : -1))
        if selectedIndex < maxIndex {
            selectedIndex += 1
        }
    }
    
    // MARK: - Error Handling
    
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
