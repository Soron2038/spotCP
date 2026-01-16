use crate::types::{KeyInfo, SftpError};
use std::fs;
use std::path::PathBuf;

const KEY_NAMES: &[&str] = &[
    "id_rsa",
    "id_ed25519",
    "id_ecdsa",
    "id_dsa",
];

/// Checks if a private key file is encrypted by looking for encryption markers
fn is_key_encrypted(path: &std::path::Path) -> bool {
    if let Ok(content) = fs::read_to_string(path) {
        // OpenSSH format: "-----BEGIN OPENSSH PRIVATE KEY-----" with encrypted content
        // Check for ENCRYPTED marker or encrypted OpenSSH format
        if content.contains("ENCRYPTED") {
            return true;
        }
        // OpenSSH new format keys are encrypted if they have specific cipher markers
        if content.contains("-----BEGIN OPENSSH PRIVATE KEY-----") {
            // For OpenSSH format, we need to check the decoded content
            // A simple heuristic: if the key fails to load without passphrase, it's encrypted
            // For now, check common encryption indicators in the base64 content
            // This is a conservative check - we'll also detect during auth attempt
        }
        // PEM format: "Proc-Type: 4,ENCRYPTED"
        if content.contains("Proc-Type:") && content.contains("ENCRYPTED") {
            return true;
        }
    }
    false
}

/// Discovers SSH keys in the user's ~/.ssh directory
pub fn discover_ssh_keys() -> Vec<KeyInfo> {
    let mut keys = Vec::new();
    
    let ssh_dir = match home::home_dir() {
        Some(mut home) => {
            home.push(".ssh");
            home
        }
        None => return keys,
    };
    
    if !ssh_dir.exists() || !ssh_dir.is_dir() {
        return keys;
    }
    
    for key_name in KEY_NAMES {
        let key_path = ssh_dir.join(key_name);
        
        if key_path.exists() && key_path.is_file() {
            let key_type = match *key_name {
                "id_rsa" => "RSA",
                "id_ed25519" => "Ed25519",
                "id_ecdsa" => "ECDSA",
                "id_dsa" => "DSA",
                _ => "Unknown",
            };
            
            let is_encrypted = is_key_encrypted(&key_path);
            
            keys.push(KeyInfo {
                path: key_path.to_string_lossy().to_string(),
                key_type: key_type.to_string(),
                is_encrypted,
            });
        }
    }
    
    keys
}

/// Attempts to authenticate using discovered SSH keys
/// Returns Ok(true) if authenticated, Ok(false) if no keys work,
/// or Err(KeyPassphraseRequired) if an encrypted key needs a passphrase
pub(crate) fn try_ssh_key_auth(
    session: &ssh2::Session,
    username: &str,
) -> Result<bool, SftpError> {
    let keys = discover_ssh_keys();
    let mut encrypted_key_path: Option<String> = None;
    
    for key_info in keys {
        let key_path = PathBuf::from(&key_info.path);
        
        // Try authentication with this key (without passphrase first)
        match session.userauth_pubkey_file(
            username,
            None, // No public key file - ssh2 will derive it
            &key_path,
            None, // No passphrase
        ) {
            Ok(_) => {
                if session.authenticated() {
                    return Ok(true);
                }
            }
            Err(e) => {
                // Check if this is a passphrase-related error
                // ssh2 error codes: -16 = LIBSSH2_ERROR_KEYFILE_AUTH_FAILED (often passphrase needed)
                // Also check our pre-detected encrypted flag
                if key_info.is_encrypted || e.message().contains("passphrase") || e.message().contains("decrypt") {
                    encrypted_key_path = Some(key_info.path.clone());
                }
                continue; // Try next key
            }
        }
    }
    
    // If we found an encrypted key but couldn't authenticate with any key,
    // return the passphrase required error
    if let Some(key_path) = encrypted_key_path {
        return Err(SftpError::KeyPassphraseRequired(key_path));
    }
    
    Ok(false)
}

/// Attempts to authenticate using a specific SSH key with a passphrase
pub(crate) fn try_ssh_key_auth_with_passphrase(
    session: &ssh2::Session,
    username: &str,
    key_path: &str,
    passphrase: &str,
) -> Result<bool, SftpError> {
    let path = PathBuf::from(key_path);
    
    match session.userauth_pubkey_file(
        username,
        None,
        &path,
        Some(passphrase),
    ) {
        Ok(_) => {
            if session.authenticated() {
                return Ok(true);
            }
        }
        Err(e) => {
            return Err(SftpError::AuthenticationFailed(
                format!("Schlüssel-Authentifizierung fehlgeschlagen: {}", e.message())
            ));
        }
    }
    
    Ok(false)
}
