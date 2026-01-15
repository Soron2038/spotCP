#!/bin/bash
set -e

echo "📝 Füge Swift-Dateien zum Xcode-Projekt hinzu..."

cd /Users/witt/Developer/spotCP/spotCP-app

# Verwende Xcode zum Hinzufügen der Dateien
# Dies ist einfacher als die .pbxproj manuell zu bearbeiten

# Erstelle ein temporary Ruby-Script das xcodeproj gem verwendet
cat > /tmp/add_files.rb << 'RUBY_SCRIPT'
require 'xcodeproj'

project_path = '/Users/witt/Developer/spotCP/spotCP-app/spotCP.xcodeproj'
project = Xcodeproj::Project.open(project_path)

# Finde das Target
target = project.targets.first

# Finde die spotCP Group
main_group = project.main_group.find_subpath('spotCP')

# Neue Dateien hinzufügen
files_to_add = [
  'spotCP/AppState.swift',
  'spotCP/ConnectionBar.swift',
  'spotCP/FileBrowser.swift',
  'spotCP/Generated/spotcp.swift'
]

files_to_add.each do |file_path|
  file_ref = main_group.new_file(file_path)
  target.add_file_references([file_ref])
end

project.save
puts "✅ Dateien hinzugefügt"
RUBY_SCRIPT

# Versuche Ruby-Script auszuführen
if command -v gem &> /dev/null; then
    gem install xcodeproj 2>/dev/null || true
    ruby /tmp/add_files.rb 2>/dev/null || echo "⚠️  xcodeproj gem nicht verfügbar"
fi

rm -f /tmp/add_files.rb

echo "✅ Fertig"
