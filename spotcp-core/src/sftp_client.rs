use crate::auth::try_ssh_key_auth;
use crate::types::{EntryType, InnerSession, RemoteEntry, SftpError, SftpSession};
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
    let authenticated = try_ssh_key_auth(&session, &username)
        .map_err(|e| SftpError::AuthenticationFailed(format!("SSH-Schlüssel-Auth fehlgeschlagen: {}", e)))?;
    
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
    
    pub fn connection_string(&self) -> String {
        self.connection_string.clone()
    }
    
    pub fn is_connected(&self) -> bool {
        self.is_connected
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
        
        remote_entries.push(RemoteEntry {
            name,
            entry_type,
            size,
            permissions,
            modified_at,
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
