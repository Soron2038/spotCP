use std::sync::{Arc, Mutex};
use thiserror::Error;

#[derive(Clone)]
pub struct SftpSession {
    pub connection_string: String,
    pub is_connected: bool,
    pub(crate) inner: Arc<Mutex<Option<InnerSession>>>,
}

pub(crate) struct InnerSession {
    pub session: ssh2::Session,
    pub sftp: ssh2::Sftp,
}

#[derive(Debug, Clone)]
pub struct RemoteEntry {
    pub name: String,
    pub entry_type: EntryType,
    pub size: u64,
    pub permissions: String,
    pub modified_at: i64,
    pub owner: String,
}

#[derive(Debug, Clone)]
pub struct KeyInfo {
    pub path: String,
    pub key_type: String,
    pub is_encrypted: bool,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum EntryType {
    File,
    Directory,
    Symlink,
}

#[derive(Debug, Error, Clone)]
pub enum SftpError {
    #[error("Connection failed: {0}")]
    ConnectionFailed(String),
    
    #[error("Authentication failed: {0}")]
    AuthenticationFailed(String),
    
    #[error("Path not found: {0}")]
    PathNotFound(String),
    
    #[error("Permission denied: {0}")]
    PermissionDenied(String),
    
    #[error("IO error: {0}")]
    IoError(String),
    
    #[error("Invalid path: {0}")]
    InvalidPath(String),
    
    #[error("Cancelled: {0}")]
    Cancelled(String),
    
    #[error("Key passphrase required: {0}")]
    KeyPassphraseRequired(String),
}

impl From<std::io::Error> for SftpError {
    fn from(err: std::io::Error) -> Self {
        SftpError::IoError(err.to_string())
    }
}

impl From<ssh2::Error> for SftpError {
    fn from(err: ssh2::Error) -> Self {
        match err.code() {
            ssh2::ErrorCode::Session(-18) => {
                SftpError::AuthenticationFailed(err.message().to_string())
            }
            ssh2::ErrorCode::Session(-2) => {
                SftpError::PathNotFound(err.message().to_string())
            }
            _ => SftpError::ConnectionFailed(err.message().to_string()),
        }
    }
}
