# spotCP

Ein ultraminimalistischer SFTP/SCP-Client für macOS im Spotlight-Stil.

## 🚀 Features (Phase 1 - MVP)

- ✅ SFTP-Verbindungen via SSH-Key-Authentifizierung
- ✅ Remote-Verzeichnis-Navigation
- ✅ Keyboard-First Design (⌘⇧S global hotkey geplant)
- ✅ Native macOS UI mit SwiftUI + Rust Backend
- ✅ Spotlight-ähnliches schwebendes Overlay-Fenster (geplant)

## 📋 Voraussetzungen

- **macOS 13.0+** (Ventura oder neuer)
- **Xcode 15.0+**
- **Rust** (stabile Version)
- **Docker** (optional, für SFTP-Test-Server)

## 🛠️ Installation & Setup

### 1. Repository klonen

```bash
cd ~/Developer
git clone <repository-url> spotCP
cd spotCP
```

### 2. Rust installieren (falls noch nicht vorhanden)

```bash
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
source "$HOME/.cargo/env"
```

### 3. Rust-Library kompilieren

```bash
cd spotcp-core
cargo build --release
cd ..
```

### 4. Swift-Bindings generieren

```bash
cd spotcp-core
cargo run --bin generate-bindings -- generate \
    --library target/release/libspotcp_core.dylib \
    --language swift \
    --out-dir ../spotCP-app/spotCP/Generated
cd ..
```

### 5. Xcode-Projekt konfigurieren

Öffne das Xcode-Projekt:

```bash
open spotCP-app/spotCP.xcodeproj
```

**Wichtige Xcode-Einstellungen:**

#### a) Bridging Header konfigurieren

1. Projekt Navigator → `spotCP` Projekt auswählen
2. Target `spotCP` auswählen → Build Settings
3. Suche nach "Objective-C Bridging Header"
4. Setze den Wert auf: `spotCP/spotCP-Bridging-Header.h`

#### b) Library Search Paths hinzufügen

1. Noch in Build Settings
2. Suche nach "Library Search Paths"
3. Füge hinzu: `$(PROJECT_DIR)/../spotcp-core/target/release`

#### c) Rust Library linken

1. Project Navigator → `spotCP` Projekt
2. Target `spotCP` → General Tab
3. Scrolle zu "Frameworks, Libraries, and Embedded Content"
4. Klicke auf "+" Button
5. "Add Other..." → "Add Files..."
6. Navigate zu: `spotcp-core/target/release/libspotcp_core.a`
7. Wähle "Do Not Embed"

#### d) Swift-Dateien zum Target hinzufügen

Stelle sicher, dass alle Swift-Dateien im Target Membership sind:

1. Wähle jede `.swift` Datei im Project Navigator
2. File Inspector (rechts) → Target Membership
3. Aktiviere Checkbox bei `spotCP`

Zu prüfende Dateien:
- `spotCPApp.swift`
- `ContentView.swift`
- `AppState.swift`
- `ConnectionBar.swift`
- `FileBrowser.swift`
- `Generated/spotcp.swift`

#### e) Header Search Paths (falls Probleme auftreten)

1. Build Settings → Header Search Paths
2. Füge hinzu: `$(PROJECT_DIR)/spotCP/Generated`

### 6. Projekt kompilieren

1. In Xcode: Product → Build (⌘B)
2. Oder via Terminal (wenn Xcode installiert ist):

```bash
cd spotCP-app
xcodebuild -project spotCP.xcodeproj -scheme spotCP -configuration Debug build
```

## 🧪 Testing mit Docker SFTP-Server

### Test-Server starten

```bash
docker-compose up -d
```

### Test-SSH-Key in ~/.ssh kopieren

```bash
cp test-keys/id_ed25519 ~/.ssh/spotcp_test_key
chmod 600 ~/.ssh/spotcp_test_key
```

### Verbindungstest (manuell via CLI)

```bash
sftp -i ~/.ssh/spotcp_test_key -P 2222 testuser@localhost
```

### Test-Server stoppen

```bash
docker-compose down
```

## 📖 Verwendung

1. App starten (in Xcode: Product → Run oder ⌘R)
2. Verbindungsstring eingeben: `testuser@localhost:2222`
3. Enter drücken zum Verbinden
4. Navigation:
   - **↑/↓**: Durch Dateien navigieren
   - **↵ (Return)**: Ordner öffnen
   - **⌫ (Delete)**: Zum übergeordneten Ordner
   - **⌘W**: Verbindung trennen

## 🏗️ Projektstruktur

```
spotCP/
├── spotcp-core/              # Rust SFTP Backend
│   ├── src/
│   │   ├── lib.rs           # Library Entry Point
│   │   ├── types.rs         # Type Definitionen
│   │   ├── auth.rs          # SSH-Key Discovery
│   │   ├── sftp_client.rs   # SFTP Client
│   │   └── spotcp.udl       # UniFFI Interface
│   ├── Cargo.toml
│   └── build.rs
├── spotCP-app/               # SwiftUI macOS App
│   ├── spotCP.xcodeproj/
│   └── spotCP/
│       ├── spotCPApp.swift
│       ├── ContentView.swift
│       ├── AppState.swift
│       ├── ConnectionBar.swift
│       ├── FileBrowser.swift
│       ├── spotCP-Bridging-Header.h
│       └── Generated/        # UniFFI generierte Bindings
│           ├── spotcp.swift
│           ├── spotcpFFI.h
│           └── spotcpFFI.modulemap
├── scripts/
│   ├── generate_bindings.sh
│   └── setup-test-data.sh
├── test-data/                # Test-Dateien für SFTP
├── test-keys/                # SSH-Keys für Tests
├── docker-compose.yml
├── WARP.md
└── README.md
```

## 🔧 Entwicklung

### Rust-Code ändern

Nach Änderungen am Rust-Code:

```bash
cd spotcp-core
cargo build --release
cargo run --bin generate-bindings -- generate \
    --library target/release/libspotcp_core.dylib \
    --language swift \
    --out-dir ../spotCP-app/spotCP/Generated
```

Dann in Xcode: Product → Clean Build Folder (⇧⌘K) und neu kompilieren.

### Tests ausführen (Rust)

```bash
cd spotcp-core
cargo test
```

### Rust-Code formatieren

```bash
cd spotcp-core
cargo fmt
```

### Rust-Linting

```bash
cd spotcp-core
cargo clippy
```

## 🐛 Troubleshooting

### Problem: "Module 'spotcp' not found"

**Lösung:** 
1. Überprüfe, dass `Generated/spotcp.swift` existiert
2. Stelle sicher, dass die Datei im Target Membership ist
3. Clean Build Folder (⇧⌘K) und neu kompilieren

### Problem: "Undefined symbols for architecture arm64"

**Lösung:**
1. Überprüfe Library Search Paths in Build Settings
2. Stelle sicher, dass `libspotcp_core.a` gelinkt ist
3. Rust-Library im Release-Modus neu kompilieren

### Problem: "Cannot find 'connect' in scope"

**Lösung:**
1. Überprüfe Bridging Header Pfad
2. Stelle sicher, dass `spotcpFFI.h` im Generated-Ordner ist
3. Clean Build Folder und neu kompilieren

### Problem: Docker-Container startet nicht

**Lösung:**
```bash
docker-compose down
docker-compose up -d
docker logs spotcp-sftp-test
```

## 🗺️ Roadmap

### Phase 1: Foundation ✅ (Aktuell)
- [x] Rust SFTP-Client
- [x] SSH-Key Discovery
- [x] Directory Listing
- [x] SwiftUI Basic UI
- [x] Keyboard Navigation

### Phase 2: Core Functionality (Geplant)
- [ ] Password-Authentifizierung
- [ ] Keychain-Integration
- [ ] File Download
- [ ] File Upload
- [ ] Progress-Anzeigen
- [ ] Drag & Drop

### Phase 3: Polish & UX (Geplant)
- [ ] Connection History (SQLite)
- [ ] Autocomplete
- [ ] Global Hotkey (⌘⇧S)
- [ ] Settings View
- [ ] Animationen
- [ ] Error States

### Phase 4: Release (Geplant)
- [ ] Code Signing
- [ ] Notarization
- [ ] App Icon
- [ ] Beta Testing

## 📝 Lizenz

[Lizenz hier einfügen]

## 🤝 Contributing

[Contributing Guidelines hier einfügen]

## 📞 Support

Bei Fragen oder Problemen, bitte ein Issue erstellen.
