//! The online side, for Godot: a session key on the device, the TEE login, background workers
//! for every request (a frame never waits on the network), live View/Room streams, and the 20 Hz
//! input path. Devnet only (blackout-chain has no mainnet).
//!
//! GDScript calls `request(kind, args) -> id`, then reads finished work from `poll()`:
//!   ["done", id, ok, data]   a request finished (data: result, or the error text)
//!   ["view", dict]           your View changed (with the room's public part)
//!   ["room", dict]           the room you watch changed
use crate::convert;
use blackout_chain::{accounts, auth, ix, rpc::Rpc, tx::Ix, tx::Tx, ws, Keypair, Pk, BASE_RPC, TEE_RPC, TEE_WS};
use blackout_core::state::Room;
use godot::prelude::*;
use std::sync::mpsc::{channel, Receiver, Sender};
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};

enum Out {
    Done(i64, Result<Data, String>),
    View(Vec<u8>),
    Room(u64, Vec<u8>),
}
enum Data {
    None,
    Sig(String),
    Rooms(Vec<(u64, Option<Room>)>),
    Slot(u64),
    Board(Vec<u8>),
    Balance(u64),
    Text(String),
}

struct Shared {
    kp: Keypair,
    tee: Mutex<Option<(Rpc, String, u64)>>, // rpc with token, token, expiry ms
    base: Rpc,
    blockhash: Mutex<Option<([u8; 32], Instant)>>,
}

impl Shared {
    fn tee(&self) -> Result<(Rpc, String), String> {
        let now = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_millis() as u64;
        let mut g = self.tee.lock().unwrap();
        if let Some((rpc, tok, exp)) = g.as_ref() {
            if *exp > now + 120_000 {
                return Ok((rpc.clone(), tok.clone()));
            }
        }
        let t = auth::login(TEE_RPC, &self.kp)?;
        let rpc = Rpc::new(format!("{TEE_RPC}?token={}", t.token));
        *g = Some((rpc.clone(), t.token.clone(), t.expires_at));
        Ok((rpc, t.token))
    }
    fn blockhash(&self, rpc: &Rpc) -> Result<[u8; 32], String> {
        {
            let g = self.blockhash.lock().unwrap();
            if let Some((h, at)) = *g {
                if at.elapsed() < Duration::from_secs(12) {
                    return Ok(h);
                }
            }
        }
        let (h, _) = rpc.latest_blockhash()?;
        *self.blockhash.lock().unwrap() = Some((h, Instant::now()));
        Ok(h)
    }
    /// send to the rollup; `confirm` waits (up to 20 s) for it to land
    fn send_er(&self, ixs: &[Ix], confirm: bool) -> Result<String, String> {
        let (rpc, _) = self.tee()?;
        let me = self.kp.pubkey();
        let mut tx = Tx::new(ixs, me, self.blockhash(&rpc)?);
        tx.sign(&self.kp);
        let sig = match rpc.send_raw(&tx.serialize()) {
            Ok(s) => s,
            Err(e) if e.contains("already been processed") => return Ok(tx.signature()),
            Err(e) if e.to_lowercase().contains("blockhash not found") => {
                *self.blockhash.lock().unwrap() = None;
                let mut tx = Tx::new(ixs, me, self.blockhash(&rpc)?);
                tx.sign(&self.kp);
                rpc.send_raw(&tx.serialize())?
            }
            Err(e) => return Err(e),
        };
        if !confirm {
            return Ok(sig);
        }
        let deadline = Instant::now() + Duration::from_secs(20);
        while Instant::now() < deadline {
            if let Some(st) = rpc.signature_status(&sig)? {
                return st.map(|_| sig.clone()).map_err(|e| format!("rejected: {e}"));
            }
            std::thread::sleep(Duration::from_millis(60));
        }
        Err(format!("not confirmed: {sig}"))
    }
}

#[derive(GodotClass)]
#[class(base = RefCounted)]
pub struct NetCore {
    base: Base<RefCounted>,
    shared: Arc<Shared>,
    tx: Sender<Out>,
    rx: Receiver<Out>,
    next_id: i64,
    room_gen: Arc<AtomicU64>,
    view_gen: Arc<AtomicU64>,
    last_room: Arc<Mutex<Option<Room>>>,
    input_tx: Sender<Ix>,
}

#[godot_api]
impl IRefCounted for NetCore {
    fn init(base: Base<RefCounted>) -> Self {
        let (tx, rx) = channel();
        let shared = Arc::new(Shared { kp: Keypair::generate(), tee: Mutex::new(None), base: Rpc::new(BASE_RPC), blockhash: Mutex::new(None) });
        let input_tx = Self::input_thread(shared.clone());
        NetCore { base, shared, tx, rx, next_id: 1, room_gen: Arc::new(AtomicU64::new(0)), view_gen: Arc::new(AtomicU64::new(0)), last_room: Arc::new(Mutex::new(None)), input_tx }
    }
}

fn parse_ix(me: Pk, a: &VarArray) -> Result<Vec<Ix>, String> {
    let s = |i: usize| a.get(i).map(|v| v.to::<GString>().to_string()).unwrap_or_default();
    let n = |i: usize| a.get(i).map(|v| v.to::<i64>()).unwrap_or(0);
    let room = n(1) as u64;
    let pk = |i: usize| Pk::parse(&s(i));
    Ok(match s(0).as_str() {
        "join" => {
            let mut name16 = [0u8; 16];
            let nm = s(3);
            let b = nm.as_bytes();
            name16[..b.len().min(12)].copy_from_slice(&b[..b.len().min(12)]);
            if let Some(v) = a.get(6) {
                let look: PackedByteArray = v.to();
                for (k, x) in look.as_slice().iter().take(3).enumerate() {
                    name16[13 + k] = *x;
                }
            }
            let ticket = (n(7) > 0).then(|| ix::ticket_pda(room, n(7) as u32, &me));
            vec![ix::join(me, room, n(2) as u8, name16, pk(4), n(5) as u32, ticket)]
        }
        "claim" => vec![ix::claim_room(me, room, n(2) as u8, n(3) != 0, n(4) as u32)],
        "claim_join" => {
            let mut name16 = [0u8; 16];
            let nm = s(5);
            let b = nm.as_bytes();
            name16[..b.len().min(12)].copy_from_slice(&b[..b.len().min(12)]);
            if let Some(v) = a.get(7) {
                let look: PackedByteArray = v.to();
                for (k, x) in look.as_slice().iter().take(3).enumerate() {
                    name16[13 + k] = *x;
                }
            }
            vec![ix::claim_room(me, room, n(2) as u8, n(3) != 0, n(4) as u32), ix::join(me, room, 0, name16, pk(6), n(4) as u32, None)]
        }
        "leave" => vec![ix::leave(me, room, n(2) as u8)],
        "kick" => vec![ix::kick(me, room, n(2) as u8, n(3) as u32)],
        "make_host" => vec![ix::make_host(me, room, n(2) as u8)],
        "set_mode" => vec![ix::set_mode(me, room, n(2) != 0, n(3) as u8)],
        "set_bots" => vec![ix::set_bots(me, room, n(2) as u8)],
        "set_size" => vec![ix::set_size(me, room, n(2) as u8)],
        "end_now" => vec![ix::end_now(me, room)],
        "expire_lobby" => vec![ix::expire_lobby(me, room)],
        "ask_start" => vec![ix::ask_start(me, room)],
        "heartbeat" => vec![ix::heartbeat(me, room)],
        "start" => vec![ix::start_match(me, room, n(2) as u8, rand::random())],
        "fallback_seed" => vec![ix::fallback_seed(me, room)],
        "finish" => vec![ix::compute_limit(800_000), ix::finish(me, room, pk(2).filter(|p| !p.is_default()))],
        "reset" => vec![ix::compute_limit(800_000), ix::reset(me, room)],
        "tick" => vec![ix::compute_limit(1_400_000 - (rand::random::<u32>() % 997)), tick_ix(room)],
        "set_look" => {
            let look: PackedByteArray = a.get(2).map(|v| v.to()).unwrap_or_default();
            let l = look.as_slice();
            vec![ix::set_look(me, room, [l.first().copied().unwrap_or(0), l.get(1).copied().unwrap_or(0), l.get(2).copied().unwrap_or(0)], n(3) as u8)]
        }
        k => return Err(format!("unknown instruction {k}")),
    })
}

fn tick_ix(room: u64) -> Ix {
    use blackout_chain::tx::w;
    let mut acc = vec![w(ix::room_pda(room)), w(ix::world_pda(room))];
    for s in 0..8u8 {
        acc.push(w(ix::view_pda(room, s)));
    }
    for p in ix::rec_pdas(room) {
        acc.push(w(p));
    }
    Ix { program: blackout_chain::PROGRAM_ID, accounts: acc, data: ix::disc("tick").to_vec() }
}

impl NetCore {
    fn input_thread(shared: Arc<Shared>) -> Sender<Ix> {
        let (tx, rx) = channel::<Ix>();
        // Only the newest input matters (each one carries the whole stick + buttons state and a
        // higher seq). Sending them one by one, each waiting for its HTTP round trip, let a queue
        // build up on phones: moves arrived seconds late and kept playing after you let go. So:
        // drop everything but the latest, and keep up to 3 sends in flight (the program ignores
        // an older seq that lands after a newer one).
        let inflight = Arc::new(std::sync::atomic::AtomicUsize::new(0));
        std::thread::spawn(move || {
            while let Ok(mut i) = rx.recv() {
                while let Ok(n) = rx.try_recv() {
                    i = n;
                }
                while inflight.load(Ordering::SeqCst) >= 3 {
                    std::thread::sleep(Duration::from_millis(4));
                    while let Ok(n) = rx.try_recv() {
                        i = n;
                    }
                }
                inflight.fetch_add(1, Ordering::SeqCst);
                let (sh, fl) = (shared.clone(), inflight.clone());
                std::thread::spawn(move || {
                    let _ = sh.send_er(&[i], false);
                    fl.fetch_sub(1, Ordering::SeqCst);
                });
            }
        });
        tx
    }
    fn spawn(&mut self, f: impl FnOnce(&Shared) -> Result<Data, String> + Send + 'static) -> i64 {
        let id = self.next_id;
        self.next_id += 1;
        let sh = self.shared.clone();
        let tx = self.tx.clone();
        std::thread::spawn(move || {
            let _ = tx.send(Out::Done(id, f(&sh)));
        });
        id
    }
}

#[godot_api]
impl NetCore {
    /// use the saved session key (32-byte seed, hex); empty: keep the fresh one
    #[func]
    fn use_seed(&mut self, hex: GString) {
        let h = hex.to_string();
        let mut seed = [0u8; 32];
        if h.len() == 64 {
            for i in 0..32 {
                seed[i] = u8::from_str_radix(&h[i * 2..i * 2 + 2], 16).unwrap_or(0);
            }
            let tee = Mutex::new(None);
            self.shared = Arc::new(Shared { kp: Keypair::from_seed(seed), tee, base: Rpc::new(BASE_RPC), blockhash: Mutex::new(None) });
            self.input_tx = Self::input_thread(self.shared.clone());
        }
    }
    #[func]
    fn seed_hex(&self) -> GString {
        self.shared.kp.seed().iter().map(|b| format!("{b:02x}")).collect::<String>().as_str().into()
    }
    #[func]
    fn pubkey(&self) -> GString {
        self.shared.kp.pubkey().to_string().as_str().into()
    }

    /// kinds: "login" · "rooms" [ids…] · "slot" · "send" [ix…] (confirmed) · "send_fast" [ix…]
    ///        · "board" · "balance"
    #[func]
    fn request(&mut self, kind: GString, args: VarArray) -> i64 {
        let me = self.shared.kp.pubkey();
        match kind.to_string().as_str() {
            "login" => self.spawn(|s| s.tee().map(|_| Data::None)),
            "rooms" => {
                let ids: Vec<u64> = args.iter_shared().map(|v| v.to::<i64>() as u64).collect();
                self.spawn(move |s| {
                    let (rpc, _) = s.tee()?;
                    let pdas: Vec<Pk> = ids.iter().map(|&i| ix::room_pda(i)).collect();
                    let datas = rpc.accounts(&pdas)?;
                    Ok(Data::Rooms(ids.iter().zip(datas).map(|(&i, d)| (i, d.and_then(|d| accounts::room(&d)))).collect()))
                })
            }
            "slot" => self.spawn(|s| s.tee()?.0.slot().map(Data::Slot)),
            "board" => self.spawn(|s| s.base.account(&ix::board_pda()).map(|d| Data::Board(d.unwrap_or_default()))),
            "balance" => self.spawn(move |s| s.base.balance(&me).map(Data::Balance)),
            // a staked seat's ticket: [room, wallet]. Returns JSON {match, have} when this key
            // already holds the ticket, or {match, tx} with a transaction for the wallet to sign
            // (it pays the stake + rent to the session key, which buys the ticket; one transaction).
            "stake_tx" => {
                let room = args.get(0).map(|v| v.to::<i64>()).unwrap_or(0) as u64;
                let wallet = args.get(1).and_then(|v| Pk::parse(&v.to::<GString>().to_string()));
                self.spawn(move |s| {
                    let wallet = wallet.ok_or("connect a wallet first")?;
                    let (tee, _) = s.tee()?;
                    let r = tee.account(&ix::room_pda(room))?.and_then(|d| accounts::room(&d)).ok_or("room not found")?;
                    let m = r.match_no + 1;
                    if s.base.account(&ix::ticket_pda(room, m, &me))?.is_some() {
                        return Ok(Data::Text(format!("{{\"match\":{m},\"have\":true}}")));
                    }
                    let rent = s.base.rent_exempt(ix::TICKET_LEN)?;
                    let min = s.base.rent_exempt(0)?;
                    let have = s.base.balance(&me)?;
                    let float = min + 50_000;
                    let lamports = r.stake + rent + float.saturating_sub(have);
                    let (bh, _) = s.base.latest_blockhash()?;
                    let mut tx = Tx::new(&[ix::system_transfer(wallet, me, lamports), ix::buy_ticket(me, room, m, wallet)], wallet, bh);
                    tx.sign(&s.kp);
                    use base64::Engine;
                    let b64 = base64::engine::general_purpose::STANDARD.encode(tx.serialize());
                    Ok(Data::Text(format!("{{\"match\":{m},\"tx\":\"{b64}\",\"lamports\":{lamports}}}")))
                })
            }
            // lights-on check: once a night is revealed its World is public. Re-run the program's
            // own seeding (blackout-core) from the revealed VRF seed and compare the zone schedule
            // and the opening circle with what the chain stored.
            "verify" => {
                let room = args.get(0).map(|v| v.to::<i64>()).unwrap_or(0) as u64;
                self.spawn(move |s| {
                    let (tee, _) = s.tee()?;
                    let r = tee.account(&ix::room_pda(room))?.and_then(|d| accounts::room(&d)).ok_or("room not found")?;
                    let w = tee.account(&ix::world_pda(room))?.and_then(|d| accounts::world(&d)).ok_or("the night isn't revealed yet")?;
                    if w.seeded == 0 {
                        return Err("this night has no seed yet".into());
                    }
                    let mut r2 = r;
                    let mut w2: blackout_core::state::World = bytemuck::Zeroable::zeroed();
                    blackout_core::sim::seed_match(&mut r2, &mut w2, w.seed);
                    let zones_ok = (0..4).all(|i| {
                        let (a, b) = (w.zone[i], w2.zone[i]);
                        a.start == b.start && a.end == b.end && a.x == b.x && a.y == b.y && a.r == b.r && a.dmg == b.dmg
                    });
                    let start_ok = w.start_x == w2.start_x && w.start_y == w2.start_y && w.start_r == w2.start_r;
                    let seed: String = w.seed.iter().map(|b| format!("{b:02x}")).collect();
                    Ok(Data::Text(format!("{{\"ok\":{},\"zones\":{zones_ok},\"start\":{start_ok},\"seed\":\"{seed}\"}}", zones_ok && start_ok)))
                })
            }
            // a transaction the wallet signed (base64): send it to Solana and wait for it
            "send_base" => {
                let b64 = args.get(0).map(|v| v.to::<GString>().to_string()).unwrap_or_default();
                self.spawn(move |s| {
                    use base64::Engine;
                    let raw = base64::engine::general_purpose::STANDARD.decode(b64).map_err(|e| e.to_string())?;
                    let sig = s.base.send_raw(&raw)?;
                    let deadline = Instant::now() + Duration::from_secs(45);
                    while Instant::now() < deadline {
                        if let Some(st) = s.base.signature_status(&sig)? {
                            return st.map(|_| Data::Sig(sig.clone())).map_err(|e| format!("failed on Solana: {e}"));
                        }
                        let _ = s.base.send_raw(&raw);
                        std::thread::sleep(Duration::from_millis(1500));
                    }
                    Err(format!("not confirmed: {sig}"))
                })
            }
            k @ ("send" | "send_fast") => {
                let confirm = k == "send";
                let mut all = vec![];
                for v in args.iter_shared() {
                    match parse_ix(me, &v.to::<VarArray>()) {
                        Ok(mut i) => all.append(&mut i),
                        Err(e) => return self.spawn(move |_| Err(e)),
                    }
                }
                self.spawn(move |s| s.send_er(&all, confirm).map(Data::Sig))
            }
            k => {
                let e = format!("unknown request {k}");
                self.spawn(move |_| Err(e))
            }
        }
    }

    /// the 20 Hz hot path: fire and forget, in order, on its own thread
    #[func]
    fn send_input(&mut self, room: i64, dx: i64, dy: i64, aim: i64, buttons: i64, seq: i64) {
        let i = ix::input(self.shared.kp.pubkey(), room as u64, dx.clamp(-127, 127) as i8, dy.clamp(-127, 127) as i8, (aim & 0xffff) as u16, (buttons & 0xffff) as u16, seq as u32);
        let _ = self.input_tx.send(i);
    }

    /// live updates for a room (lobby and night); a new call replaces the old stream
    #[func]
    fn watch_room(&mut self, room: i64) {
        let my = self.room_gen.fetch_add(1, Ordering::SeqCst) + 1;
        let (tx, sh, gen) = (self.tx.clone(), self.shared.clone(), self.room_gen.clone());
        let room = room as u64;
        std::thread::spawn(move || stream(sh, ix::room_pda(room), gen, my, move |d| tx.send(Out::Room(room, d)).is_ok()));
    }

    /// your View, once seated; a new call replaces the old stream
    #[func]
    fn watch_view(&mut self, room: i64, seat: i64) {
        let my = self.view_gen.fetch_add(1, Ordering::SeqCst) + 1;
        let (tx, sh, gen) = (self.tx.clone(), self.shared.clone(), self.view_gen.clone());
        std::thread::spawn(move || stream(sh, ix::view_pda(room as u64, seat as u8), gen, my, move |d| tx.send(Out::View(d)).is_ok()));
    }

    /// stop both streams (leaving a room)
    #[func]
    fn unwatch(&mut self) {
        self.room_gen.fetch_add(1, Ordering::SeqCst);
        self.view_gen.fetch_add(1, Ordering::SeqCst);
    }

    /// everything finished since the last call
    #[func]
    fn poll(&mut self) -> VarArray {
        let mut out = VarArray::new();
        while let Ok(o) = self.rx.try_recv() {
            match o {
                Out::Done(id, res) => {
                    let mut a = VarArray::new();
                    a.push(&"done".to_variant());
                    a.push(&id.to_variant());
                    match res {
                        Ok(d) => {
                            a.push(&true.to_variant());
                            a.push(&match d {
                                Data::None => Variant::nil(),
                                Data::Sig(s) => s.to_variant(),
                                Data::Slot(s) => (s as i64).to_variant(),
                                Data::Balance(b) => (b as i64).to_variant(),
                                Data::Text(t) => t.to_variant(),
                                Data::Board(b) => convert::board(&b).to_variant(),
                                Data::Rooms(rs) => {
                                    let mut arr = VarArray::new();
                                    for (id, r) in rs {
                                        if let Some(r) = r {
                                            arr.push(&convert::room(id, &r).to_variant());
                                        }
                                    }
                                    arr.to_variant()
                                }
                            });
                        }
                        Err(e) => {
                            a.push(&false.to_variant());
                            a.push(&e.to_variant());
                        }
                    }
                    out.push(&a.to_variant());
                }
                Out::Room(id, d) => {
                    if let Some(r) = accounts::room(&d) {
                        *self.last_room.lock().unwrap() = Some(r);
                        let mut a = VarArray::new();
                        a.push(&"room".to_variant());
                        a.push(&convert::room(id, &r).to_variant());
                        out.push(&a.to_variant());
                    }
                }
                Out::View(d) => {
                    if let Some(v) = accounts::view(&d) {
                        let r = *self.last_room.lock().unwrap();
                        let mut a = VarArray::new();
                        a.push(&"view".to_variant());
                        a.push(&convert::view(&v, r.as_ref()).to_variant());
                        out.push(&a.to_variant());
                    }
                }
            }
        }
        out
    }
}

/// one account's changes until its generation is replaced; reconnects if the socket drops
fn stream(sh: Arc<Shared>, acc: Pk, gen: Arc<AtomicU64>, my: u64, mut put: impl FnMut(Vec<u8>) -> bool) {
    while gen.load(Ordering::SeqCst) == my {
        let Ok((_, token)) = sh.tee() else {
            std::thread::sleep(Duration::from_secs(2));
            continue;
        };
        let Ok(sub) = ws::subscribe(&format!("{TEE_WS}/?token={token}"), acc) else {
            std::thread::sleep(Duration::from_secs(1));
            continue;
        };
        loop {
            if gen.load(Ordering::SeqCst) != my {
                return;
            }
            match sub.rx.recv_timeout(Duration::from_millis(400)) {
                Ok(d) => {
                    if !put(d) {
                        return;
                    }
                }
                Err(std::sync::mpsc::RecvTimeoutError::Timeout) => {}
                Err(_) => break, // socket closed: reconnect
            }
        }
    }
}
