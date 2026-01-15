import Foundation
import SQLite3

/// Manages connection history using SQLite
class ConnectionHistoryManager {
    static let shared = ConnectionHistoryManager()
    
    private var db: OpaquePointer?
    private let dbPath: String
    
    private init() {
        // Store in Application Support
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let spotCPDir = appSupport.appendingPathComponent("spotCP", isDirectory: true)
        
        // Create directory if needed
        try? FileManager.default.createDirectory(at: spotCPDir, withIntermediateDirectories: true)
        
        dbPath = spotCPDir.appendingPathComponent("connections.db").path
        
        openDatabase()
        createTable()
    }
    
    deinit {
        sqlite3_close(db)
    }
    
    // MARK: - Database Setup
    
    private func openDatabase() {
        if sqlite3_open(dbPath, &db) != SQLITE_OK {
            print("Error opening database: \(String(cString: sqlite3_errmsg(db)))")
        }
    }
    
    private func createTable() {
        let createSQL = """
            CREATE TABLE IF NOT EXISTS connection_history (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                connection_string TEXT UNIQUE NOT NULL,
                last_used REAL NOT NULL,
                use_count INTEGER DEFAULT 1,
                created_at REAL NOT NULL
            );
            CREATE INDEX IF NOT EXISTS idx_last_used ON connection_history(last_used DESC);
            CREATE INDEX IF NOT EXISTS idx_use_count ON connection_history(use_count DESC);
        """
        
        var errMsg: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, createSQL, nil, nil, &errMsg) != SQLITE_OK {
            if let errMsg = errMsg {
                print("Error creating table: \(String(cString: errMsg))")
                sqlite3_free(errMsg)
            }
        }
    }
    
    // MARK: - Public API
    
    /// Saves or updates a connection in history
    func saveConnection(_ connectionString: String) {
        let now = Date().timeIntervalSince1970
        
        // Try to update existing, or insert new
        let upsertSQL = """
            INSERT INTO connection_history (connection_string, last_used, use_count, created_at)
            VALUES (?, ?, 1, ?)
            ON CONFLICT(connection_string) DO UPDATE SET
                last_used = excluded.last_used,
                use_count = use_count + 1
        """
        
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, upsertSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, connectionString, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            sqlite3_bind_double(stmt, 2, now)
            sqlite3_bind_double(stmt, 3, now)
            
            if sqlite3_step(stmt) != SQLITE_DONE {
                print("Error saving connection: \(String(cString: sqlite3_errmsg(db)))")
            }
        }
        sqlite3_finalize(stmt)
        
        // Cleanup old entries (keep max 50)
        cleanupOldEntries()
    }
    
    /// Searches connections matching the query
    func searchConnections(_ query: String) -> [ConnectionHistoryEntry] {
        var results: [ConnectionHistoryEntry] = []
        
        let searchSQL: String
        var stmt: OpaquePointer?
        
        if query.isEmpty {
            // Return all, sorted by recency and frequency
            searchSQL = """
                SELECT connection_string, last_used, use_count
                FROM connection_history
                ORDER BY last_used DESC, use_count DESC
                LIMIT 10
            """
            sqlite3_prepare_v2(db, searchSQL, -1, &stmt, nil)
        } else {
            // Search with LIKE
            searchSQL = """
                SELECT connection_string, last_used, use_count
                FROM connection_history
                WHERE connection_string LIKE ?
                ORDER BY use_count DESC, last_used DESC
                LIMIT 10
            """
            sqlite3_prepare_v2(db, searchSQL, -1, &stmt, nil)
            let pattern = "%\(query)%"
            sqlite3_bind_text(stmt, 1, pattern, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
        }
        
        while sqlite3_step(stmt) == SQLITE_ROW {
            let connStr = String(cString: sqlite3_column_text(stmt, 0))
            let lastUsed = sqlite3_column_double(stmt, 1)
            let useCount = Int(sqlite3_column_int(stmt, 2))
            
            results.append(ConnectionHistoryEntry(
                connectionString: connStr,
                lastUsed: Date(timeIntervalSince1970: lastUsed),
                useCount: useCount
            ))
        }
        
        sqlite3_finalize(stmt)
        return results
    }
    
    /// Gets all saved connections (for display)
    func getAllConnections() -> [ConnectionHistoryEntry] {
        return searchConnections("")
    }
    
    /// Deletes a specific connection from history
    func deleteConnection(_ connectionString: String) {
        let deleteSQL = "DELETE FROM connection_history WHERE connection_string = ?"
        var stmt: OpaquePointer?
        
        if sqlite3_prepare_v2(db, deleteSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, connectionString, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }
    
    // MARK: - Private Helpers
    
    private func cleanupOldEntries() {
        // Keep only the 50 most recent/frequent connections
        let cleanupSQL = """
            DELETE FROM connection_history
            WHERE id NOT IN (
                SELECT id FROM connection_history
                ORDER BY last_used DESC, use_count DESC
                LIMIT 50
            )
        """
        sqlite3_exec(db, cleanupSQL, nil, nil, nil)
    }
}

// MARK: - Data Model

struct ConnectionHistoryEntry: Identifiable {
    var id: String { connectionString }
    let connectionString: String
    let lastUsed: Date
    let useCount: Int
    
    var displayName: String {
        // Extract user@host for display
        connectionString
    }
    
    var lastUsedFormatted: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: lastUsed, relativeTo: Date())
    }
}
