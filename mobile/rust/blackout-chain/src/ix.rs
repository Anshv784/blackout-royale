//! Every instruction a player sends, byte for byte like app/src/chain/client.ts. Admin-only
//! instructions (create/close rooms, boards) are left out on purpose.
use crate::keys::{b58, Pk};
use crate::tx::{r, rs, w, ws, Ix};
use crate::PROGRAM_ID;
use blackout_core::state::MAXP;
use sha2::{Digest, Sha256};

pub const SYSTEM: Pk = Pk([0; 32]);
pub const MAGIC_PROGRAM: Pk = Pk(b58("Magic11111111111111111111111111111111111111"));
pub const MAGIC_CONTEXT: Pk = Pk(b58("MagicContext1111111111111111111111111111111"));
pub const PERMISSION_PROGRAM: Pk = Pk(b58("ACLseoPoyC3cBqoUtkbjZ4aDrkurZW86v19pXz2XQnp1"));
pub const EPHEMERAL_VAULT: Pk = Pk(b58("MagicVau1t999999999999999999999999999999999"));
pub const ESPL_PROGRAM: Pk = Pk(b58("SPLxh1LVZzEkX99H6rqYizhytLWPZVV296zyYDPagv2"));
pub const DELEGATION_PROGRAM: Pk = Pk(b58("DELeGGvXpWV2fqJUhqcF5ZSYMS4JTLjteaAMARRSaeSh"));
pub const VRF_PROGRAM: Pk = Pk(b58("Vrf1RNUjXmQGjmQrQLvJHs9SNkvDJEsRVFPkfSQUwGz"));
pub const VRF_QUEUE: Pk = Pk(b58("5hBR571xnXppuCPveTrctfTU7tJLSN94nq7kv7FRK5Tc"));
pub const SLOT_HASHES: Pk = Pk(b58("SysvarS1otHashes111111111111111111111111111"));
pub const COMPUTE_BUDGET: Pk = Pk(b58("ComputeBudget111111111111111111111111111111"));
pub const TEE_VALIDATOR: Pk = Pk(b58("MTEWGuqxUpYZGFJQcp8tLN7x5v9BSeoFHYWQQ3n3xzo"));
pub const TICKET_LEN: usize = 101;

/// Anchor's instruction tag: the first 8 bytes of sha256("global:<name>")
pub fn disc(name: &str) -> [u8; 8] {
    let h: [u8; 32] = Sha256::digest(format!("global:{name}")).into();
    h[..8].try_into().unwrap()
}

// ---- addresses
fn pda(seeds: &[&[u8]]) -> Pk {
    Pk::pda(seeds, &PROGRAM_ID)
}
pub fn room_pda(id: u64) -> Pk {
    pda(&[b"room", &id.to_le_bytes()])
}
pub fn world_pda(id: u64) -> Pk {
    pda(&[b"world", &id.to_le_bytes()])
}
pub fn view_pda(id: u64, seat: u8) -> Pk {
    pda(&[b"view", &id.to_le_bytes(), &[seat]])
}
pub fn rec_pda(id: u64, chunk: u8) -> Pk {
    pda(&[b"rec", &id.to_le_bytes(), &[chunk]])
}
pub fn rec_pdas(id: u64) -> Vec<Pk> {
    (0..blackout_core::state::REC_CHUNKS as u8).map(|c| rec_pda(id, c)).collect()
}
pub fn bank_pda(id: u64) -> Pk {
    pda(&[b"bank", &id.to_le_bytes()])
}
pub fn board_pda() -> Pk {
    pda(&[b"board3"])
}
pub fn fund_pda() -> Pk {
    pda(&[b"table_fund"])
}
pub fn identity_pda() -> Pk {
    pda(&[b"identity"])
}
pub fn ticket_pda(id: u64, match_no: u32, player: &Pk) -> Pk {
    pda(&[b"ticket", &id.to_le_bytes(), &match_no.to_le_bytes(), &player.0])
}
pub fn permission_pda(acc: &Pk) -> Pk {
    Pk::pda(&[b"permission:", &acc.0], &PERMISSION_PROGRAM)
}
pub fn magic_fee_vault() -> Pk {
    Pk::pda(&[b"magic-fee-vault", &TEE_VALIDATOR.0], &DELEGATION_PROGRAM)
}
pub fn delegation_record(acc: &Pk) -> Pk {
    Pk::pda(&[b"delegation", &acc.0], &DELEGATION_PROGRAM)
}
pub fn delegation_metadata(acc: &Pk) -> Pk {
    Pk::pda(&[b"delegation-metadata", &acc.0], &DELEGATION_PROGRAM)
}
pub fn delegate_buffer(acc: &Pk, owner: &Pk) -> Pk {
    Pk::pda(&[b"buffer", &acc.0], owner)
}

// ---- builders
fn ix(name: &str, args: &[u8], accounts: Vec<crate::tx::Meta>) -> Ix {
    let mut data = disc(name).to_vec();
    data.extend_from_slice(args);
    Ix { program: PROGRAM_ID, accounts, data }
}
/// the accounts every permission-touching instruction carries after its own
fn perm_tail(me: Pk) -> [crate::tx::Meta; 4] {
    [ws(me), r(PERMISSION_PROGRAM), w(EPHEMERAL_VAULT), r(MAGIC_PROGRAM)]
}

/// sit in `seat`. `name16`: callsign (12 bytes) + packed look (bytes 13-15).
pub fn join(me: Pk, room: u64, seat: u8, name16: [u8; 16], payout: Option<Pk>, code: u32, ticket: Option<Pk>) -> Ix {
    let view = view_pda(room, seat);
    let mut a = vec![seat];
    a.extend_from_slice(&name16);
    a.extend_from_slice(&payout.unwrap_or_default().0);
    a.extend_from_slice(&code.to_le_bytes());
    let mut acc = vec![w(room_pda(room)), w(view), w(permission_pda(&view))];
    acc.extend(perm_tail(me));
    if let Some(t) = ticket {
        acc.push(r(t));
    }
    ix("join", &a, acc)
}
pub fn claim_room(me: Pk, room: u64, max_players: u8, unlisted: bool, code: u32) -> Ix {
    let mut a = vec![max_players, unlisted as u8];
    a.extend_from_slice(&code.to_le_bytes());
    ix("claim_room", &a, vec![rs(me), w(room_pda(room))])
}
pub fn kick(me: Pk, room: u64, seat: u8, new_code: u32) -> Ix {
    let view = view_pda(room, seat);
    let mut a = vec![seat];
    a.extend_from_slice(&new_code.to_le_bytes());
    let mut acc = vec![w(room_pda(room)), w(view), w(permission_pda(&view))];
    acc.extend(perm_tail(me));
    ix("kick", &a, acc)
}
pub fn leave(me: Pk, room: u64, seat: u8) -> Ix {
    let view = view_pda(room, seat);
    let mut acc = vec![w(room_pda(room)), w(view), w(permission_pda(&view))];
    acc.extend(perm_tail(me));
    ix("leave", &[seat], acc)
}
fn simple(name: &str, me: Pk, room: u64, args: &[u8]) -> Ix {
    ix(name, args, vec![rs(me), w(room_pda(room))])
}
pub fn make_host(me: Pk, room: u64, seat: u8) -> Ix {
    simple("make_host", me, room, &[seat])
}
/// teams of two or not, and which map (0 the Yard, 1 the Meadow)
pub fn set_mode(me: Pk, room: u64, duos: bool, map: u8) -> Ix {
    simple("set_mode", me, room, &[(duos as u8) | if map != 0 { 2 } else { 0 }])
}
pub fn end_now(me: Pk, room: u64) -> Ix {
    simple("end_now", me, room, &[])
}
pub fn set_bots(me: Pk, room: u64, level: u8) -> Ix {
    simple("set_bots", me, room, &[level])
}
pub fn set_size(me: Pk, room: u64, max_players: u8) -> Ix {
    simple("set_size", me, room, &[max_players])
}
pub fn expire_lobby(me: Pk, room: u64) -> Ix {
    simple("expire_lobby", me, room, &[])
}
pub fn ask_start(me: Pk, room: u64) -> Ix {
    simple("ask_start", me, room, &[])
}
pub fn set_look(me: Pk, room: u64, look: [u8; 3], emote: u8) -> Ix {
    simple("set_look", me, room, &[look[0], look[1], look[2], emote])
}
pub fn heartbeat(me: Pk, room: u64) -> Ix {
    simple("heartbeat", me, room, &[])
}
pub fn start_match(me: Pk, room: u64, fill_to: u8, client_seed: u8) -> Ix {
    let mut acc = vec![
        ws(me),
        w(room_pda(room)),
        w(world_pda(room)),
        w(VRF_QUEUE),
        r(MAGIC_PROGRAM),
        r(identity_pda()),
        r(VRF_PROGRAM),
        r(SLOT_HASHES),
        r(SYSTEM),
    ];
    for s in 0..MAXP as u8 {
        acc.push(w(view_pda(room, s)));
    }
    for p in rec_pdas(room) {
        acc.push(w(p));
    }
    ix("start_match", &[fill_to, client_seed], acc)
}
pub fn fallback_seed(me: Pk, room: u64) -> Ix {
    ix("fallback_seed", &[], vec![rs(me), w(room_pda(room)), w(world_pda(room))])
}
/// the hot path, ~20 a second: move, aim, buttons; never confirmed
pub fn input(me: Pk, room: u64, dx: i8, dy: i8, aim: u16, buttons: u16, seq: u32) -> Ix {
    let mut a = vec![dx as u8, dy as u8];
    a.extend_from_slice(&aim.to_le_bytes());
    a.push((buttons & 0xff) as u8);
    a.extend_from_slice(&seq.to_le_bytes());
    a.push((buttons >> 8) as u8); // how far a grenade thrown now flies
    ix("input", &a, vec![rs(me), r(room_pda(room)), w(world_pda(room))])
}
fn rec_perm_keys(room: u64) -> Vec<crate::tx::Meta> {
    rec_pdas(room).into_iter().flat_map(|p| [w(p), w(permission_pda(&p))]).collect()
}
/// `winner_payout` None when a bot (or nobody) won: the bank stands in
pub fn finish(me: Pk, room: u64, winner_payout: Option<Pk>) -> Ix {
    let world = world_pda(room);
    let mut acc = vec![
        ws(me),
        w(room_pda(room)),
        w(world),
        w(permission_pda(&world)),
        r(board_pda()),
        r(bank_pda(room)),
        r(winner_payout.unwrap_or_else(|| bank_pda(room))),
        r(PERMISSION_PROGRAM),
        w(EPHEMERAL_VAULT),
        r(MAGIC_PROGRAM),
        w(MAGIC_CONTEXT),
        w(magic_fee_vault()),
    ];
    acc.extend(rec_perm_keys(room));
    ix("finish", &[], acc)
}
pub fn reset(me: Pk, room: u64) -> Ix {
    let world = world_pda(room);
    let mut acc = vec![rs(me), w(room_pda(room)), w(world), w(permission_pda(&world)), r(PERMISSION_PROGRAM), w(EPHEMERAL_VAULT), r(MAGIC_PROGRAM)];
    acc.extend(rec_perm_keys(room));
    ix("reset", &[], acc)
}
/// finish and reset need more than the default compute (rollup transactions are free)
pub fn compute_limit(units: u32) -> Ix {
    let mut data = vec![2u8];
    data.extend_from_slice(&units.to_le_bytes());
    Ix { program: COMPUTE_BUDGET, accounts: vec![], data }
}

// ---- staked tables (devnet SOL in this app)
pub fn system_transfer(from: Pk, to: Pk, lamports: u64) -> Ix {
    let mut data = 2u32.to_le_bytes().to_vec();
    data.extend_from_slice(&lamports.to_le_bytes());
    Ix { program: SYSTEM, accounts: vec![ws(from), w(to)], data }
}
pub fn buy_ticket(me: Pk, room: u64, match_no: u32, payout: Pk) -> Ix {
    let mut a = room.to_le_bytes().to_vec();
    a.extend_from_slice(&match_no.to_le_bytes());
    a.extend_from_slice(&payout.0);
    ix("buy_ticket", &a, vec![r(room_pda(room)), w(bank_pda(room)), w(ticket_pda(room, match_no, &me)), ws(me), r(SYSTEM), r(payout)])
}
pub fn reuse_ticket(me: Pk, old_ticket: Pk, old_room: u64, room: u64, match_no: u32) -> Ix {
    let mut a = room.to_le_bytes().to_vec();
    a.extend_from_slice(&match_no.to_le_bytes());
    let other = if old_room == room { r(PROGRAM_ID) } else { w(bank_pda(room)) };
    ix(
        "reuse_ticket",
        &a,
        vec![w(old_ticket), w(bank_pda(old_room)), r(room_pda(room)), other, w(ticket_pda(room, match_no, &me)), ws(me), r(SYSTEM)],
    )
}
pub fn close_ticket(room: u64, ticket: Pk, payout: Pk) -> Ix {
    ix("close_ticket", &[], vec![w(ticket), w(bank_pda(room)), w(payout)])
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn discriminators_match_the_idl() {
        let idl: serde_json::Value = serde_json::from_str(include_str!("../../../../app/src/idl/blackout.json")).unwrap();
        for i in idl["instructions"].as_array().unwrap() {
            let want: Vec<u8> = i["discriminator"].as_array().unwrap().iter().map(|v| v.as_u64().unwrap() as u8).collect();
            assert_eq!(disc(i["name"].as_str().unwrap()).to_vec(), want, "{}", i["name"]);
        }
        assert_eq!(Pk::parse(idl["address"].as_str().unwrap()).unwrap(), PROGRAM_ID);
    }
}
