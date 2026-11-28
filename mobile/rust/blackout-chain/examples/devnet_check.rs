//! Live devnet check (read-only, plus one transaction that the program is expected to refuse):
//! a throwaway session key signs in to the TEE, reads the rooms, subscribes to one, and sends a
//! heartbeat for a room it isn't seated in (proves the transaction encoding and signature are
//! accepted, then rejected by the program's own rule).
use blackout_chain::{accounts, auth, ix, rpc::Rpc, tx::Tx, ws, Keypair, Pk, TEE_RPC, TEE_WS};

fn main() {
    println!("room 1 pda {}", ix::room_pda(1));
    println!("view 1/0 pda {}", ix::view_pda(1, 0));
    println!("perm(world 1) {}", ix::permission_pda(&ix::world_pda(1)));
    let kp = Keypair::generate();
    println!("session key {}", kp.pubkey());
    let t = auth::login(TEE_RPC, &kp).expect("login");
    println!("tee token ok, expires {}", t.expires_at);
    let tee = Rpc::new(format!("{TEE_RPC}?token={}", t.token));
    println!("tee slot {}", tee.slot().unwrap());
    for id in 1..=12u64 {
        match tee.account(&ix::room_pda(id)) {
            Ok(Some(d)) => {
                let r = accounts::room(&d).expect("decode");
                let n = (0..8).filter(|&i| r.players[i] != Default::default()).count();
                println!("room {id}: status {} night {} seats {}/{} stake {} ({} bytes)", r.status, r.match_no, n, r.max_players(), r.stake, d.len());
            }
            Ok(None) => println!("room {id}: none"),
            Err(e) => println!("room {id}: {e}"),
        }
    }
    // a live subscription for a couple of seconds
    let sub = ws::subscribe(&format!("{TEE_WS}/?token={}", t.token), ix::room_pda(1)).expect("ws");
    let got = sub.rx.recv_timeout(std::time::Duration::from_secs(3)).map(|d| d.len());
    println!("ws room 1 update: {got:?} (none is fine if the room is idle)");
    // a transaction the program should refuse (not seated)
    let (bh, _) = tee.latest_blockhash().unwrap();
    let mut tx = Tx::new(&[ix::heartbeat(kp.pubkey(), 1)], kp.pubkey(), bh);
    tx.sign(&kp);
    match tee.send_raw(&tx.serialize()) {
        Ok(sig) => {
            println!("sent {sig}");
            for _ in 0..50 {
                if let Ok(Some(st)) = tee.signature_status(&sig) {
                    println!("status: {st:?}");
                    break;
                }
                std::thread::sleep(std::time::Duration::from_millis(100));
            }
        }
        Err(e) => println!("send refused: {e}"),
    }
    let _ = Pk::default();
}
