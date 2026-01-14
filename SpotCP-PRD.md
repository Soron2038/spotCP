# spotCP — Product Requirements Document

## 1. Overview

### 1.1 Problem Statement

Bestehende SFTP-Clients (Cyberduck, Transmit, FileZilla) sind funktionsüberladen und erfordern viele Klicks für einfache Dateiübertragungen. Entwickler und Power-User, die regelmäßig Dateien auf Remote-Server übertragen, benötigen einen schnellen, keyboard-zentrierten Workflow ohne visuelle Ablenkung.

### 1.2 Vision

spotCP ist ein ultraminimalistischer SFTP/SCP-Client für macOS, der wie Spotlight funktioniert: Ein Hotkey öffnet ein schwebendes Overlay, der User tippt die Verbindung, navigiert per Tastatur durch Remote-Dateien und überträgt Dateien mit einem Shortcut oder per Drag&Drop. Keine Menüleisten, keine Sidebars, keine Toolbars — nur das Wesentliche.

### 1.3 Target Audience

**Primär:** Entwickler, Systemadministratoren und Power-User auf macOS, die regelmäßig Dateien auf Remote-Server übertragen und einen schnellen, keyboard-driven Workflow bevorzugen.

**Charakteristika:**

- Technisch versiert (kennt SSH, SFTP-Konzepte)
- Nutzt bereits Spotlight, Alfred oder Raycast
- Bevorzugt Tastatur über Maus
- Schätzt minimalistisches Design

## 2. Goals & Non-Goals

### 2.1 Goals

- **P0:** Verbindung zu SFTP-Servern via `user@host` Eingabe herstellen
- **P0:** SSH-Key-Authentifizierung (aus ~/.ssh) mit Passwort-Fallback
- **P0:** Passwörter sicher in macOS Keychain speichern
- **P0:** Remote-Dateisystem navigieren (Ordner öffnen, zurück navigieren)
- **P0:** Dateien und Ordner (rekursiv) downloaden
- **P0:** Dateien und Ordner (rekursiv) uploaden
- **P0:** Keyboard-Shortcuts für alle Operationen
- **P0:** Drag&Drop Support (rein und raus)
- **P1:** Autocomplete für bereits verwendete Verbindungen
- **P1:** Berechtigungen von Dateien/Ordnern anzeigen
- **P1:** Globaler Hotkey zum Ein-/Ausblenden
- **P1:** Settings: Light/Dark/System Mode
- **P2:** Fortschrittsanzeige für Transfers

### 2.2 Non-Goals

- **Kein** Löschen von Remote-Dateien
- **Kein** Umbenennen von Remote-Dateien
- **Kein** Ändern von Berechtigungen
- **Keine** gleichzeitigen Mehrfachverbindungen
- **Kein** integrierter Texteditor
- **Keine** Synchronisierungsfunktion
- **Kein** FTP-Support (nur SFTP/SCP)
- **Keine** Bookmark-Verwaltung mit Ordnern/Tags

## 3. User Flows

### 3.1 Primary Flow: Verbindung herstellen und Datei downloaden

1. User drückt globalen Hotkey (z.B. `⌘⇧S`)
2. spotCP-Overlay erscheint zentriert auf dem Bildschirm
3. Cursor blinkt in der Verbindungsbar
4. User beginnt zu tippen: `dev@`
5. Autocomplete zeigt passende bisherige Verbindungen: `dev@server1.example.com`, `dev@server2.example.com`
6. User wählt mit `↓` und bestätigt mit `↵` (oder tippt komplett aus)
7. System prüft auf SSH-Key in ~/.ssh für diesen Host
8. Falls Key gefunden: Verbindung wird hergestellt
9. Falls kein Key: Passwort-Dialog erscheint, User gibt Passwort ein
10. System speichert Passwort in Keychain (nach erfolgreicher Verbindung)
11. Datei-Browser klappt sanft unterhalb der Verbindungsbar auf
12. User navigiert mit `↑↓` durch Dateien, `↵` öffnet Ordner, `⌫` geht zurück
13. User markiert Datei und drückt `⌘D` (Download)
14. Save-Dialog erscheint, User wählt lokalen Speicherort
15. Datei wird übertragen, kurze Bestätigung erscheint
16. User drückt `Esc` oder Hotkey erneut — Overlay verschwindet

### 3.2 Secondary Flows

#### 3.2.1 Upload via Keyboard

1. User navigiert zum Zielordner auf Remote
2. User drückt `⌘U` (Upload)
3. Datei-Picker erscheint
4. User wählt lokale Datei(en)/Ordner
5. Transfer startet, Fortschritt wird angezeigt

#### 3.2.2 Upload via Drag&Drop

1. User hat spotCP offen und sieht Remote-Verzeichnis
2. User zieht Datei(en) aus Finder in den Datei-Browser
3. Drop-Zone wird visuell hervorgehoben
4. User lässt los — Transfer startet

#### 3.2.3 Download via Drag&Drop

1. User markiert Datei(en) im Remote-Browser
2. User zieht sie aus dem Fenster in Finder oder Desktop
3. Transfer startet, Datei erscheint am Zielort

#### 3.2.4 Berechtigungen anzeigen

1. User markiert Datei oder Ordner
2. User drückt `⌘I` (Info)
3. Kleines Popover zeigt: Typ, Größe, Berechtigungen (rwxr-xr-x), Owner, Group, Änderungsdatum
4. `Esc` oder Klick außerhalb schließt Popover

#### 3.2.5 Verbindung trennen

1. User drückt `⌘W` oder navigiert zur Verbindungsbar und löscht Inhalt
2. Datei-Browser klappt zu (animiert)
3. Verbindung wird getrennt
4. Verbindungsbar ist bereit für neue Eingabe

### 3.3 Edge Cases & Error Handling

| Szenario | Verhalten |
|----------|-----------|
| Verbindung fehlgeschlagen | Shake-Animation der Verbindungsbar, Fehlermeldung inline ("Connection refused" / "Auth failed") |
| SSH-Key mit Passphrase | Passphrase-Dialog, Option "In Keychain speichern" |
| Verbindung unterbrochen während Transfer | Transfer abbrechen, Fehlermeldung, Option "Erneut versuchen" |
| Keine Berechtigung für Ordner | Ordner ausgegraut, Hinweis bei Zugriff |
| Sehr lange Dateiliste | Virtualisiertes Scrolling, max. 100 Items initial laden, bei Scroll nachladen |
| Ungültige Eingabe (kein @) | Kein Autocomplete, bei Enter Hinweis "Format: user@host" |
| Hotkey-Konflikt | Settings zeigen Konfliktwarnung, User kann Hotkey ändern |

## 4. Functional Requirements

### 4.1 Core Features

#### Feature: Verbindungsbar mit Autocomplete

- **Description:** Textfeld im Spotlight-Stil für Verbindungseingabe mit Autocomplete aus History
- **User Story:** Als User möchte ich schnell eine Verbindung eingeben und aus meiner History auswählen können, um Zeit zu sparen.
- **Acceptance Criteria:**
  - [ ] Eingabefeld akzeptiert Format `user@host` und `user@host:port`
  - [ ] Autocomplete erscheint nach 1+ Zeichen mit max. 300ms Verzögerung
  - [ ] History speichert letzte 50 erfolgreiche Verbindungen
  - [ ] Navigation durch Vorschläge mit `↑↓`, Auswahl mit `↵`
  - [ ] `Esc` schließt Autocomplete-Liste

#### Feature: SSH-Key & Passwort-Authentifizierung

- **Description:** Automatische SSH-Key-Erkennung mit Passwort-Fallback und Keychain-Integration
- **User Story:** Als User möchte ich mich ohne manuelle Key-Konfiguration verbinden und mein Passwort nicht jedes Mal eingeben müssen.
- **Acceptance Criteria:**
  - [ ] System durchsucht ~/.ssh nach passenden Keys (id_rsa, id_ed25519, etc.)
  - [ ] Bei Key mit Passphrase: Passphrase-Abfrage mit Keychain-Option
  - [ ] Ohne Key: Passwort-Dialog erscheint
  - [ ] Passwort wird nach erfolgreicher Verbindung in Keychain gespeichert
  - [ ] Bei gespeichertem Passwort: Automatische Authentifizierung

#### Feature: Datei-Browser

- **Description:** Spotlight-artiges Datei-Listing mit Keyboard-Navigation
- **User Story:** Als User möchte ich schnell durch Remote-Dateien navigieren können, primär per Tastatur.
- **Acceptance Criteria:**
  - [ ] Zeigt Dateien und Ordner mit Icon, Name, Größe, Änderungsdatum
  - [ ] Ordner sind visuell unterscheidbar (Ordner-Icon)
  - [ ] `↑↓` navigiert durch Liste
  - [ ] `↵` auf Ordner öffnet diesen
  - [ ] `⌫` oder `⌘↑` navigiert zum übergeordneten Ordner
  - [ ] Versteckte Dateien (.) standardmäßig ausgeblendet, toggle mit `⌘⇧.`
  - [ ] Schnellsuche: Tippen filtert aktuelle Liste

#### Feature: Download

- **Description:** Dateien und Ordner (rekursiv) vom Remote-Server herunterladen
- **User Story:** Als User möchte ich Dateien und ganze Ordner mit einem Shortcut oder per Drag&Drop herunterladen.
- **Acceptance Criteria:**
  - [ ] `⌘D` auf markierter Datei/Ordner öffnet Save-Dialog
  - [ ] Ordner werden rekursiv heruntergeladen
  - [ ] Drag aus dem Browser startet Download zum Drop-Ziel
  - [ ] Mehrfachauswahl mit `⇧↑↓` oder `⌘Click`
  - [ ] Fortschrittsanzeige für laufende Transfers

#### Feature: Upload

- **Description:** Lokale Dateien und Ordner auf den Remote-Server hochladen
- **User Story:** Als User möchte ich Dateien und Ordner per Shortcut oder Drag&Drop hochladen.
- **Acceptance Criteria:**
  - [ ] `⌘U` öffnet Datei-Picker für Upload
  - [ ] Drag&Drop in den Browser startet Upload
  - [ ] Ordner werden rekursiv hochgeladen
  - [ ] Überschreiben-Dialog bei existierenden Dateien
  - [ ] Fortschrittsanzeige für laufende Transfers

#### Feature: Berechtigungen anzeigen

- **Description:** Info-Popover mit Datei-/Ordner-Metadaten
- **User Story:** Als User möchte ich schnell die Berechtigungen einer Datei sehen können.
- **Acceptance Criteria:**
  - [ ] `⌘I` zeigt Popover mit: Typ, Größe, Berechtigungen (symbolic: rwxr-xr-x), Owner, Group, Änderungsdatum
  - [ ] Popover schließt mit `Esc` oder Klick außerhalb
  - [ ] Keine Editiermöglichkeit

#### Feature: Globaler Hotkey

- **Description:** Systemweiter Shortcut zum Ein-/Ausblenden der App
- **User Story:** Als User möchte ich spotCP von überall mit einem Tastendruck öffnen.
- **Acceptance Criteria:**
  - [ ] Standard-Hotkey: `⌘⇧S` (konfigurierbar)
  - [ ] Öffnet App wenn geschlossen, bringt in Vordergrund wenn im Hintergrund
  - [ ] Erneuter Druck versteckt App (Toggle)
  - [ ] Konfliktwarnung wenn Hotkey bereits belegt

#### Feature: Settings

- **Description:** Minimaler Einstellungsbereich
- **User Story:** Als User möchte ich das Erscheinungsbild und den Hotkey anpassen können.
- **Acceptance Criteria:**
  - [ ] Zugang via `⌘,` oder kleines Zahnrad-Icon
  - [ ] Appearance: Light / Dark / System (Dropdown)
  - [ ] Global Hotkey: Aufnahme-Feld für neuen Shortcut
  - [ ] Default Download Location: Ordner-Picker
  - [ ] Änderungen werden sofort angewandt

### 4.2 Future Considerations

- Mehrere gleichzeitige Verbindungen (Tabs)
- Bookmark-Management mit Gruppen
- Transfer-Queue mit Pause/Resume
- Datei-Preview (Text, Bilder)
- Integration mit Finder-Erweiterung

## 5. Data Model

### 5.1 Entities

#### ConnectionHistory

| Field | Type | Constraints | Description |
|-------|------|-------------|-------------|
| id | UUID | PK | Unique identifier |
| connection_string | String | NOT NULL, UNIQUE | Format: user@host oder user@host:port |
| last_used | DateTime | NOT NULL | Letzter erfolgreicher Verbindungszeitpunkt |
| use_count | Integer | NOT NULL, DEFAULT 1 | Anzahl erfolgreicher Verbindungen |
| created_at | DateTime | NOT NULL | Erster Verbindungszeitpunkt |

#### AppSettings

| Field | Type | Constraints | Description |
|-------|------|-------------|-------------|
| id | Integer | PK, DEFAULT 1 | Singleton-Row |
| appearance_mode | String | NOT NULL, DEFAULT 'system' | 'light', 'dark', oder 'system' |
| global_hotkey | String | NOT NULL, DEFAULT '⌘⇧S' | Kodierter Hotkey-String |
| default_download_path | String | NULL | Pfad oder NULL für System-Default |
| show_hidden_files | Boolean | NOT NULL, DEFAULT false | Versteckte Dateien anzeigen |

### 5.2 Relationships

Keine Beziehungen zwischen Entities — beide sind unabhängig.

### 5.3 Database Schema

```sql
-- SQLite Schema für lokale Persistenz

CREATE TABLE connection_history (
    id TEXT PRIMARY KEY DEFAULT (lower(hex(randomblob(16)))),
    connection_string TEXT NOT NULL UNIQUE,
    last_used TEXT NOT NULL DEFAULT (datetime('now')),
    use_count INTEGER NOT NULL DEFAULT 1,
    created_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE INDEX idx_connection_history_last_used ON connection_history(last_used DESC);
CREATE INDEX idx_connection_history_use_count ON connection_history(use_count DESC);

CREATE TABLE app_settings (
    id INTEGER PRIMARY KEY CHECK (id = 1),
    appearance_mode TEXT NOT NULL DEFAULT 'system' CHECK (appearance_mode IN ('light', 'dark', 'system')),
    global_hotkey TEXT NOT NULL DEFAULT '⌘⇧S',
    default_download_path TEXT,
    show_hidden_files INTEGER NOT NULL DEFAULT 0
);

-- Singleton-Row initialisieren
INSERT INTO app_settings (id) VALUES (1);
```

## 6. Technical Specification

### 6.1 Technology Stack

- **Platform:** macOS 13.0+ (Ventura)
- **Frontend Language:** Swift 5.9+
- **Frontend Framework:** SwiftUI
- **Backend Language:** Rust (stable)
- **SFTP Library:** `ssh2` crate (libssh2 bindings) oder `russh` (pure Rust)
- **Swift-Rust Bridge:** `swift-bridge` oder UniFFI
- **Database:** SQLite via `rusqlite` (Rust) oder SwiftData/GRDB (Swift)
- **Keychain:** macOS Security Framework

### 6.2 Architecture Overview

```
┌─────────────────────────────────────────────────────────────┐
│                      SwiftUI Frontend                       │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────────────┐  │
│  │ ConnectionBar│  │ FileBrowser │  │ SettingsView       │  │
│  └──────┬──────┘  └──────┬──────┘  └──────────┬──────────┘  │
│         │                │                     │             │
│  ┌──────┴────────────────┴─────────────────────┴──────────┐  │
│  │                    AppState (ObservableObject)         │  │
│  └────────────────────────────┬───────────────────────────┘  │
└───────────────────────────────┼─────────────────────────────┘
                                │
                    ┌───────────┴───────────┐
                    │   Swift-Rust Bridge   │
                    │   (UniFFI / C-ABI)    │
                    └───────────┬───────────┘
                                │
┌───────────────────────────────┼─────────────────────────────┐
│                         Rust Core                           │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────────────┐  │
│  │ SFTPClient  │  │ AuthManager │  │ TransferManager     │  │
│  │ (ssh2/russh)│  │ (Keys,Pass) │  │ (Up/Download Queue) │  │
│  └─────────────┘  └─────────────┘  └─────────────────────┘  │
│  ┌─────────────┐  ┌─────────────────────────────────────┐   │
│  │ DataStore   │  │ KeychainBridge (Security Framework) │   │
│  │ (rusqlite)  │  └─────────────────────────────────────┘   │
│  └─────────────┘                                            │
└─────────────────────────────────────────────────────────────┘
```

**Komponenten:**

- **SwiftUI Frontend:** Alle UI-Komponenten, Keyboard-Handling, Drag&Drop
- **AppState:** Zentraler State-Container, kommuniziert mit Rust via async Calls
- **Swift-Rust Bridge:** UniFFI generiert Swift-Bindings aus Rust-Definitionen
- **Rust Core:**
  - `SFTPClient`: Verbindungsmanagement, Verzeichnis-Listing, Dateioperationen
  - `AuthManager`: SSH-Key-Discovery, Passwort-Handling
  - `TransferManager`: Async Upload/Download mit Progress-Callbacks
  - `DataStore`: SQLite für History und Settings
  - `KeychainBridge`: Sichere Credential-Speicherung

### 6.3 Rust-Swift Interface (UniFFI)

```rust
// Rust UDL Definition (vereinfacht)

namespace spotCP {
    // Connection
    [Throws=SftpError]
    SftpSession connect(string connection_string, AuthMethod auth);
    
    // Directory operations
    [Throws=SftpError]
    sequence<RemoteEntry> list_directory(SftpSession session, string path);
    
    // Transfer operations
    [Throws=SftpError]
    void download(SftpSession session, string remote_path, string local_path, ProgressCallback callback);
    
    [Throws=SftpError]
    void upload(SftpSession session, string local_path, string remote_path, ProgressCallback callback);
    
    // File info
    [Throws=SftpError]
    FileInfo get_file_info(SftpSession session, string path);
};

dictionary RemoteEntry {
    string name;
    EntryType entry_type;
    u64 size;
    string permissions;
    i64 modified_at;
};

enum EntryType {
    "File",
    "Directory",
    "Symlink",
};

dictionary FileInfo {
    string name;
    EntryType entry_type;
    u64 size;
    string permissions;  // "rwxr-xr-x"
    string owner;
    string group;
    i64 modified_at;
};

callback interface ProgressCallback {
    void on_progress(u64 transferred, u64 total);
};
```

### 6.4 Security Considerations

- **SSH-Keys:** Nur lesen, niemals modifizieren oder kopieren
- **Passphrasen/Passwörter:** Niemals im Klartext speichern, nur via Keychain
- **Keychain Access:** Mit App-spezifischem Service-Namen (`com.spotCP.credentials`)
- **Memory:** Passwörter nach Verwendung aus Memory clearen (Rust: `zeroize` crate)
- **Sandbox:** App sollte Sandbox-kompatibel sein mit Network- und File-Entitlements
- **Code Signing:** Notarization für Gatekeeper-Kompatibilität

### 6.5 Performance Requirements

| Metrik | Zielwert |
|--------|----------|
| App-Start bis Hotkey-Ready | < 500ms |
| Overlay-Erscheinen nach Hotkey | < 100ms |
| Verbindungsaufbau | < 3s (netzwerkabhängig) |
| Directory-Listing (100 Einträge) | < 500ms |
| Autocomplete-Latenz | < 100ms |
| Transfer-Geschwindigkeit | ≥ 90% der verfügbaren Bandbreite |

## 7. Visual Design

### 7.1 Design Philosophy

spotCP folgt dem Spotlight/Raycast-Paradigma: Ein schwebendes, fokussiertes Interface das erscheint wenn gebraucht und verschwindet wenn nicht. Keine Chrome, keine Ablenkung — nur die aktuelle Aufgabe.

**Prinzipien:**

- **Transient:** Das Fenster ist temporär, nicht persistent
- **Focused:** Eine Aufgabe zur Zeit, kein Multitasking-UI
- **Native:** Fühlt sich an wie Teil von macOS, nicht wie Fremd-App
- **Keyboard-first:** Jede Aktion ist ohne Maus erreichbar

### 7.2 Style Guidelines

- **Color Palette:** Keine eigenen Farben — vollständig systemdefiniert via NSVisualEffectView
  - Background: `.hudWindow` Material mit Vibrancy
  - Text: `NSColor.labelColor` / `NSColor.secondaryLabelColor`
  - Selection: `NSColor.selectedContentBackgroundColor`
  - Accent: System Accent Color

- **Typography:**
  - Verbindungsbar: SF Pro Text, 18pt, Regular
  - Dateiliste Primary: SF Pro Text, 13pt, Regular
  - Dateiliste Secondary (Größe, Datum): SF Pro Text, 11pt, Regular, Secondary Color
  - Keine custom Fonts

- **Spacing & Layout:**
  - Fensterbreite: 680pt (wie Spotlight)
  - Verbindungsbar Höhe: 52pt
  - Dateiliste Zeilenhöhe: 36pt
  - Innenabstand: 12pt horizontal, 8pt vertikal
  - Eckenradius: 10pt (Fenster), 6pt (Eingabefeld)

- **Iconography:**
  - SF Symbols ausschließlich
  - Datei: `doc`
  - Ordner: `folder`
  - Symlink: `arrow.triangle.turn.up.right.diamond`
  - Download: `arrow.down.circle`
  - Upload: `arrow.up.circle`
  - Settings: `gearshape`

### 7.3 Platform Guidelines

Vollständige Konformität mit Apple Human Interface Guidelines für macOS:

- NSVisualEffectView für Materialien
- SF Symbols für Icons
- System Colors für alle Farbwerte
- Standard Keyboard Shortcuts wo möglich (⌘W, ⌘,, etc.)
- Native Dialoge (NSSavePanel, NSOpenPanel)

### 7.4 Component Specifications

#### Overlay Window

- Zentriert auf aktivem Bildschirm
- Kein Title Bar, keine Traffic Lights
- Schatten: Standard HUD-Shadow
- Level: `.floating`
- Keine Resize-Möglichkeit

#### Verbindungsbar

- Volle Breite minus Padding
- SF Symbol `network` links
- Placeholder: "<user@server.example.com>"
- Autocomplete-Liste direkt darunter (keine Lücke)

#### Autocomplete-Liste

- Max. 5 sichtbare Einträge
- Aktuelle Auswahl: Highlight-Hintergrund
- Rechts: "Last used" Timestamp in Secondary Color

#### Datei-Browser

- Erscheint unterhalb der Verbindungsbar
- Max-Höhe: 400pt, dann Scrolling
- Breadcrumb-Pfad oben: `/home/user/path`
- Zeile: Icon (20pt) | Name | Größe | Datum

#### Info-Popover

- Erscheint neben markiertem Item
- Arrow zeigt auf Item
- Monospace für Permissions-String

### 7.5 Animations & Transitions

| Aktion | Animation | Dauer | Easing |
|--------|-----------|-------|--------|
| Overlay erscheinen | Fade + Scale (0.95→1.0) | 150ms | easeOut |
| Overlay verschwinden | Fade + Scale (1.0→0.95) | 120ms | easeIn |
| Datei-Browser aufklappen | Height expand | 200ms | easeInOut (spring) |
| Datei-Browser zuklappen | Height collapse | 150ms | easeIn |
| Zeilen-Highlight | Background color | 80ms | linear |
| Verbindungsfehler | Shake (horizontal, 3x) | 300ms | easeInOut |
| Autocomplete erscheinen | Fade + Slide down | 120ms | easeOut |

Alle Animationen: Subtle, nicht verspielt. `CASpringAnimation` mit niedriger Bounce-Rate bevorzugt.

### 7.6 Dark/Light Mode

- **System (Default):** Folgt `NSApp.effectiveAppearance`
- **Light:** Force `.aqua`
- **Dark:** Force `.darkAqua`

Vibrancy-Materialien adaptieren automatisch. Keine manuellen Farbanpassungen nötig.

### 7.7 Reference Designs

- **Spotlight (macOS):** Primäre Referenz für Form, Materialien, Animationen
- **Raycast:** Referenz für Erweiterbarkeit des Listings (Datei-Browser-Teil)
- **Transmit 5:** Referenz für Datei-Browser-Informationsdichte (als Kontrast — weniger ist mehr)

## 8. Implementation Roadmap

### 8.1 Phase 1: Foundation (MVP Core)

- [ ] Projekt-Setup: SwiftUI App + Rust Library mit UniFFI
- [ ] Rust: Grundlegende SFTP-Verbindung mit `ssh2` crate
- [ ] Rust: Directory Listing implementieren
- [ ] Rust: SSH-Key-Discovery (~/.ssh)
- [ ] Swift: Overlay-Fenster mit Vibrancy
- [ ] Swift: Verbindungsbar UI
- [ ] Swift: Basis Datei-Browser (Liste, Navigation)
- [ ] Integration: Swift ↔ Rust Calls funktionsfähig
- [ ] Test: Manuelle Verbindung und Navigation funktioniert

### 8.2 Phase 2: Core Functionality

- [ ] Rust: Passwort-Authentifizierung
- [ ] Rust: Keychain-Integration (speichern/laden)
- [ ] Rust: Datei-Download (einzeln)
- [ ] Rust: Ordner-Download (rekursiv)
- [ ] Rust: Datei-Upload (einzeln)
- [ ] Rust: Ordner-Upload (rekursiv)
- [ ] Swift: Download-Shortcut + Save-Dialog
- [ ] Swift: Upload-Shortcut + Open-Dialog
- [ ] Swift: Progress-Anzeige
- [ ] Swift: Drag&Drop (rein und raus)
- [ ] Test: Alle Transfer-Operationen funktionieren

### 8.3 Phase 3: Polish & UX

- [ ] Rust: SQLite für Connection History
- [ ] Swift: Autocomplete für Verbindungen
- [ ] Swift: Globaler Hotkey (mit Konflikt-Handling)
- [ ] Swift: Settings-View
- [ ] Swift: Info-Popover für Berechtigungen
- [ ] Swift: Versteckte Dateien Toggle
- [ ] Swift: Alle Animationen implementieren
- [ ] Swift: Mehrfachauswahl in Liste
- [ ] Swift: Error-States und Shake-Animation
- [ ] Polish: Performance-Optimierung
- [ ] Polish: Memory-Cleanup für Credentials

### 8.4 Phase 4: Release Preparation

- [ ] Code Signing & Notarization
- [ ] Sandbox-Entitlements konfigurieren
- [ ] App Icon Design
- [ ] Erste Testflight/Beta-Version
- [ ] Bug Fixes aus Beta-Feedback
- [ ] Release 1.0

## 9. Open Questions

1. **Rust SFTP Library:** `ssh2` (libssh2 bindings, bewährt) vs. `russh` (pure Rust, moderner) — Performance-Tests nötig?
2. **Swift-Rust Bridge:** UniFFI vs. `swift-bridge` vs. manuelles C-ABI — Welches bietet beste Ergonomie für Callbacks?
3. **Hotkey-Bibliothek:** `HotKey` (Swift Package) vs. eigene Implementation mit Carbon APIs?
4. **Known Hosts Handling:** Strikt prüfen (SSH-Standard) oder beim ersten Mal auto-akzeptieren mit Warnung?
5. **App Distribution:** Mac App Store (Sandbox-Einschränkungen) vs. Direct Download (mehr Freiheit)?

---

*Generated on: 2025-01-10*
