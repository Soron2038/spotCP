use crate::types::{KeyInfo, SftpError};
use std::path::PathBuf;

const KEY_NAMES: &[&str] = &[
    "id_rsa",
    "id_ed25519",
    "id_ecdsa",
    "id_dsa",
];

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
            
            keys.push(KeyInfo {
                path: key_path.to_string_lossy().to_string(),
                key_type: key_type.to_string(),
            });
        }
    }
    
    keys
}

/// Attempts to authenticate using discovered SSH keys
pub(crate) fn try_ssh_key_auth(
    session: &ssh2::Session,
    username: &str,
) -> Result<bool, SftpError> {
    let keys = discover_ssh_keys();
    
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
            Err(_) => continue, // Try next key
        }
    }
    
    Ok(false)
}
