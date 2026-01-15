#!/bin/bash
set -e

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "🚀 spotCP Quickstart Setup"
echo "=========================="
echo ""

# Check if Rust is installed
if ! command -v cargo &> /dev/null; then
    echo "❌ Rust ist nicht installiert."
    echo "   Bitte führe aus: curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh"
    exit 1
fi

echo "✅ Rust gefunden: $(cargo --version)"

# Check if Docker is installed (optional)
if command -v docker &> /dev/null; then
    echo "✅ Docker gefunden: $(docker --version)"
    DOCKER_AVAILABLE=true
else
    echo "⚠️  Docker nicht gefunden (optional für Tests)"
    DOCKER_AVAILABLE=false
fi

echo ""
echo "📦 Schritt 1: Rust-Library kompilieren..."
cd spotcp-core
cargo build --release
cd ..
echo "✅ Rust-Library kompiliert"

echo ""
echo "🔗 Schritt 2: Swift-Bindings generieren..."
cd spotcp-core
cargo run --bin generate-bindings -- generate \
    --library target/release/libspotcp_core.dylib \
    --language swift \
    --out-dir ../spotCP-app/spotCP/Generated
cd ..
echo "✅ Swift-Bindings generiert"

echo ""
echo "🔑 Schritt 3: Test-SSH-Keys einrichten..."
if [ ! -f "$HOME/.ssh/spotcp_test_key" ]; then
    cp test-keys/id_ed25519 "$HOME/.ssh/spotcp_test_key"
    chmod 600 "$HOME/.ssh/spotcp_test_key"
    echo "✅ Test-Key nach ~/.ssh kopiert"
else
    echo "✅ Test-Key bereits vorhanden"
fi

if [ "$DOCKER_AVAILABLE" = true ]; then
    echo ""
    echo "🐳 Schritt 4: Docker SFTP-Test-Server starten..."
    docker-compose up -d
    echo "✅ Test-Server läuft auf localhost:2222"
    echo ""
    echo "   Test-Verbindung:"
    echo "   sftp -i ~/.ssh/spotcp_test_key -P 2222 testuser@localhost"
fi

echo ""
echo "🎉 Setup abgeschlossen!"
echo ""
echo "Möchtest du die App jetzt kompilieren und starten? (j/n)"
read -r response

if [[ "$response" =~ ^[Jj]$ ]]; then
    echo ""
    echo "🚀 Starte Build & Run..."
    "$PROJECT_DIR/scripts/build-and-run.sh"
else
    echo ""
    echo "Nächste Schritte:"
    echo ""
    echo "🔨 App kompilieren und starten:"
    echo "   ./scripts/build-and-run.sh"
    echo ""
    echo "Oder manuell mit Xcode:"
    echo "   open spotCP-app/spotCP.xcodeproj"
    echo ""
    echo "📚 Weitere Informationen:"
    echo "   - README.md: Vollständige Dokumentation"
    echo "   - XCODE_SETUP.md: Xcode-Konfiguration (falls nötig)"
    echo "   - WARP.md: Entwickler-Referenz"
fi
