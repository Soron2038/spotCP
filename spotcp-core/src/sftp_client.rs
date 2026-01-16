use crate::auth::{try_ssh_key_auth, try_ssh_key_auth_with_passphrase};
use crate::types::{EntryType, InnerSession, RemoteEntry, SftpError, SftpSession};
use std::io::Read;
use std::net::TcpStream;
use std::path::Path;
use std::sync::{Arc, Mutex};

/// Connects to an SFTP server using the provided connection string
/// Format: user@host or user@host:port
pub fn connect(connection_string: String) -> Result<std::sync::Arc<SftpSession>, SftpError> {
    let (username, host, port) = parse_connection_string(&connection_string)?;
    
    // Establish TCP connection
    let tcp = TcpStream::connect(format!("{}:{}", host, port))
        .map_err(|e| SftpError::ConnectionFailed(format!("Verbindung zu {}:{} fehlgeschlagen: {}", host, port, e)))?;
    
    // Create SSH session
    let mut session = ssh2::Session::new()
        .map_err(|e| SftpError::ConnectionFailed(format!("SSH-Session konnte nicht erstellt werden: {}", e)))?;
    
    session.set_tcp_stream(tcp);
    session.handshake()
        .map_err(|e| SftpError::ConnectionFailed(format!("SSH-Handshake fehlgeschlagen: {}", e)))?;
    
    // Try SSH key authentication
    // This may return KeyPassphraseRequired if an encrypted key is found
    let authenticated = try_ssh_key_auth(&session, &username)?;
    
    if !authenticated {
        return Err(SftpError::AuthenticationFailed(
            "Kein gültiger SSH-Schlüssel gefunden. Bitte Passwort eingeben.".to_string()
        ));
    }
    
    // Open SFTP channel
    let sftp = session.sftp()
        .map_err(|e| SftpError::ConnectionFailed(format!("SFTP-Kanal konnte nicht geöffnet werden: {}", e)))?;
    
    let inner = InnerSession {
        session,
        sftp,
    };
    
    Ok(std::sync::Arc::new(SftpSession {
        connection_string: connection_string.clone(),
        is_connected: true,
        inner: Arc::new(Mutex::new(Some(inner))),
    }))
}

/// Connects to an SFTP server using password authentication
pub fn connect_with_password(connection_string: String, password: String) -> Result<std::sync::Arc<SftpSession>, SftpError> {
    let (username, host, port) = parse_connection_string(&connection_string)?;
    
    // Establish TCP connection
    let tcp = TcpStream::connect(format!("{}:{}", host, port))
        .map_err(|e| SftpError::ConnectionFailed(format!("Verbindung zu {}:{} fehlgeschlagen: {}", host, port, e)))?;
    
    // Create SSH session
    let mut session = ssh2::Session::new()
        .map_err(|e| SftpError::ConnectionFailed(format!("SSH-Session konnte nicht erstellt werden: {}", e)))?;
    
    session.set_tcp_stream(tcp);
    session.handshake()
        .map_err(|e| SftpError::ConnectionFailed(format!("SSH-Handshake fehlgeschlagen: {}", e)))?;
    
    // Authenticate with password
    session.userauth_password(&username, &password)
        .map_err(|e| SftpError::AuthenticationFailed(format!("Passwort-Authentifizierung fehlgeschlagen: {}", e)))?;
    
    if !session.authenticated() {
        return Err(SftpError::AuthenticationFailed(
            "Falsches Passwort oder Benutzername.".to_string()
        ));
    }
    
    // Open SFTP channel
    let sftp = session.sftp()
        .map_err(|e| SftpError::ConnectionFailed(format!("SFTP-Kanal konnte nicht geöffnet werden: {}", e)))?;
    
    let inner = InnerSession {
        session,
        sftp,
    };
    
    Ok(std::sync::Arc::new(SftpSession {
        connection_string: connection_string.clone(),
        is_connected: true,
        inner: Arc::new(Mutex::new(Some(inner))),
    }))
}

/// Connects to an SFTP server using a specific SSH key with passphrase
pub fn connect_with_key_passphrase(
    connection_string: String,
    key_path: String,
    passphrase: String,
) -> Result<std::sync::Arc<SftpSession>, SftpError> {
    let (username, host, port) = parse_connection_string(&connection_string)?;
    
    // Establish TCP connection
    let tcp = TcpStream::connect(format!("{}:{}", host, port))
        .map_err(|e| SftpError::ConnectionFailed(format!("Verbindung zu {}:{} fehlgeschlagen: {}", host, port, e)))?;
    
    // Create SSH session
    let mut session = ssh2::Session::new()
        .map_err(|e| SftpError::ConnectionFailed(format!("SSH-Session konnte nicht erstellt werden: {}", e)))?;
    
    session.set_tcp_stream(tcp);
    session.handshake()
        .map_err(|e| SftpError::ConnectionFailed(format!("SSH-Handshake fehlgeschlagen: {}", e)))?;
    
    // Authenticate with SSH key + passphrase
    let authenticated = try_ssh_key_auth_with_passphrase(&session, &username, &key_path, &passphrase)?;
    
    if !authenticated {
        return Err(SftpError::AuthenticationFailed(
            "Schlüssel-Authentifizierung fehlgeschlagen.".to_string()
        ));
    }
    
    // Open SFTP channel
    let sftp = session.sftp()
        .map_err(|e| SftpError::ConnectionFailed(format!("SFTP-Kanal konnte nicht geöffnet werden: {}", e)))?;
    
    let inner = InnerSession {
        session,
        sftp,
    };
    
    Ok(std::sync::Arc::new(SftpSession {
        connection_string: connection_string.clone(),
        is_connected: true,
        inner: Arc::new(Mutex::new(Some(inner))),
    }))
}

/// Checks if we have SSH keys that might work for this connection
pub fn can_auth_with_key(connection_string: String) -> bool {
    use crate::auth::discover_ssh_keys;
    
    // Simply check if we have any SSH keys available
    !discover_ssh_keys().is_empty()
}

impl SftpSession {
    /// Lists directory contents at the given path
    pub fn list_directory(&self, path: String) -> Result<Vec<RemoteEntry>, SftpError> {
        self.list_directory_impl(path)
    }
    
    /// Download a single file to local_path (including filename)
    pub fn download_file(&self, remote_path: String, local_path: String) -> Result<(), SftpError> {
        use std::fs::File;
        use std::io::{copy, Read, Write};
        use std::path::PathBuf;
        
        let guard = self.inner.lock()
            .map_err(|e| SftpError::IoError(format!("Failed to lock session: {}", e)))?;
        let inner = guard.as_ref()
            .ok_or_else(|| SftpError::ConnectionFailed("Session not connected".to_string()))?;
        
        let remote = Path::new(&remote_path);
        let mut remote_file = inner.sftp.open(remote)
            .map_err(|e| SftpError::IoError(format!("Failed to open remote file {}: {}", remote_path, e)))?;
        
        // Ensure local parent dir exists
        let local = PathBuf::from(&local_path);
        if let Some(parent) = local.parent() {
            std::fs::create_dir_all(parent)
                .map_err(|e| SftpError::IoError(format!("Failed to create local dir {}: {}", parent.display(), e)))?;
        }
        let mut local_file = File::create(&local)
            .map_err(|e| SftpError::IoError(format!("Failed to create local file {}: {}", local.display(), e)))?;
        
        copy(&mut remote_file, &mut local_file)
            .map_err(|e| SftpError::IoError(format!("Copy failed {} -> {}: {}", remote.display(), local.display(), e)))?;
        
        local_file.flush().ok();
        Ok(())
    }
    
    /// Download a single file with progress
    pub fn download_file_with_progress(&self, remote_path: String, local_path: String, listener: Box<dyn crate::ProgressListener>) -> Result<(), SftpError> {
        let guard = self.inner.lock()
            .map_err(|e| SftpError::IoError(format!("Failed to lock session: {}", e)))?;
        let inner = guard.as_ref()
            .ok_or_else(|| SftpError::ConnectionFailed("Session not connected".to_string()))?;
        let remote = Path::new(&remote_path);
        let stat = inner.sftp.stat(remote)
            .map_err(|e| SftpError::IoError(format!("Failed to stat remote file {}: {}", remote.display(), e)))?;
        let total = stat.size.unwrap_or(0);
        let mut r = inner.sftp.open(remote)
            .map_err(|e| SftpError::IoError(format!("Failed to open remote file {}: {}", remote.display(), e)))?;
        
        if let Some(parent) = std::path::Path::new(&local_path).parent() { let _ = std::fs::create_dir_all(parent); }
        let mut w = std::fs::File::create(&local_path)
            .map_err(|e| SftpError::IoError(format!("Failed to create local file {}: {}", local_path, e)))?;
        
        let mut buf = [0u8; 64 * 1024];
        let mut transferred: u64 = 0;
        loop {
            if listener.should_cancel() { return Err(SftpError::Cancelled("Cancelled".into())); }
            let n = r.read(&mut buf).map_err(|e| SftpError::IoError(format!("Read error: {}", e)))?;
            if n == 0 { break; }
            std::io::Write::write_all(&mut w, &buf[..n]).map_err(|e| SftpError::IoError(format!("Write error: {}", e)))?;
            transferred += n as u64;
            listener.on_progress(transferred, total, remote_path.clone());
        }
        Ok(())
    }
    
    /// Recursively download a directory (no progress)
    pub fn download_directory(&self, remote_path: String, local_dir: String) -> Result<(), SftpError> {
        use std::path::PathBuf;
        
        let guard = self.inner.lock()
            .map_err(|e| SftpError::IoError(format!("Failed to lock session: {}", e)))?;
        let inner = guard.as_ref()
            .ok_or_else(|| SftpError::ConnectionFailed("Session not connected".to_string()))?;
        
        let remote_root = Path::new(&remote_path);
        let local_root = PathBuf::from(&local_dir);
        
        std::fs::create_dir_all(&local_root)
            .map_err(|e| SftpError::IoError(format!("Failed to create local dir {}: {}", local_root.display(), e)))?;
        
        fn recurse(sftp: &ssh2::Sftp, remote_dir: &Path, local_dir: &std::path::Path) -> Result<(), SftpError> {
            let entries = sftp.readdir(remote_dir)
                .map_err(|e| SftpError::IoError(format!("Failed to read dir {}: {}", remote_dir.display(), e)))?;
            
            for (path, stat) in entries {
                let name: String = path.file_name().and_then(|n| n.to_str()).unwrap_or("").to_string();
                if name == "." || name == ".." { continue; }
                
                let remote_child = path;
                let local_child = local_dir.join(&name);
                
                if stat.is_dir() {
                    std::fs::create_dir_all(&local_child)
                        .map_err(|e| SftpError::IoError(format!("Failed to create local dir {}: {}", local_child.display(), e)))?;
                    recurse(sftp, &remote_child, &local_child)?;
                } else {
                    let mut r = sftp.open(&remote_child)
                        .map_err(|e| SftpError::IoError(format!("Failed to open remote file {}: {}", remote_child.display(), e)))?;
                    let mut w = std::fs::File::create(&local_child)
                        .map_err(|e| SftpError::IoError(format!("Failed to create local file {}: {}", local_child.display(), e)))?;
                    std::io::copy(&mut r, &mut w)
                        .map_err(|e| SftpError::IoError(format!("Copy failed {} -> {}: {}", remote_child.display(), local_child.display(), e)))?;
                }
            }
            Ok(())
        }
        recurse(&inner.sftp, remote_root, &local_root)
    }
    
    /// Recursively download a directory with progress
    pub fn download_directory_with_progress(&self, remote_path: String, local_dir: String, listener: Box<dyn crate::ProgressListener>) -> Result<(), SftpError> {
        use std::path::PathBuf;
        
        let guard = self.inner.lock()
            .map_err(|e| SftpError::IoError(format!("Failed to lock session: {}", e)))?;
        let inner = guard.as_ref()
            .ok_or_else(|| SftpError::ConnectionFailed("Session not connected".to_string()))?;
        
        let remote_root = Path::new(&remote_path);
        let local_root = PathBuf::from(&local_dir);
        
        std::fs::create_dir_all(&local_root)
            .map_err(|e| SftpError::IoError(format!("Failed to create local dir {}: {}", local_root.display(), e)))?;
        
        fn recurse(sftp: &ssh2::Sftp, remote_dir: &Path, local_dir: &std::path::Path, listener: &dyn crate::ProgressListener, total: u64, acc: &mut u64) -> Result<(), SftpError> {
            let entries = sftp.readdir(remote_dir)
                .map_err(|e| SftpError::IoError(format!("Failed to read dir {}: {}", remote_dir.display(), e)))?;
            
            for (path, stat) in entries {
                if listener.should_cancel() { return Err(SftpError::Cancelled("Cancelled".into())); }
                let name: String = path.file_name().and_then(|n| n.to_str()).unwrap_or("").to_string();
                if name == "." || name == ".." { continue; }
                
                let remote_child = path;
                let local_child = local_dir.join(&name);
                
                if stat.is_dir() {
                    std::fs::create_dir_all(&local_child)
                        .map_err(|e| SftpError::IoError(format!("Failed to create local dir {}: {}", local_child.display(), e)))?;
                    recurse(sftp, &remote_child, &local_child, listener, total, acc)?;
                } else {
                    let mut r = sftp.open(&remote_child)
                        .map_err(|e| SftpError::IoError(format!("Failed to open remote file {}: {}", remote_child.display(), e)))?;
                    let mut w = std::fs::File::create(&local_child)
                        .map_err(|e| SftpError::IoError(format!("Failed to create local file {}: {}", local_child.display(), e)))?;
                    let mut buf = [0u8; 64 * 1024];
                    loop {
                        if listener.should_cancel() { return Err(SftpError::Cancelled("Cancelled".into())); }
                        let n = std::io::Read::read(&mut r, &mut buf).map_err(|e| SftpError::IoError(format!("Read error: {}", e)))?;
                        if n == 0 { break; }
                        std::io::Write::write_all(&mut w, &buf[..n]).map_err(|e| SftpError::IoError(format!("Write error: {}", e)))?;
                        *acc += n as u64;
                        listener.on_progress(*acc, total, remote_child.to_string_lossy().into_owned());
                    }
                }
            }
            Ok(())
        }
        let total = compute_remote_size(&inner.sftp, remote_root)?;
        let mut acc = 0u64;
        recurse(&inner.sftp, remote_root, &local_root, listener.as_ref(), total, &mut acc)
    }
    
    /// Upload a single file
    pub fn upload_file(&self, local_path: String, remote_path: String) -> Result<(), SftpError> {
        use std::fs::File;
        use std::io::copy;
        
        let guard = self.inner.lock()
            .map_err(|e| SftpError::IoError(format!("Failed to lock session: {}", e)))?;
        let inner = guard.as_ref()
            .ok_or_else(|| SftpError::ConnectionFailed("Session not connected".to_string()))?;
        
        let mut local_file = File::open(&local_path)
            .map_err(|e| SftpError::IoError(format!("Failed to open local file {}: {}", local_path, e)))?;
        
        // Ensure remote parent dir exists (best-effort)
        if let Some(parent) = std::path::Path::new(&remote_path).parent() {
            let _ = inner.sftp.mkdir(parent, 0o755);
        }
        
        let mut remote_file = inner.sftp.create(std::path::Path::new(&remote_path))
            .map_err(|e| SftpError::IoError(format!("Failed to create remote file {}: {}", remote_path, e)))?;
        
        copy(&mut local_file, &mut remote_file)
            .map_err(|e| SftpError::IoError(format!("Copy failed {} -> {}: {}", local_path, remote_path, e)))?;
        Ok(())
    }
    
    /// Recursively upload directory
    pub fn upload_directory(&self, local_dir: String, remote_path: String) -> Result<(), SftpError> {
        use std::fs;
        use std::path::{PathBuf};
        
        let guard = self.inner.lock()
            .map_err(|e| SftpError::IoError(format!("Failed to lock session: {}", e)))?;
        let inner = guard.as_ref()
            .ok_or_else(|| SftpError::ConnectionFailed("Session not connected".to_string()))?;
        
        let local_root = PathBuf::from(&local_dir);
        let remote_root = Path::new(&remote_path).to_path_buf();
        
        // Create remote root (best-effort)
        let _ = inner.sftp.mkdir(&remote_root, 0o755);
        
        fn recurse(sftp: &ssh2::Sftp, local_dir: &std::path::Path, remote_dir: &std::path::Path) -> Result<(), SftpError> {
            for entry in fs::read_dir(local_dir)
                .map_err(|e| SftpError::IoError(format!("Failed to read local dir {}: {}", local_dir.display(), e)))? {
                let entry = entry.map_err(|e| SftpError::IoError(format!("Dir entry error: {}", e)))?;
                let path = entry.path();
                let name = entry.file_name();
                let remote_child = remote_dir.join(&name);
                if path.is_dir() {
                    let _ = sftp.mkdir(&remote_child, 0o755);
                    recurse(sftp, &path, &remote_child)?;
                } else if path.is_file() {
                    let mut r = std::fs::File::open(&path)
                        .map_err(|e| SftpError::IoError(format!("Failed to open local file {}: {}", path.display(), e)))?;
                    let mut w = sftp.create(&remote_child)
                        .map_err(|e| SftpError::IoError(format!("Failed to create remote file {}: {}", remote_child.display(), e)))?;
                    std::io::copy(&mut r, &mut w)
                        .map_err(|e| SftpError::IoError(format!("Copy failed {} -> {}: {}", path.display(), remote_child.display(), e)))?;
                }
            }
            Ok(())
        }
        
        recurse(&inner.sftp, &local_root, &remote_root)
    }
    
    /// Upload file with progress
    pub fn upload_file_with_progress(&self, local_path: String, remote_path: String, listener: Box<dyn crate::ProgressListener>) -> Result<(), SftpError> {
        use std::fs::File;
        use std::io::Read;
        let guard = self.inner.lock()
            .map_err(|e| SftpError::IoError(format!("Failed to lock session: {}", e)))?;
        let inner = guard.as_ref()
            .ok_or_else(|| SftpError::ConnectionFailed("Session not connected".to_string()))?;
        let mut r = File::open(&local_path)
            .map_err(|e| SftpError::IoError(format!("Failed to open local file {}: {}", local_path, e)))?;
        let total = r.metadata().map(|m| m.len()).unwrap_or(0);
        if let Some(parent) = std::path::Path::new(&remote_path).parent() { let _ = inner.sftp.mkdir(parent, 0o755); }
        let mut w = inner.sftp.create(std::path::Path::new(&remote_path))
            .map_err(|e| SftpError::IoError(format!("Failed to create remote file {}: {}", remote_path, e)))?;
        let mut buf = [0u8; 64*1024];
        let mut transferred = 0u64;
        loop {
            if listener.should_cancel() { return Err(SftpError::Cancelled("Cancelled".into())); }
            let n = r.read(&mut buf).map_err(|e| SftpError::IoError(format!("Read error: {}", e)))?;
            if n == 0 { break; }
            std::io::Write::write_all(&mut w, &buf[..n]).map_err(|e| SftpError::IoError(format!("Write error: {}", e)))?;
            transferred += n as u64;
            listener.on_progress(transferred, total, local_path.clone());
        }
        Ok(())
    }
    
    /// Upload directory with progress
    pub fn upload_directory_with_progress(&self, local_dir: String, remote_path: String, listener: Box<dyn crate::ProgressListener>) -> Result<(), SftpError> {
        use std::fs;
        use std::path::PathBuf;
        let guard = self.inner.lock()
            .map_err(|e| SftpError::IoError(format!("Failed to lock session: {}", e)))?;
        let inner = guard.as_ref()
            .ok_or_else(|| SftpError::ConnectionFailed("Session not connected".to_string()))?;
        let local_root = PathBuf::from(&local_dir);
        let remote_root = Path::new(&remote_path).to_path_buf();
        let _ = inner.sftp.mkdir(&remote_root, 0o755);
        let total = compute_local_size(&local_root)?;
        let mut acc = 0u64;
        
        fn recurse(listener: &dyn crate::ProgressListener, sftp: &ssh2::Sftp, local_dir: &std::path::Path, remote_dir: &std::path::Path, total: u64, acc: &mut u64) -> Result<(), SftpError> {
            for entry in fs::read_dir(local_dir)
                .map_err(|e| SftpError::IoError(format!("Failed to read local dir {}: {}", local_dir.display(), e)))? {
                let entry = entry.map_err(|e| SftpError::IoError(format!("Dir entry error: {}", e)))?;
                let path = entry.path();
                let name = entry.file_name();
                let remote_child = remote_dir.join(&name);
                if path.is_dir() {
                    let _ = sftp.mkdir(&remote_child, 0o755);
                    recurse(listener, sftp, &path, &remote_child, total, acc)?;
                } else if path.is_file() {
                    let mut r = std::fs::File::open(&path)
                        .map_err(|e| SftpError::IoError(format!("Failed to open local file {}: {}", path.display(), e)))?;
                    let mut w = sftp.create(&remote_child)
                        .map_err(|e| SftpError::IoError(format!("Failed to create remote file {}: {}", remote_child.display(), e)))?;
                    let n = std::io::copy(&mut r, &mut w)
                        .map_err(|e| SftpError::IoError(format!("Copy failed {} -> {}: {}", path.display(), remote_child.display(), e)))?;
                    *acc += n as u64;
                    listener.on_progress(*acc, total, remote_child.to_string_lossy().into_owned());
                    if listener.should_cancel() { return Err(SftpError::Cancelled("Cancelled".into())); }
                }
            }
            Ok(())
        }
        
        recurse(listener.as_ref(), &inner.sftp, &local_root, &remote_root, total, &mut acc)
    }
    
    pub fn connection_string(&self) -> String {
        self.connection_string.clone()
    }
    
    pub fn is_connected(&self) -> bool {
        self.is_connected
    }
    
    /// Delete a single remote file
    pub fn delete_file(&self, remote_path: String) -> Result<(), SftpError> {
        let guard = self.inner.lock()
            .map_err(|e| SftpError::IoError(format!("Failed to lock session: {}", e)))?;
        let inner = guard.as_ref()
            .ok_or_else(|| SftpError::ConnectionFailed("Session not connected".to_string()))?;
        
        inner.sftp.unlink(Path::new(&remote_path))
            .map_err(|e| {
                if e.code() == ssh2::ErrorCode::Session(-2) {
                    SftpError::PathNotFound(format!("File not found: {}", remote_path))
                } else if e.code() == ssh2::ErrorCode::Session(-3) {
                    SftpError::PermissionDenied(format!("Permission denied: {}", remote_path))
                } else {
                    SftpError::IoError(format!("Failed to delete file {}: {}", remote_path, e))
                }
            })?;
        Ok(())
    }
    
    /// Delete a remote directory (must be empty)
    pub fn delete_directory(&self, remote_path: String) -> Result<(), SftpError> {
        let guard = self.inner.lock()
            .map_err(|e| SftpError::IoError(format!("Failed to lock session: {}", e)))?;
        let inner = guard.as_ref()
            .ok_or_else(|| SftpError::ConnectionFailed("Session not connected".to_string()))?;
        
        // First, recursively delete contents
        fn delete_recursive(sftp: &ssh2::Sftp, dir_path: &Path) -> Result<(), SftpError> {
            let entries = sftp.readdir(dir_path)
                .map_err(|e| SftpError::IoError(format!("Failed to read dir {}: {}", dir_path.display(), e)))?;
            
            for (path, stat) in entries {
                let name = path.file_name().and_then(|n| n.to_str()).unwrap_or("");
                if name == "." || name == ".." { continue; }
                
                if stat.is_dir() {
                    delete_recursive(sftp, &path)?;
                } else {
                    sftp.unlink(&path)
                        .map_err(|e| SftpError::IoError(format!("Failed to delete file {}: {}", path.display(), e)))?;
                }
            }
            
            // Now delete the empty directory
            sftp.rmdir(dir_path)
                .map_err(|e| SftpError::IoError(format!("Failed to delete directory {}: {}", dir_path.display(), e)))?;
            Ok(())
        }
        
        delete_recursive(&inner.sftp, Path::new(&remote_path))
    }
    
    fn list_directory_impl(&self, path: String) -> Result<Vec<RemoteEntry>, SftpError> {
    let inner = self.inner.lock()
        .map_err(|e| SftpError::IoError(format!("Failed to lock session: {}", e)))?;
    
    let inner = inner.as_ref()
        .ok_or_else(|| SftpError::ConnectionFailed("Session not connected".to_string()))?;
    
    let entries = inner.sftp.readdir(Path::new(&path))
        .map_err(|e| {
            if e.code() == ssh2::ErrorCode::Session(-2) {
                SftpError::PathNotFound(format!("Path not found: {}", path))
            } else {
                SftpError::IoError(format!("Failed to read directory: {}", e))
            }
        })?;
    
    let mut remote_entries = Vec::new();
    
    for (path, stat) in entries {
        let name = path.file_name()
            .and_then(|n| n.to_str())
            .unwrap_or("?")
            .to_string();
        
        let entry_type = if stat.is_dir() {
            EntryType::Directory
        } else if stat.is_file() {
            EntryType::File
        } else {
            EntryType::Symlink
        };
        
        let size = stat.size.unwrap_or(0);
        let permissions = format_permissions(stat.perm.unwrap_or(0));
        let modified_at = stat.mtime.unwrap_or(0) as i64;
        // UID - we show as number since resolving usernames requires /etc/passwd access
        let owner = stat.uid.map(|u| u.to_string()).unwrap_or_else(|| "?".to_string());
        
        remote_entries.push(RemoteEntry {
            name,
            entry_type,
            size,
            permissions,
            modified_at,
            owner,
        });
    }
    
    // Sort: directories first, then alphabetically
    remote_entries.sort_by(|a, b| {
        match (a.entry_type, b.entry_type) {
            (EntryType::Directory, EntryType::Directory) => a.name.cmp(&b.name),
            (EntryType::Directory, _) => std::cmp::Ordering::Less,
            (_, EntryType::Directory) => std::cmp::Ordering::Greater,
            _ => a.name.cmp(&b.name),
        }
    });
    
    Ok(remote_entries)
    }
}

/// Parses connection string into (username, host, port)
fn parse_connection_string(conn_str: &str) -> Result<(String, String, u16), SftpError> {
    let parts: Vec<&str> = conn_str.split('@').collect();
    
    if parts.len() != 2 {
        return Err(SftpError::InvalidPath(
            "Invalid connection string. Expected format: user@host or user@host:port".to_string()
        ));
    }
    
    let username = parts[0].to_string();
    let host_port = parts[1];
    
    let (host, port) = if host_port.contains(':') {
        let hp: Vec<&str> = host_port.split(':').collect();
        if hp.len() != 2 {
            return Err(SftpError::InvalidPath("Invalid port format".to_string()));
        }
        let port = hp[1].parse::<u16>()
            .map_err(|_| SftpError::InvalidPath("Invalid port number".to_string()))?;
        (hp[0].to_string(), port)
    } else {
        (host_port.to_string(), 22)
    };
    
    Ok((username, host, port))
}

/// Converts Unix permission bits to string format (e.g., "rwxr-xr-x")
fn format_permissions(mode: u32) -> String {
    let user = format!(
        "{}{}{}",
        if mode & 0o400 != 0 { "r" } else { "-" },
        if mode & 0o200 != 0 { "w" } else { "-" },
        if mode & 0o100 != 0 { "x" } else { "-" }
    );
    
    let group = format!(
        "{}{}{}",
        if mode & 0o040 != 0 { "r" } else { "-" },
        if mode & 0o020 != 0 { "w" } else { "-" },
        if mode & 0o010 != 0 { "x" } else { "-" }
    );
    
    let other = format!(
        "{}{}{}",
        if mode & 0o004 != 0 { "r" } else { "-" },
        if mode & 0o002 != 0 { "w" } else { "-" },
        if mode & 0o001 != 0 { "x" } else { "-" }
    );
    
    format!("{}{}{}", user, group, other)
}

// Helpers to compute total sizes
fn compute_local_size(path: &std::path::Path) -> Result<u64, SftpError> {
    use std::fs;
    let mut total = 0u64;
    if path.is_file() { return Ok(path.metadata().map(|m| m.len()).unwrap_or(0)); }
    for entry in fs::read_dir(path).map_err(|e| SftpError::IoError(format!("read_dir {}: {}", path.display(), e)))? {
        let entry = entry.map_err(|e| SftpError::IoError(format!("Dir entry error: {}", e)))?;
        let p = entry.path();
        if p.is_dir() { total += compute_local_size(&p)?; } else if let Ok(meta) = p.metadata() { total += meta.len(); }
    }
    Ok(total)
}

fn compute_remote_size(sftp: &ssh2::Sftp, path: &Path) -> Result<u64, SftpError> {
    let stat = sftp.stat(path).map_err(|e| SftpError::IoError(format!("stat {}: {}", path.display(), e)))?;
    if stat.is_file() { return Ok(stat.size.unwrap_or(0)); }
    let mut total = 0u64;
    let entries = sftp.readdir(path).map_err(|e| SftpError::IoError(format!("readdir {}: {}", path.display(), e)))?;
    for (p, st) in entries {
        let name = p.file_name().and_then(|n| n.to_str()).unwrap_or("");
        if name == "." || name == ".." { continue; }
        if st.is_dir() {
            total += compute_remote_size(sftp, &p)?;
        } else if let Some(size) = st.size { total += size; }
    }
    Ok(total)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_parse_connection_string() {
        let (user, host, port) = parse_connection_string("user@example.com").unwrap();
        assert_eq!(user, "user");
        assert_eq!(host, "example.com");
        assert_eq!(port, 22);

        let (user, host, port) = parse_connection_string("admin@192.168.1.1:2222").unwrap();
        assert_eq!(user, "admin");
        assert_eq!(host, "192.168.1.1");
        assert_eq!(port, 2222);
    }

    #[test]
    fn test_format_permissions() {
        assert_eq!(format_permissions(0o755), "rwxr-xr-x");
        assert_eq!(format_permissions(0o644), "rw-r--r--");
        assert_eq!(format_permissions(0o777), "rwxrwxrwx");
    }
}
