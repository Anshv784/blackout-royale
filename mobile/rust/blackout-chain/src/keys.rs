//! Public keys, keypairs and program addresses (PDAs), with no Solana SDK.
use curve25519_dalek::edwards::CompressedEdwardsY;
use ed25519_dalek::{Signer, SigningKey};
use sha2::{Digest, Sha256};

/// a base58 string to 32 bytes, at compile time (for the constant addresses)
pub const fn b58(s: &str) -> [u8; 32] {
    const ALPHA: &[u8] = b"123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz";
    let b = s.as_bytes();
    let mut out = [0u8; 32];
    let mut i = 0;
    while i < b.len() {
        let mut v = 0usize;
        while ALPHA[v] != b[i] {
            v += 1;
        }
        // out = out * 58 + v (big-endian)
        let mut carry = v as u32;
        let mut j = 32;
        while j > 0 {
            j -= 1;
            let x = out[j] as u32 * 58 + carry;
            out[j] = (x & 0xff) as u8;
            carry = x >> 8;
        }
        i += 1;
    }
    out
}

#[derive(Clone, Copy, Default, PartialEq, Eq, Hash, PartialOrd, Ord)]
pub struct Pk(pub [u8; 32]);

impl Pk {
    pub fn parse(s: &str) -> Option<Pk> {
        let v = bs58::decode(s).into_vec().ok()?;
        <[u8; 32]>::try_from(v).ok().map(Pk)
    }
    pub fn b58(&self) -> String {
        bs58::encode(self.0).into_string()
    }
    pub fn is_default(&self) -> bool {
        self.0 == [0; 32]
    }
    /// find_program_address: the first bump (255 down) whose hash is off the ed25519 curve
    pub fn find_pda(seeds: &[&[u8]], program: &Pk) -> (Pk, u8) {
        for bump in (0..=255u8).rev() {
            let mut h = Sha256::new();
            for s in seeds {
                h.update(s);
            }
            h.update([bump]);
            h.update(program.0);
            h.update(b"ProgramDerivedAddress");
            let k: [u8; 32] = h.finalize().into();
            if CompressedEdwardsY(k).decompress().is_none() {
                return (Pk(k), bump);
            }
        }
        panic!("no viable bump");
    }
    pub fn pda(seeds: &[&[u8]], program: &Pk) -> Pk {
        Self::find_pda(seeds, program).0
    }
}
impl std::fmt::Display for Pk {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str(&self.b58())
    }
}
impl std::fmt::Debug for Pk {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str(&self.b58())
    }
}

/// A session key (ed25519). The native app keeps one on the device, like the browser does.
pub struct Keypair(SigningKey);

impl Keypair {
    pub fn generate() -> Self {
        Keypair(SigningKey::generate(&mut rand::rngs::OsRng))
    }
    /// 32-byte secret seed (what the app saves on the device)
    pub fn from_seed(seed: [u8; 32]) -> Self {
        Keypair(SigningKey::from_bytes(&seed))
    }
    pub fn seed(&self) -> [u8; 32] {
        self.0.to_bytes()
    }
    pub fn pubkey(&self) -> Pk {
        Pk(self.0.verifying_key().to_bytes())
    }
    pub fn sign(&self, msg: &[u8]) -> [u8; 64] {
        self.0.sign(msg).to_bytes()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn const_b58_matches_bs58() {
        let s = "Bnubudx8dh5skgYdmQSpWnnAap1vLiNeuydxJCTCLYNt";
        assert_eq!(Pk(b58(s)), Pk::parse(s).unwrap());
        assert_eq!(Pk(b58("11111111111111111111111111111111")), Pk::default());
    }
}
