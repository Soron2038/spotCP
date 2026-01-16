import Foundation

/// Represents an active file transfer
/// Thread-safe: Uses NSLock for cancel flag, @Published properties updated via MainActor
final class TransferState: ObservableObject, Identifiable, @unchecked Sendable {
    let id = UUID()
    let operation: TransferOperation
    let label: String
    
    // Thread-safe published properties (updated via main queue)
    @Published var transferred: UInt64 = 0
    @Published var total: UInt64 = 0
    @Published var currentFile: String = ""
    @Published var isComplete: Bool = false
    @Published var error: String?
    
    // Thread-safe atomic cancelled flag
    private let cancelledLock = NSLock()
    private var _cancelled = false
    
    init(operation: TransferOperation, label: String) {
        self.operation = operation
        self.label = label
    }
    
    var progress: Double {
        guard total > 0 else { return 0 }
        return Double(transferred) / Double(total)
    }
    
    var progressText: String {
        // Round to full MB to avoid flickering
        let transferredMB = transferred / (1024 * 1024)
        let totalMB = total / (1024 * 1024)
        
        if totalMB >= 1024 {
            // Show in GB for large files
            let transferredGB = Double(transferred) / (1024 * 1024 * 1024)
            let totalGB = Double(total) / (1024 * 1024 * 1024)
            return String(format: "%.1f GB / %.1f GB", transferredGB, totalGB)
        } else {
            return "\(transferredMB) MB / \(totalMB) MB"
        }
    }
    
    func cancel() {
        cancelledLock.lock()
        _cancelled = true
        cancelledLock.unlock()
    }
    
    var isCancelled: Bool {
        cancelledLock.lock()
        let value = _cancelled
        cancelledLock.unlock()
        return value
    }
}

enum TransferOperation: Sendable {
    case download
    case upload
    
    var icon: String {
        switch self {
        case .download: return "arrow.down.circle"
        case .upload: return "arrow.up.circle"
        }
    }
    
    var localizedName: String {
        switch self {
        case .download: return "Download"
        case .upload: return "Upload"
        }
    }
}

/// Bridge between Rust callback and Swift TransferState
/// Can be called from any thread - handles thread safety internally
final class TransferProgressBridge: ProgressListener, @unchecked Sendable {
    private let state: TransferState
    
    init(state: TransferState) {
        self.state = state
    }
    
    func onProgress(transferred: UInt64, total: UInt64, label: String) {
        let fileName = (label as NSString).lastPathComponent
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.state.transferred = transferred
            self.state.total = total
            self.state.currentFile = fileName
        }
    }
    
    func shouldCancel() -> Bool {
        // isCancelled uses NSLock internally - thread-safe
        return state.isCancelled
    }
}
