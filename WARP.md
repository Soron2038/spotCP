# WARP.md

This file provides guidance to WARP (warp.dev) when working with code in this repository.

## Project Overview

spotCP is an ultraminimalist SFTP/SCP client for macOS that operates like Spotlight - a global hotkey opens a floating overlay for keyboard-driven file transfers to remote servers. The project is currently in the planning phase with no implementation yet.

## Technology Stack

### Frontend
- **Language:** Swift 5.9+
- **Framework:** SwiftUI
- **Platform:** macOS 13.0+ (Ventura)
- **UI Paradigm:** Native macOS using NSVisualEffectView, SF Symbols, System Colors

### Backend
- **Language:** Rust (stable)
- **SFTP Library:** `ssh2` crate (libssh2 bindings) or `russh` (pure Rust)
- **Swift-Rust Bridge:** UniFFI or swift-bridge
- **Database:** SQLite via `rusqlite` (Rust) or SwiftData/GRDB (Swift)
- **Security:** macOS Security Framework for Keychain access

## Architecture

The application follows a clear separation between SwiftUI frontend and Rust backend:

### High-Level Architecture
```
SwiftUI Layer (UI, Keyboard Handling, Drag&Drop)
    ↓
AppState (ObservableObject - Central State Container)
    ↓
Swift-Rust Bridge (UniFFI generates Swift bindings from Rust)
    ↓
Rust Core:
  - SFTPClient: Connection management, directory listing, file operations
  - AuthManager: SSH key discovery, password handling
  - TransferManager: Async upload/download with progress callbacks
  - DataStore: SQLite for connection history and settings
  - KeychainBridge: Secure credential storage
```

### Key Components

**SwiftUI Components:**
- ConnectionBar: Spotlight-style input with autocomplete
- FileBrowser: Keyboard-navigable file listing
- SettingsView: Appearance, hotkey, download location

**Rust Modules:**
- Connection management with SSH key and password authentication
- Recursive directory operations
- Async file transfers with progress tracking
- Connection history and app settings persistence

## Database Schema

**connection_history table:**
- id (UUID), connection_string (user@host:port), last_used, use_count, created_at
- Stores last 50 successful connections for autocomplete
- Indexed on last_used and use_count

**app_settings table:**
- Singleton row storing appearance_mode, global_hotkey, default_download_path, show_hidden_files

## Key Design Principles

### Native macOS Experience
- Must adhere strictly to Apple Human Interface Guidelines
- Use native components (AppKit/SwiftUI) exclusively
- Implement standard macOS navigation patterns (sidebar, toolbar, menu bar)
- Consider mouse AND keyboard interactions with proper shortcuts
- NO iOS-style patterns (huge buttons, misplaced hamburger menus)

### UI Localization
- Support multiple languages including German
- Accommodate developers with limited English skills

### Spotlight-Like Interface
- Transient floating window (not persistent)
- One focused task at a time
- Keyboard-first design (every action accessible without mouse)
- Uses `.hudWindow` Material with Vibrancy
- Window width: 680pt, no resize capability
- Level: `.floating`

### Security Requirements
- Never modify or copy SSH keys, only read
- Never store passwords/passphrases in plaintext (use Keychain only)
- Use app-specific Keychain service name: `com.spotCP.credentials`
- Clear passwords from memory after use (Rust: `zeroize` crate)
- App must be sandbox-compatible with Network and File entitlements
- Code signing and notarization required

## Keyboard Shortcuts

Standard shortcuts for core operations:
- **Global Hotkey:** ⌘⇧S (toggle show/hide)
- **Download:** ⌘D
- **Upload:** ⌘U
- **File Info:** ⌘I (shows permissions popover)
- **Close Connection:** ⌘W
- **Settings:** ⌘,
- **Toggle Hidden Files:** ⌘⇧.
- **Navigate:** ↑↓ (list navigation), ↵ (open folder), ⌫ or ⌘↑ (parent folder)
- **Multi-select:** ⇧↑↓ or ⌘Click

## Visual Design Standards

### Colors & Typography
- NO custom colors - use system-defined colors exclusively
- Background: `.hudWindow` Material with Vibrancy
- Text: `NSColor.labelColor` / `NSColor.secondaryLabelColor`
- Selection: `NSColor.selectedContentBackgroundColor`
- Typography: SF Pro Text only (18pt for connection bar, 13pt for file list, 11pt for metadata)

### Icons
- SF Symbols exclusively
- File: `doc`, Folder: `folder`, Symlink: `arrow.triangle.turn.up.right.diamond`
- Download: `arrow.down.circle`, Upload: `arrow.up.circle`, Settings: `gearshape`

### Animations
All animations must be subtle, not playful:
- Overlay appear: Fade + Scale (0.95→1.0), 150ms, easeOut
- Overlay disappear: Fade + Scale, 120ms, easeIn
- File browser expand/collapse: Spring animation, 200ms/150ms
- Connection error: Horizontal shake (3x), 300ms
- Use `CASpringAnimation` with low bounce rate

## Performance Targets

- App start to hotkey-ready: < 500ms
- Overlay appear after hotkey: < 100ms
- Connection establishment: < 3s (network dependent)
- Directory listing (100 entries): < 500ms
- Autocomplete latency: < 100ms
- Transfer speed: ≥ 90% of available bandwidth

## Development Commands

*Note: Project not yet implemented. The following commands will be relevant once development begins:*

### Building (Future)
```bash
# Swift package build (once created)
swift build

# Rust library build
cargo build --release

# Full app build (Xcode)
xcodebuild -scheme spotCP -configuration Release
```

### Testing (Future)
```bash
# Rust tests
cargo test

# Swift tests
swift test
```

### Code Quality (Future)
```bash
# Rust linting
cargo clippy

# Rust formatting
cargo fmt --check
```

## Implementation Phases

### Phase 1: Foundation (MVP Core)
- SwiftUI app + Rust library with UniFFI project setup
- Basic SFTP connection with `ssh2` crate
- Directory listing implementation
- SSH key discovery from ~/.ssh
- Overlay window with vibrancy and connection bar UI
- Basic file browser (list, navigation)
- Swift ↔ Rust integration

### Phase 2: Core Functionality
- Password authentication and Keychain integration
- File/folder download (single and recursive)
- File/folder upload (single and recursive)
- Download/upload shortcuts and dialogs
- Progress indicators
- Drag & drop support (bidirectional)

### Phase 3: Polish & UX
- SQLite connection history
- Autocomplete for connections
- Global hotkey with conflict handling
- Settings view (appearance, hotkey, default paths)
- File info popover (permissions display)
- Hidden files toggle
- All animations
- Multi-select support
- Error states and shake animation
- Performance optimization and credential memory cleanup

### Phase 4: Release Preparation
- Code signing and notarization
- Sandbox entitlements configuration
- App icon design
- Beta testing and bug fixes

## Non-Goals (Features Explicitly Excluded)

- Deleting remote files
- Renaming remote files
- Changing file permissions
- Multiple simultaneous connections
- Integrated text editor
- Synchronization functionality
- FTP support (SFTP/SCP only)
- Bookmark management with folders/tags

## Open Architecture Questions

1. **SFTP Library Choice:** `ssh2` (battle-tested libssh2 bindings) vs. `russh` (modern pure Rust) - needs performance testing
2. **Swift-Rust Bridge:** UniFFI vs. `swift-bridge` vs. manual C-ABI - which provides best callback ergonomics?
3. **Hotkey Library:** `HotKey` Swift Package vs. custom Carbon APIs implementation
4. **Known Hosts:** Strict SSH checking vs. auto-accept on first connection with warning
5. **Distribution:** Mac App Store (sandbox restrictions) vs. Direct Download (more freedom)

## File References Format

When discussing file locations in this codebase:
- Use relative paths for files within the project
- Use absolute paths for system files (e.g., `/usr/local/`, `~/.ssh/`)
- Connection strings format: `user@host` or `user@host:port`
