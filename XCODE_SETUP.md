# Xcode Setup Anleitung für spotCP

Diese Anleitung führt dich Schritt für Schritt durch die Xcode-Konfiguration.

## 📋 Checkliste vor dem Start

- [ ] Rust-Library ist kompiliert (`spotcp-core/target/release/libspotcp_core.a` existiert)
- [ ] Swift-Bindings sind generiert (`spotCP-app/spotCP/Generated/spotcp.swift` existiert)
- [ ] Xcode ist installiert und geöffnet

## 🔧 Schritt-für-Schritt Konfiguration

### Schritt 1: Projekt öffnen

```bash
open spotCP-app/spotCP.xcodeproj
```

### Schritt 2: Build Settings konfigurieren

1. **Project Navigator öffnen** (⌘1)
2. Klicke auf das **spotCP Projekt** (blaues Icon ganz oben)
3. Wähle **Target "spotCP"** aus der Liste
4. Wähle den Tab **"Build Settings"**
5. Stelle sicher, dass **"All"** und **"Combined"** ausgewählt sind (oben)

#### 2.1 Objective-C Bridging Header

1. Suchfeld: Tippe "bridging"
2. Finde **"Objective-C Bridging Header"**
3. Doppelklick auf den Wert (oder auf leeren Bereich)
4. Setze: `spotCP/spotCP-Bridging-Header.h`

#### 2.2 Library Search Paths

1. Suchfeld: Tippe "library search"
2. Finde **"Library Search Paths"**
3. Doppelklick zum Bearbeiten
4. Klicke auf **"+"** Button
5. Füge hinzu: `$(PROJECT_DIR)/../spotcp-core/target/release`
6. Stelle sicher, dass "recursive" **NICHT** ausgewählt ist

#### 2.3 Header Search Paths (Optional, falls Probleme)

1. Suchfeld: Tippe "header search"
2. Finde **"Header Search Paths"**
3. Doppelklick zum Bearbeiten
4. Klicke auf **"+"**
5. Füge hinzu: `$(PROJECT_DIR)/spotCP/Generated`

#### 2.4 Swift Compiler - Code Generation

1. Suchfeld: Tippe "swift compiler"
2. Finde **"Swift Compiler - Code Generation"**
3. Stelle sicher, dass **"Objective-C Bridging Header"** gesetzt ist

### Schritt 3: Rust Library zum Projekt hinzufügen

#### 3.1 Library-Datei hinzufügen

1. Wähle **Target "spotCP"** → Tab **"General"**
2. Scrolle zu **"Frameworks, Libraries, and Embedded Content"**
3. Klicke auf **"+"** Button unten
4. Klicke auf **"Add Other..."** → **"Add Files..."**
5. Navigate im Finder zu: `spotcp-core/target/release/`
6. Wähle **`libspotcp_core.a`**
7. Klicke **"Open"**
8. In der Liste sollte jetzt erscheinen:
   - `libspotcp_core.a` mit Status **"Do Not Embed"**

> ⚠️ **Wichtig:** Falls "Embed & Sign" angezeigt wird, ändere es zu "Do Not Embed"

### Schritt 4: Swift-Dateien zum Target hinzufügen

Für jede Swift-Datei:

1. **Project Navigator** (⌘1)
2. Klicke auf die Datei (z.B. `AppState.swift`)
3. **File Inspector** öffnen (⌥⌘1)
4. Unter **"Target Membership"** die Checkbox bei **"spotCP"** aktivieren

**Zu prüfende Dateien:**
- [ ] `spotCPApp.swift`
- [ ] `ContentView.swift`
- [ ] `AppState.swift`
- [ ] `ConnectionBar.swift`
- [ ] `FileBrowser.swift`
- [ ] `Generated/spotcp.swift`
- [ ] `spotCP-Bridging-Header.h` (nur zur Info, keine Target Membership nötig)

### Schritt 5: Build Settings verifizieren

#### Quick Check via Terminal

```bash
cd spotCP-app
xcodebuild -project spotCP.xcodeproj -target spotCP -showBuildSettings | grep -E "SWIFT_OBJC_BRIDGING_HEADER|LIBRARY_SEARCH_PATHS"
```

**Erwartete Ausgabe sollte enthalten:**
```
SWIFT_OBJC_BRIDGING_HEADER = spotCP/spotCP-Bridging-Header.h
LIBRARY_SEARCH_PATHS = $(inherited) $(PROJECT_DIR)/../spotcp-core/target/release
```

### Schritt 6: Projekt kompilieren

1. **Product** → **Clean Build Folder** (⇧⌘K)
2. **Product** → **Build** (⌘B)

#### Bei Erfolg:
- ✅ "Build Succeeded" Nachricht
- Keine Errors im Issue Navigator

#### Bei Fehlern:
Siehe [Troubleshooting](#troubleshooting) weiter unten.

### Schritt 7: App ausführen

1. Wähle Zielgerät: **My Mac** (in der Toolbar)
2. **Product** → **Run** (⌘R)

Die App sollte starten und ein Fenster mit dem ConnectionBar zeigen.

## 🧪 Verifizierung

### Test 1: Module Import

Öffne `ContentView.swift` und überprüfe, dass keine Fehler bei diesen Zeilen angezeigt werden:

```swift
import SwiftUI
// Impliziter Import von spotcp via Bridging Header
```

### Test 2: SFTP Connection

1. Docker-Test-Server starten: `docker-compose up -d`
2. In der App eingeben: `testuser@localhost:2222`
3. Enter drücken
4. Sollte eine Verbindung herstellen und Dateien anzeigen

## 🐛 Troubleshooting

### Error: "No such module 'spotcp'"

**Ursachen:**
- Bridging Header Pfad ist falsch
- `spotcpFFI.h` fehlt im Generated-Ordner

**Lösung:**
```bash
cd spotcp-core
cargo run --bin generate-bindings -- generate \
    --library target/release/libspotcp_core.dylib \
    --language swift \
    --out-dir ../spotCP-app/spotCP/Generated
```

Dann in Xcode: Clean (⇧⌘K) und Build (⌘B)

### Error: "Undefined symbol: _uniffi_spotcp_..."

**Ursachen:**
- Library Search Path ist falsch
- `libspotcp_core.a` ist nicht gelinkt
- Library wurde nicht im Release-Modus kompiliert

**Lösung:**
```bash
cd spotcp-core
cargo clean
cargo build --release
```

In Xcode:
1. Überprüfe Library Search Paths
2. Überprüfe, dass `libspotcp_core.a` in "Frameworks, Libraries, and Embedded Content" ist
3. Clean und neu kompilieren

### Error: "Cannot find 'connect' in scope"

**Ursachen:**
- Bridging Header wird nicht gefunden
- AppState.swift importiert spotcp nicht korrekt

**Lösung:**
1. Überprüfe Bridging Header Pfad in Build Settings
2. Überprüfe, dass `spotCP-Bridging-Header.h` korrekt ist:
   ```objc
   #import "Generated/spotcpFFI.h"
   ```

### Error: "Architecture mismatch"

**Ursachen:**
- Rust-Library für falsche Architektur kompiliert

**Lösung:**
```bash
cd spotcp-core
rustup target list --installed  # Überprüfe installierte Targets
cargo build --release --target aarch64-apple-darwin  # Für M1/M2/M3 Macs
# oder
cargo build --release --target x86_64-apple-darwin   # Für Intel Macs
```

### Warning: "Could not find module 'spotcpFFI'"

Dies ist normalerweise nur eine Warnung und sollte das Build nicht verhindern. Falls doch:

**Lösung:**
1. Header Search Paths in Build Settings hinzufügen
2. `$(PROJECT_DIR)/spotCP/Generated` hinzufügen

## 📝 Zusätzliche Hinweise

### Code Signing

Für Development-Builds:
1. Target "spotCP" → Signing & Capabilities
2. **"Automatically manage signing"** aktivieren
3. Wähle dein **Team**

### Entitlements

Die App benötigt folgende Entitlements (bereits in `spotCP.entitlements` konfiguriert):
- `com.apple.security.app-sandbox` - App Sandbox
- `com.apple.security.network.client` - Netzwerk-Zugriff
- `com.apple.security.files.user-selected.read-write` - Dateizugriff

### Performance-Optimierung

Für schnellere Builds während der Entwicklung:

1. Build Settings → "Optimization Level"
2. Für Debug: `-Onone` (Standard)
3. Für schnellere Rust-Kompilierung:
   ```bash
   cargo build  # Statt --release
   ```
   
   Aber dann Library-Pfad anpassen: `target/debug` statt `target/release`

## ✅ Finale Checkliste

Nach Abschluss solltest du haben:

- [ ] Bridging Header konfiguriert
- [ ] Library Search Paths gesetzt
- [ ] `libspotcp_core.a` gelinkt
- [ ] Alle Swift-Dateien im Target
- [ ] Erfolgreicher Build (⌘B)
- [ ] App startet (⌘R)
- [ ] Kann sich mit Test-Server verbinden

## 🎉 Fertig!

Wenn alle Schritte erfolgreich waren, ist deine Entwicklungsumgebung bereit. Du kannst nun mit der Entwicklung fortfahren!

Bei weiteren Fragen, siehe [README.md](README.md) oder erstelle ein Issue.
