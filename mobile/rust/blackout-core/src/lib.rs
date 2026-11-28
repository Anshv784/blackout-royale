//! The game's rules, shared with the on-chain program: these are the program's own source files
//! (programs/blackout/src), compiled here unchanged. Any rule change there reaches the app on the
//! next build, so the app's prediction can never drift from the chain.
#![allow(dead_code, clippy::all)]

#[path = "../../../../programs/blackout/src/config.rs"]
pub mod config;
#[path = "../../../../programs/blackout/src/gen.rs"]
pub mod gen;
#[path = "../../../../programs/blackout/src/state.rs"]
pub mod state;
#[path = "../../../../programs/blackout/src/sim/mod.rs"]
pub mod sim;

pub use anchor_lang::prelude::Pubkey;
