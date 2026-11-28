//! A tiny `anchor_lang` facade: just what the program's account layouts and simulation need
//! (Pubkey, the attribute macros, bytemuck), so they compile unchanged into the native client.
pub mod prelude {
    pub use anchor_shim_macros::{account, pubkey, zero_copy};
    pub use bytemuck::{Pod, Zeroable};

    /// 32-byte public key, laid out exactly like Solana's (`repr(transparent)`).
    #[derive(Clone, Copy, Default, PartialEq, Eq, Hash, PartialOrd, Ord)]
    #[repr(transparent)]
    pub struct Pubkey(pub [u8; 32]);
    unsafe impl bytemuck::Zeroable for Pubkey {}
    unsafe impl bytemuck::Pod for Pubkey {}

    impl Pubkey {
        pub const fn new_from_array(b: [u8; 32]) -> Self {
            Pubkey(b)
        }
        pub const fn to_bytes(&self) -> [u8; 32] {
            self.0
        }
        pub fn as_ref(&self) -> &[u8] {
            &self.0
        }
        /// a fresh key each call (tests), like Solana's
        pub fn new_unique() -> Self {
            use core::sync::atomic::{AtomicU64, Ordering};
            static N: AtomicU64 = AtomicU64::new(1);
            let n = N.fetch_add(1, Ordering::Relaxed);
            let mut b = [0u8; 32];
            b[..8].copy_from_slice(&n.to_be_bytes());
            Pubkey(b)
        }
        pub fn from_str(s: &str) -> Option<Self> {
            let v = bs58::decode(s).into_vec().ok()?;
            <[u8; 32]>::try_from(v).ok().map(Pubkey)
        }
    }
    impl core::fmt::Display for Pubkey {
        fn fmt(&self, f: &mut core::fmt::Formatter<'_>) -> core::fmt::Result {
            f.write_str(&bs58::encode(self.0).into_string())
        }
    }
    impl core::fmt::Debug for Pubkey {
        fn fmt(&self, f: &mut core::fmt::Formatter<'_>) -> core::fmt::Result {
            core::fmt::Display::fmt(self, f)
        }
    }
}
