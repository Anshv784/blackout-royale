//! Chain structs → Godot dictionaries (shared by the offline night and the online one).
use blackout_core::sim::UNIT;
use blackout_core::state::*;
use godot::prelude::*;

pub fn v2(x: i32, y: i32) -> Vector2 {
    Vector2::new(x as f32 / UNIT as f32, y as f32 / UNIT as f32)
}

pub fn player(p: &PlayerState) -> VarDictionary {
    let mut d = VarDictionary::new();
    d.set("pos", v2(p.x, p.y));
    d.set("aim", p.aim as i64);
    d.set("alive", p.alive != 0);
    d.set("hp", p.hp as i64);
    d.set("armor", p.armor as i64);
    d.set("weapon", p.weapon as i64);
    d.set("mag", p.mag as i64);
    d.set("reload", p.reload as i64);
    d.set("flare", p.flare as i64);
    d.set("moved", p.moved as i64);
    d.set("hit_angle", p.hit_angle as i64);
    d.set("hit_tick", p.hit_tick as i64);
    d.set("last_shot", p.last_shot as i64);
    d
}

/// a View, plus the room's public part (zone, feed, alive count) when we have it
pub fn view(v: &View, room: Option<&Room>) -> VarDictionary {
    let mut d = VarDictionary::new();
    d.set("tick", v.tick as i64);
    d.set("seat", v.seat as i64);
    d.set("status", room.map(|r| r.status).unwrap_or(v.status) as i64);
    d.set("me", &player(&v.me));
    d.set("kills", v.kills as i64);
    d.set("place", v.place as i64);
    let mut ps = VarArray::new();
    for p in &v.players[..(v.n_players as usize).min(VIS_P)] {
        let mut e = VarDictionary::new();
        e.set("seat", p.seat as i64);
        e.set("pos", v2(p.x, p.y));
        e.set("aim", p.aim as i64);
        e.set("hp", p.hp as i64);
        e.set("weapon", p.weapon as i64);
        e.set("flags", p.flags as i64);
        ps.push(&e.to_variant());
    }
    d.set("players", &ps);
    let mut bs = VarArray::new();
    for b in &v.bullets[..(v.n_bullets as usize).min(VIS_B)] {
        bs.push(&Vector4::new(b.x as f32 / UNIT as f32, b.y as f32 / UNIT as f32, b.vx as f32 / UNIT as f32, b.vy as f32 / UNIT as f32).to_variant());
    }
    d.set("bullets", &bs);
    let mut ls = VarArray::new();
    for l in &v.loot[..(v.n_loot as usize).min(VIS_L)] {
        let mut e = VarDictionary::new();
        e.set("id", l.id as i64);
        e.set("pos", v2(l.x, l.y));
        e.set("kind", l.kind as i64);
        ls.push(&e.to_variant());
    }
    d.set("loot", &ls);
    let mut pings = VarArray::new();
    for p in v.pings.iter().filter(|p| p.tick != 0) {
        pings.push(&Vector4::new(p.tick as f32, p.angle as f32, p.kind as f32, p.dist as f32).to_variant());
    }
    d.set("pings", &pings);
    if let Some(r) = room {
        d.set("alive_count", r.alive_count as i64);
        d.set("zone", Vector3::new(r.zone_x as f32 / UNIT as f32, r.zone_y as f32 / UNIT as f32, r.zone_r as f32 / UNIT as f32));
        d.set("next_zone", Vector3::new(r.next_x as f32 / UNIT as f32, r.next_y as f32 / UNIT as f32, r.next_r as f32 / UNIT as f32));
        let mut feed = VarArray::new();
        for k in r.feed.iter().filter(|k| k.tick != 0) {
            feed.push(&Vector4::new(k.tick as f32, k.killer as f32, k.victim as f32, k.weapon as f32).to_variant());
        }
        d.set("feed", &feed);
    }
    d
}

fn name_of(n: &[u8; 16]) -> String {
    let end = n[..12].iter().position(|&c| c == 0).unwrap_or(12);
    String::from_utf8_lossy(&n[..end]).to_string()
}

pub fn room(id: u64, r: &Room) -> VarDictionary {
    let mut d = VarDictionary::new();
    d.set("id", id as i64);
    d.set("status", r.status as i64);
    d.set("match_no", r.match_no as i64);
    d.set("tick", r.tick as i64);
    d.set("stake", r.stake as i64);
    d.set("pot", r.pot as i64);
    d.set("host", r.host.to_string());
    d.set("max_players", r.max_players() as i64);
    d.set("cfg", r.cfg as i64);
    d.set("unlisted", r.cfg & (1 << 8) != 0);
    d.set("private_code", r.private_code as i64);
    d.set("ready_mask", r.ready_mask as i64);
    d.set("winner", r.winner as i64);
    d.set("alive_count", r.alive_count as i64);
    d.set("seed_revealed", r.seed_revealed as i64);
    d.set("start_slot", r.start_slot as i64);
    d.set("stake_deadline", r.stake_deadline);
    let mut seats = VarArray::new();
    for s in 0..MAXP {
        let mut e = VarDictionary::new();
        e.set("key", r.players[s].to_string());
        e.set("empty", r.players[s] == Default::default() && r.is_bot[s] == 0);
        e.set("bot", r.is_bot[s] != 0);
        e.set("name", name_of(&r.names[s]));
        e.set("look", &PackedByteArray::from(&r.names[s][13..16]));
        e.set("payout", r.payout[s].to_string());
        e.set("alive", r.alive[s] != 0);
        e.set("kills", r.kills[s] as i64);
        e.set("place", r.place[s] as i64);
        e.set("last_seen", r.last_seen[s] as i64);
        seats.push(&e.to_variant());
    }
    d.set("seats", &seats);
    d
}

/// the staked leaderboard (board3): every ranked wallet, best first (wins, then SOL won, then kills)
pub fn board(data: &[u8]) -> VarArray {
    let mut out = VarArray::new();
    let Some(b) = blackout_chain::accounts::board(data) else { return out };
    let mut es: Vec<&BoardEntry> = b.entries[..(b.count as usize).min(BOARD_SLOTS)].iter().filter(|e| e.games > 0).collect();
    es.sort_by(|a, c| c.wins.cmp(&a.wins).then(c.earned.cmp(&a.earned)).then(c.kills.cmp(&a.kills)));
    for e in es {
        let mut d = VarDictionary::new();
        d.set("key", e.key.to_string());
        d.set("name", name_of(&e.name));
        d.set("wins", e.wins as i64);
        d.set("kills", e.kills as i64);
        d.set("games", e.games as i64);
        d.set("best", e.best_place as i64);
        d.set("earned", e.earned as i64);
        out.push(&d.to_variant());
    }
    out
}
