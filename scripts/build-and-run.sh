#!/bin/bash
set -e

echo "🏗️  spotCP - Kommandozeilen-Build & Run"
echo "======================================="
echo ""

PROJECT_DIR="/Users/witt/Developer/spotCP"
cd "$PROJECT_DIR"

# Schritt 1: Rust kompilieren
echo "📦 Schritt 1/4: Rust-Library kompilieren..."
cd spotcp-core
source "$HOME/.cargo/env"
cargo build --release
echo "✅ Rust-Library kompiliert"
echo ""

# Schritt 2: Swift-Bindings generieren
echo "🔗 Schritt 2/4: Swift-Bindings generieren..."
cargo run --bin generate-bindings -- generate \
    --library target/release/libspotcp_core.dylib \
    --language swift \
    --out-dir ../spotCP-app/spotCP/Generated
cd ..
echo "✅ Swift-Bindings generiert"
echo ""

# Schritt 3: Xcode-Projekt kompilieren
echo "🔨 Schritt 3/4: SwiftUI App kompilieren..."
cd spotCP-app

# Code Signing Team setzen (optional - falls nicht bereits gesetzt)
# Uncomment und ersetze mit deiner Team ID falls nötig:
# DEVELOPMENT_TEAM="YOUR_TEAM_ID"

xcodebuild clean -project spotCP.xcodeproj -scheme spotCP -configuration Debug
xcodebuild build -project spotCP.xcodeproj -scheme spotCP -configuration Debug

echo "✅ App kompiliert"
echo ""

# Schritt 4: App ausführen
echo "🚀 Schritt 4/4: App starten..."
echo ""

APP_PATH="build/Debug/spotCP.app"

if [ -d "$APP_PATH" ]; then
    open "$APP_PATH"
    echo "✅ App gestartet!"
    echo ""
    echo "💡 Tipps:"
    echo "   - Docker-Test-Server: docker-compose up -d"
    echo "   - Verbinde mit: testuser@localhost:2222"
    echo "   - Logs anzeigen: log stream --predicate 'process == \"spotCP\"'"
else
    echo "❌ App nicht gefunden unter: $APP_PATH"
    echo "   Build möglicherweise fehlgeschlagen. Überprüfe die Ausgabe oben."
    exit 1
fi
