//! A whole night run on the phone with the program's own simulation (blackout-core::sim): you
//! against bots, no network. Practice mode, and the same code path the online night's prediction
//! will use. The scene only ever reads your View, so the fog of war is exactly the chain's.
use blackout_core::sim::*;
use blackout_core::state::*;
use blackout_core::Pubkey;
use godot::prelude::*;

#[derive(GodotClass)]
#[class(init, base = RefCounted)]
pub struct LocalNight {
    base: Base<RefCounted>,
    room: Option<Box<Room>>,
    world: Option<Box<World>>,
    views: Vec<View>,
    recs: Vec<Vec<u8>>,
    ended: bool,
}

fn vec2(x: i32, y: i32) -> Vector2 {
    // fixed point (256 per tile) to tiles
    Vector2::new(x as f32 / UNIT as f32, y as f32 / UNIT as f32)
}

fn player_dict(p: &PlayerState) -> VarDictionary {
    let mut d = VarDictionary::new();
    d.set("pos", vec2(p.x, p.y));
    d.set("aim", p.aim as i64);
    d.set("alive", p.alive != 0);
    d.set("hp", p.hp as i64);
    d.set("armor", p.armor as i64);
    d.set("weapon", p.weapon as i64);
    d.set("mag", p.mag as i64);
    d.set("reload", p.reload as i64);
    d.set("flare", p.flare as i64);
    d.set("hit_angle", p.hit_angle as i64);
    d.set("hit_tick", p.hit_tick as i64);
    d.set("last_shot", p.last_shot as i64);
    d
}

#[godot_api]
impl LocalNight {
    /// `seats`: 2..8 (you + bots), `bot_level`: 1 easy, 0 normal, 2 hard, `map`: 0 Yard, 1 Meadow
    #[func]
    fn start(&mut self, seed: i64, seats: i64, bot_level: i64, map: i64) {
        let mut room: Box<Room> = Box::new(bytemuck::Zeroable::zeroed());
        let mut world: Box<World> = Box::new(bytemuck::Zeroable::zeroed());
        let seats = seats.clamp(2, MAXP as i64) as usize;
        room.cfg = (seats as u32 & 0xff) | ((bot_level as u32 & 3) << 9) | if map == 1 { CFG_MEADOW } else { 0 };
        for s in 0..MAXP {
            if s == 0 {
                room.players[0] = Pubkey::new_from_array([7; 32]);
            } else if s < seats {
                room.is_bot[s] = 1;
            }
        }
        let mut sd = [0u8; 32];
        sd[..8].copy_from_slice(&(seed as u64).to_le_bytes());
        seed_match(&mut room, &mut world, sd);
        self.views = (0..MAXP).map(|_| bytemuck::Zeroable::zeroed()).collect();
        self.recs = (0..REC_CHUNKS).map(|_| vec![0u8; REC_LEN]).collect();
        self.room = Some(room);
        self.world = Some(world);
        self.ended = false;
    }

    /// your input for the next tick: dx/dy -127..127, aim 0..65535, buttons bit mask (as on chain)
    #[func]
    fn set_input(&mut self, dx: i64, dy: i64, aim: i64, buttons: i64) {
        if let Some(w) = self.world.as_mut() {
            let p = &mut w.players[0];
            p.in_dx = dx.clamp(-127, 127) as i32;
            p.in_dy = dy.clamp(-127, 127) as i32;
            p.aim = (aim as u32) & 0xffff;
            p.buttons = buttons as u32;
            p.in_seq = p.in_seq.wrapping_add(1);
            p.last_input_tick = w.tick;
        }
    }

    /// one 50 ms step; returns true once the night is over
    #[func]
    fn step(&mut self) -> bool {
        let (Some(room), Some(world)) = (self.room.as_mut(), self.world.as_mut()) else { return true };
        if self.ended {
            return true;
        }
        let mut refs: Vec<&mut View> = self.views.iter_mut().collect();
        let mut rr: Vec<&mut [u8]> = self.recs.iter_mut().map(|b| &mut b[..]).collect();
        self.ended = tick(room, world, &mut refs[..], &mut rr[..]).ended;
        self.ended
    }

    /// what seat 0 may know this tick (its View), plus the public room state (zone, feed, places)
    #[func]
    fn view(&self) -> VarDictionary {
        let mut d = VarDictionary::new();
        let (Some(room), Some(_)) = (self.room.as_ref(), self.world.as_ref()) else { return d };
        let v = &self.views[0];
        d.set("tick", v.tick as i64);
        d.set("status", room.status as i64);
        d.set("me", &player_dict(&v.me));
        d.set("kills", v.kills as i64);
        d.set("place", v.place as i64);
        d.set("alive_count", room.alive_count as i64);
        let mut ps = VarArray::new();
        for p in &v.players[..(v.n_players as usize).min(VIS_P)] {
            let mut e = VarDictionary::new();
            e.set("seat", p.seat as i64);
            e.set("pos", vec2(p.x, p.y));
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
            e.set("pos", vec2(l.x, l.y));
            e.set("kind", l.kind as i64);
            ls.push(&e.to_variant());
        }
        d.set("loot", &ls);
        let mut pings = VarArray::new();
        for p in v.pings.iter().filter(|p| p.tick != 0) {
            pings.push(&Vector4::new(p.tick as f32, p.angle as f32, p.kind as f32, p.dist as f32).to_variant());
        }
        d.set("pings", &pings);
        d.set("zone", Vector3::new(room.zone_x as f32 / UNIT as f32, room.zone_y as f32 / UNIT as f32, room.zone_r as f32 / UNIT as f32));
        d.set("next_zone", Vector3::new(room.next_x as f32 / UNIT as f32, room.next_y as f32 / UNIT as f32, room.next_r as f32 / UNIT as f32));
        let mut feed = VarArray::new();
        for k in room.feed.iter().filter(|k| k.tick != 0) {
            feed.push(&Vector4::new(k.tick as f32, k.killer as f32, k.victim as f32, k.weapon as f32).to_variant());
        }
        d.set("feed", &feed);
        d
    }

    /// after the night: every seat's place and kills (the lights-on verdict)
    #[func]
    fn results(&self) -> VarArray {
        let mut out = VarArray::new();
        if let Some(room) = self.room.as_ref() {
            for s in 0..MAXP {
                if room.players[s] == Pubkey::default() && room.is_bot[s] == 0 {
                    continue;
                }
                let mut e = VarDictionary::new();
                e.set("seat", s as i64);
                e.set("bot", room.is_bot[s] != 0);
                e.set("place", room.place[s] as i64);
                e.set("kills", room.kills[s] as i64);
                out.push(&e.to_variant());
            }
        }
        out
    }
}
