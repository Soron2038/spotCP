# spotCP - Kommandozeilen Quick Start

Alles ohne Xcode öffnen zu müssen! 🎉

## 🚀 Schnellstart (3 Befehle)

```bash
# 1. Setup ausführen
./scripts/quickstart.sh

# Dann im interaktiven Prompt "j" eingeben für sofortigen Build & Run
# Oder manuell:

# 2. Docker Test-Server starten
docker-compose up -d

# 3. App kompilieren und starten
./scripts/build-and-run.sh
```

**Das war's!** Die App startet automatisch.

## 📝 Wichtige Befehle

### App kompilieren und starten
```bash
./scripts/build-and-run.sh
```

### Nur Rust kompilieren
```bash
cd spotcp-core
cargo build --release
```

### Nur Swift-Bindings neu generieren
```bash
cd spotcp-core
cargo run --bin generate-bindings -- generate \
    --library target/release/libspotcp_core.dylib \
    --language swift \
    --out-dir ../spotCP-app/spotCP/Generated
```

### Nur App kompilieren (ohne starten)
```bash
cd spotCP-app
xcodebuild build -project spotCP.xcodeproj -scheme spotCP -configuration Debug
```

### App manuell starten
```bash
open spotCP-app/build/Debug/spotCP.app
```

## 🐳 Docker Test-Server

### Server starten
```bash
docker-compose up -d
```

### Server Status
```bash
docker-compose ps
```

### Server Logs
```bash
docker-compose logs -f
```

### Server stoppen
```bash
docker-compose down
```

## 🧪 Testen

### Mit CLI verbinden
```bash
sftp -i ~/.ssh/spotcp_test_key -P 2222 testuser@localhost
```

### In der App verbinden
Gib ein: `testuser@localhost:2222`

## 🔧 Development Workflow

### 1. Rust-Code ändern
```bash
cd spotcp-core
# Editiere Dateien...
cargo build --release
cargo run --bin generate-bindings -- generate \
    --library target/release/libspotcp_core.dylib \
    --language swift \
    --out-dir ../spotCP-app/spotCP/Generated
```

### 2. Swift-Code ändern
```bash
# Editiere SwiftUI-Dateien...
cd spotCP-app
xcodebuild clean build -project spotCP.xcodeproj -scheme spotCP
```

### 3. Neu kompilieren und starten
```bash
./scripts/build-and-run.sh
```

## 🐛 Troubleshooting

### Build-Fehler: "Cannot find libspotcp_core"

```bash
cd spotcp-core
cargo clean
cargo build --release
```

### Build-Fehler: "Module 'spotcp' not found"

```bash
cd spotcp-core
cargo run --bin generate-bindings -- generate \
    --library target/release/libspotcp_core.dylib \
    --language swift \
    --out-dir ../spotCP-app/spotCP/Generated
```

### Code Signing Fehler

Falls du einen Code Signing Fehler bekommst:

1. Öffne **einmalig** Xcode:
   ```bash
   open spotCP-app/spotCP.xcodeproj
   ```

2. Gehe zu Signing & Capabilities
3. Aktiviere "Automatically manage signing"
4. Wähle dein Team

Danach kannst du wieder alles von der Kommandozeile machen.

### App startet nicht

Überprüfe den Build-Pfad:
```bash
ls -la spotCP-app/build/Debug/
```

Falls die App dort nicht ist:
```bash
cd spotCP-app
xcodebuild -showBuildSettings -project spotCP.xcodeproj -scheme spotCP | grep BUILD_DIR
```

## 📊 Logs anzeigen

### App-Logs live anzeigen
```bash
log stream --predicate 'process == "spotCP"' --level debug
```

### Nur Fehler
```bash
log stream --predicate 'process == "spotCP"' --level error
```

## 🧹 Aufräumen

### Build-Artefakte löschen
```bash
# Rust
cd spotcp-core && cargo clean

# Swift
cd spotCP-app && xcodebuild clean
```

### Docker aufräumen
```bash
docker-compose down -v
```

### Alles neu bauen
```bash
cd spotcp-core && cargo clean
cd ../spotCP-app && xcodebuild clean
cd ..
./scripts/build-and-run.sh
```

## 💡 Tipps

- **Terminal-Tab 1**: App-Logs
  ```bash
  log stream --predicate 'process == "spotCP"' --level debug
  ```

- **Terminal-Tab 2**: Docker-Logs
  ```bash
  docker-compose logs -f
  ```

- **Terminal-Tab 3**: Development
  ```bash
  # Code editieren und neu bauen
  ./scripts/build-and-run.sh
  ```

## 🎯 Nur Build (kein Run)

Falls du die App nicht automatisch starten möchtest:

```bash
cd spotCP-app
xcodebuild build -project spotCP.xcodeproj -scheme spotCP -configuration Debug
echo "Build erfolgreich! App unter: build/Debug/spotCP.app"
```

---

**Vollständige Dokumentation:** Siehe [README.md](README.md)
