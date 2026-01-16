mod auth;
mod sftp_client;
mod types;

pub use types::{EntryType, KeyInfo, RemoteEntry, SftpError, SftpSession};

// Re-export the public API functions
pub use auth::discover_ssh_keys;
pub use sftp_client::{connect, connect_with_password, connect_with_key_passphrase, can_auth_with_key};

/// Progress callback invoked from Rust during transfers
pub trait ProgressListener: Send + Sync {
    fn on_progress(&self, transferred: u64, total: u64, label: String);
    fn should_cancel(&self) -> bool;
}

// Include the UniFFI scaffolding
uniffi::include_scaffolding!("spotcp");
