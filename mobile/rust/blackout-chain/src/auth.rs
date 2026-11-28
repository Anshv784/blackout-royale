//! The TEE's sign-in: ask for a challenge, sign it with the session key, get a token that lets this
//! key read what it's allowed to read (its own View, public rooms). Same as getAuthToken in the
//! MagicBlock SDK.
use crate::keys::Keypair;
use serde_json::{json, Value};

pub struct Token {
    pub token: String,
    /// unix ms
    pub expires_at: u64,
}

pub fn login(tee_url: &str, kp: &Keypair) -> Result<Token, String> {
    let pk = kp.pubkey().b58();
    let c: Value = ureq::get(&format!("{tee_url}/auth/challenge"))
        .query("pubkey", &pk)
        .call()
        .map_err(|e| format!("challenge: {e}"))?
        .into_json()
        .map_err(|e| format!("challenge: {e}"))?;
    let challenge = c["challenge"].as_str().filter(|s| !s.is_empty()).ok_or_else(|| format!("no challenge: {c}"))?;
    let sig = bs58::encode(kp.sign(challenge.as_bytes())).into_string();
    let resp = ureq::post(&format!("{tee_url}/auth/login"))
        .send_json(json!({ "pubkey": pk, "challenge": challenge, "signature": sig }))
        .map_err(|e| format!("login: {e}"))?;
    let v: Value = resp.into_json().map_err(|e| format!("login: {e}"))?;
    let token = v["token"].as_str().filter(|s| !s.is_empty()).ok_or_else(|| format!("no token: {v}"))?.to_string();
    let now = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_millis() as u64;
    let exp = v["expiresAt"].as_u64().map(|e| if e > 1_000_000_000_000 { e } else { e * 1000 }).unwrap_or(now + 30 * 86_400_000);
    Ok(Token { token, expires_at: exp })
}
