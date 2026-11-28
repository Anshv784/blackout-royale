//! read-only: re-derive revealed nights' zones from their seeds with the program's own code
use blackout_chain::{accounts, auth, ix, rpc::Rpc, Keypair, TEE_RPC};
fn main() {
    let kp = Keypair::generate();
    let t = auth::login(TEE_RPC, &kp).unwrap();
    let tee = Rpc::new(format!("{TEE_RPC}?token={}", t.token));
    for id in 1..=13u64 {
        let Some(r) = tee.account(&ix::room_pda(id)).ok().flatten().and_then(|d| accounts::room(&d)) else { continue };
        let w = tee.account(&ix::world_pda(id)).ok().flatten().and_then(|d| accounts::world(&d));
        let Some(w) = w else { println!("room {id} status {}: world sealed", r.status); continue };
        if w.seeded == 0 { println!("room {id}: no seed"); continue }
        let mut r2 = r;
        let mut w2: blackout_core::state::World = bytemuck::Zeroable::zeroed();
        blackout_core::sim::seed_match(&mut r2, &mut w2, w.seed);
        let z = (0..4).all(|i| w.zone[i].x == w2.zone[i].x && w.zone[i].r == w2.zone[i].r && w.zone[i].start == w2.zone[i].start);
        println!("room {id} status {}: zones match {z}, start match {}", r.status, w.start_x == w2.start_x && w.start_r == w2.start_r);
    }
}
