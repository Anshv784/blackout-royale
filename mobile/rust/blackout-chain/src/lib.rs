//! BLACKOUT's chain client for the native app: the Rust twin of app/src/chain/client.ts.
//! Devnet only: the program id, endpoints and fee wallet below are the devnet ones, and there is
//! no switch to mainnet in this crate.
pub mod accounts;
pub mod auth;
pub mod ix;
pub mod keys;
pub mod rpc;
pub mod tx;
pub mod ws;

pub use keys::{Keypair, Pk};

/// the devnet program (app/src/idl/blackout.json)
pub const PROGRAM_ID: Pk = Pk(keys::b58("Bnubudx8dh5skgYdmQSpWnnAap1vLiNeuydxJCTCLYNt"));
pub const BASE_RPC: &str = "https://rpc.magicblock.app/devnet";
pub const TEE_RPC: &str = "https://devnet-tee.magicblock.app";
pub const TEE_WS: &str = "wss://devnet-tee.magicblock.app";
