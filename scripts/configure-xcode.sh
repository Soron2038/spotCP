#!/bin/bash
set -e

echo "🔧 Xcode-Projekt automatisch konfigurieren..."
echo ""

PROJECT_DIR="/Users/witt/Developer/spotCP"
XCODE_PROJECT="$PROJECT_DIR/spotCP-app/spotCP.xcodeproj"
PBXPROJ="$XCODE_PROJECT/project.pbxproj"

# Backup erstellen
cp "$PBXPROJ" "$PBXPROJ.backup"

# PlistBuddy verwenden für Xcode Build Settings
# Bridging Header setzen
/usr/libexec/PlistBuddy -c "Set :objects:AA0000210000000000000001:buildSettings:SWIFT_OBJC_BRIDGING_HEADER spotCP/spotCP-Bridging-Header.h" "$PBXPROJ" 2>/dev/null || \
/usr/libexec/PlistBuddy -c "Add :objects:AA0000210000000000000001:buildSettings:SWIFT_OBJC_BRIDGING_HEADER string spotCP/spotCP-Bridging-Header.h" "$PBXPROJ"

# Library Search Paths setzen
/usr/libexec/PlistBuddy -c "Set :objects:AA0000210000000000000001:buildSettings:LIBRARY_SEARCH_PATHS '\$(inherited) \$(PROJECT_DIR)/../spotcp-core/target/release'" "$PBXPROJ" 2>/dev/null || \
/usr/libexec/PlistBuddy -c "Add :objects:AA0000210000000000000001:buildSettings:LIBRARY_SEARCH_PATHS string '\$(inherited) \$(PROJECT_DIR)/../spotcp-core/target/release'" "$PBXPROJ"

# Auch für Release-Build
/usr/libexec/PlistBuddy -c "Set :objects:AA0000220000000000000001:buildSettings:SWIFT_OBJC_BRIDGING_HEADER spotCP/spotCP-Bridging-Header.h" "$PBXPROJ" 2>/dev/null || \
/usr/libexec/PlistBuddy -c "Add :objects:AA0000220000000000000001:buildSettings:SWIFT_OBJC_BRIDGING_HEADER string spotCP/spotCP-Bridging-Header.h" "$PBXPROJ"

/usr/libexec/PlistBuddy -c "Set :objects:AA0000220000000000000001:buildSettings:LIBRARY_SEARCH_PATHS '\$(inherited) \$(PROJECT_DIR)/../spotcp-core/target/release'" "$PBXPROJ" 2>/dev/null || \
/usr/libexec/PlistBuddy -c "Add :objects:AA0000220000000000000001:buildSettings:LIBRARY_SEARCH_PATHS string '\$(inherited) \$(PROJECT_DIR)/../spotcp-core/target/release'" "$PBXPROJ"

echo "✅ Xcode Build Settings konfiguriert"
echo ""
echo "Konfigurierte Einstellungen:"
echo "  - Bridging Header: spotCP/spotCP-Bridging-Header.h"
echo "  - Library Search Paths: \$(PROJECT_DIR)/../spotcp-core/target/release"
echo ""
echo "Backup erstellt unter: $PBXPROJ.backup"
