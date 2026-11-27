//! The steps of one live tick that change the world, in the order they run.
use super::*;

pub fn zone_now(w: &World, t: u32) -> (i32, i32, i32, u32) {
    let (mut x, mut y, mut r) = (w.start_x, w.start_y, w.start_r);
    let mut dmg = 2;
    for ph in w.zone.iter() {
        if t < ph.start {
            break;
        }
        dmg = ph.dmg;
        if t >= ph.end || ph.end == ph.start {
            x = ph.x;
            y = ph.y;
            r = ph.r;
        } else {
            let k = (t - ph.start) as i64;
            let n = (ph.end - ph.start) as i64;
            x += ((ph.x - x) as i64 * k / n) as i32;
            y += ((ph.y - y) as i64 * k / n) as i32;
            r += ((ph.r - r) as i64 * k / n) as i32;
            break;
        }
    }
    (x, y, r, dmg)
}

pub fn damage(w: &mut World, killer: &mut [u32; MAXP], victim: usize, mut dmg: u32, src: u32, from_angle: u32, tick: u32) {
    let p = &mut w.players[victim];
    if p.alive == DOWNED {
        if killer[victim] == u32::MAX {
            killer[victim] = src;
        }
        return;
    }
    if p.alive == 0 || p.hp == 0 {
        return;
    }
    if p.armor > 0 {
        let a = p.armor.min(dmg);
        p.armor -= a;
        dmg -= a;
    }
    p.hp = p.hp.saturating_sub(dmg);
    p.hit_angle = (p.hit_angle & 0xffff_0000) | (from_angle & 0xffff);
    p.hit_tick = tick;
    if p.hp == 0 && killer[victim] == u32::MAX {
        killer[victim] = src;
    }
}


pub fn step_players(room: &Room, w: &mut World, killer: &mut [u32; MAXP], tick: u32) {
    let m = map_of(room);
    // 1. bots decide from what they saw last tick (one waypoint search per tick, see bot_think)
    let mut may_pick = true;
    for s in 0..MAXP {
        if room.is_bot[s] == 1 && w.players[s].alive == 1 {
            bot_think(w, room, s, tick, &mut may_pick);
        }
    }
    // 2. movement, aim, weapons
    // death crates: where the fallen lie. Solid to anyone on foot; a jump clears one, and bots step over.
    let mut boxes = [(0i32, 0i32); MAX_BOXES];
    let mut n_boxes = 0;
    for j in 0..MAXP {
        let seated = room.is_bot[j] == 1 || room.players[j] != anchor_lang::prelude::Pubkey::default();
        if seated && w.players[j].alive == 0 && n_boxes < MAX_BOXES {
            boxes[n_boxes] = (w.players[j].x, w.players[j].y);
            n_boxes += 1;
        }
    }
    for s in 0..MAXP {
        let mut p = w.players[s];
        if p.alive == 0 {
            continue;
        }
        let downed = p.alive == DOWNED;
        let (speed, sprinting, word) = move_step(p.moved, p.buttons, p.in_dx, p.in_dy, downed);
        let (vx, vy) = input_velocity_at(p.in_dx, p.in_dy, speed);
        let (ox, oy) = (p.x, p.y);
        let jumping = (word >> 4) & 0xf != 0;
        let solid: &[(i32, i32)] = if room.is_bot[s] == 1 || jumping { &[] } else { &boxes[..n_boxes] };
        move_body_boxes(m, &mut p.x, &mut p.y, vx, vy, solid);
        let moved = ox != p.x || oy != p.y;
        p.moved = moved as u32 | if sprinting && moved { word } else { word & !2 };
        let blind = blind_of(&p);
        if blind > 0 {
            p.hit_angle = (p.hit_angle & 0xffff) | ((blind - 1) << 16);
        }
        if downed {
            // bleeding out: armor counts down while you're on the floor
            p.armor = p.armor.saturating_sub(1);
            if p.armor == 0 && killer[s] == u32::MAX {
                killer[s] = if p.last_shot >= 1 && p.last_shot <= MAXP as u32 { p.last_shot - 1 } else { NO_SEAT };
            }
            w.players[s] = p;
            continue;
        }
        if room.is_bot[s] == 0 {
            let mut b = w.bots[s];
            // night vision wears off
            if b.wy > 0 {
                b.wy -= 1;
            }
            let (sec, sec_mag) = inv_sec(&b);
            let (g, n) = inv_gadget(&b);
            // swap guns
            if p.buttons & BTN_SWAP != 0 && p.cooldown == 0 && sec != 0 {
                let (cw, cm) = (p.weapon, p.mag);
                p.weapon = sec - 1;
                p.mag = sec_mag;
                p.reload = 0;
                p.cooldown = 8;
                inv_set(&mut b, cw + 1, cm, g, n);
            } else if p.buttons & BTN_GADGET != 0 && p.cooldown == 0 && g != 0 && n > 0 {
                if g == G_NVG {
                    b.wy = NVG_TICKS as i32;
                } else {
                    let (c, sn) = (cos(p.aim), sin(p.aim));
                    let bx = p.x + c * (PLAYER_R + 40) / 1024;
                    let by = p.y + sn * (PLAYER_R + 40) / 1024;
                    if !is_wall(m, bx >> 8, by >> 8) {
                        if let Some(slot) = w.bullets.iter().position(|q| q.ttl == 0) {
                            let v0 = throw_speed((p.buttons >> 8) & 0xff);
                            w.bullets[slot] = Bullet { x: bx, y: by, vx: c * v0 / 1024, vy: sn * v0 / 1024, owner: s as u32, ttl: THROW_TTL, dmg: 0, weapon: EFF_FLY + g };
                        }
                    }
                }
                p.cooldown = 12;
                let (sec2, sm2) = inv_sec(&b);
                inv_set(&mut b, sec2, sm2, if n > 1 { g } else { 0 }, n - 1);
            }
            w.bots[s] = b;
        }
        if p.flare > 0 {
            p.flare -= 1;
        }
        if p.cooldown > 0 {
            p.cooldown -= 1;
        }
        let wpn = &WEAPONS[p.weapon as usize];
        if p.reload > 0 {
            p.reload -= 1;
            if p.reload == 0 {
                p.mag = wpn.mag;
            }
        }
        if p.buttons & 2 != 0 && p.reload == 0 && p.mag < wpn.mag {
            p.reload = wpn.reload;
        }
        if p.buttons & 1 != 0 && p.cooldown == 0 && p.reload == 0 && p.mag > 0 {
            p.mag -= 1;
            p.cooldown = wpn.cooldown;
            p.last_shot = tick + 1;
            for _ in 0..wpn.pellets {
                let spread = if wpn.spread > 0 { rng_range(w, -(wpn.spread as i32), wpn.spread as i32) } else { 0 };
                let a = (p.aim as i32 + spread) as u32 & 0xffff;
                let (c, sn) = (cos(a), sin(a));
                let bx = p.x + c * (PLAYER_R + 40) / 1024;
                let by = p.y + sn * (PLAYER_R + 40) / 1024;
                if is_wall(m, bx >> 8, by >> 8) {
                    continue;
                }
                if let Some(slot) = w.bullets.iter().position(|b| b.ttl == 0) {
                    w.bullets[slot] = Bullet {
                        x: bx,
                        y: by,
                        vx: c * wpn.speed / 1024,
                        vy: sn * wpn.speed / 1024,
                        owner: s as u32,
                        ttl: wpn.ttl,
                        dmg: wpn.dmg,
                        weapon: p.weapon,
                    };
                    w.n_bullets_spawned = w.n_bullets_spawned.wrapping_add(1);
                }
            }
            if p.mag == 0 {
                p.reload = wpn.reload;
            }
        }
        w.players[s] = p;
    }
}

pub fn step_bullets(room: &Room, w: &mut World, killer: &mut [u32; MAXP], booms: &mut [(i32, i32); 4], n_booms: &mut usize, tick: u32) {
    let m = map_of(room);
    // 3. bullets
    for bi in 0..MAXB {
        let mut b = w.bullets[bi];
        if b.ttl == 0 {
            continue;
        }
        if b.weapon >= EFF_FLY {
            // a gadget: thrown ones fly, bounce and slow down; placed ones just tick down
            if b.weapon < EFF_SMOKE {
                fly_step(m, &mut b.x, &mut b.y, &mut b.vx, &mut b.vy);
            }
            b.ttl -= 1;
            if b.ttl == 0 && b.weapon < EFF_SMOKE {
                match b.weapon - EFF_FLY {
                    G_FRAG => {
                        for s in 0..MAXP {
                            let q = w.players[s];
                            if q.alive == 0 || same_team(room, s, b.owner as usize) {
                                continue;
                            }
                            let d2 = dist2(q.x, q.y, b.x, b.y);
                            if d2 <= (FRAG_R as i64).pow(2) && line_of_sight(m, b.x, b.y, q.x, q.y) {
                                let d = isqrt(d2 as u64) as u32;
                                let dmg = 10 + FRAG_DMG * (FRAG_R as u32 - d.min(FRAG_R as u32)) / FRAG_R as u32;
                                damage(w, killer, s, dmg, b.owner, atan2(q.y - b.y, q.x - b.x).wrapping_add(32768) & 0xffff, tick);
                            }
                        }
                        if *n_booms < 4 { booms[*n_booms] = (b.x, b.y); *n_booms += 1; }
                    }
                    G_FLASH => {
                        for s in 0..MAXP {
                            let q = w.players[s];
                            if q.alive == 0 {
                                continue;
                            }
                            let d2 = dist2(q.x, q.y, b.x, b.y);
                            // blinds anyone close who's looking anywhere near it
                            if d2 <= (FLASHBANG_R as i64).pow(2) && line_of_sight(m, b.x, b.y, q.x, q.y)
                                && (d2 <= (2 * UNIT as i64).pow(2) || angle_diff(q.aim, atan2(b.y - q.y, b.x - q.x)) <= 16384) {
                                w.players[s].hit_angle = (q.hit_angle & 0xffff) | (BLIND_TICKS << 16);
                            }
                        }
                        if *n_booms < 4 { booms[*n_booms] = (b.x, b.y); *n_booms += 1; }
                    }
                    G_SMOKE => { b.weapon = EFF_SMOKE; b.ttl = SMOKE_TICKS; }
                    G_DECOY => { b.weapon = EFF_DECOY; b.ttl = DECOY_TICKS; }
                    G_SENSOR => { b.weapon = EFF_SENSOR; b.ttl = SENSOR_TICKS; }
                    _ => {}
                }
            }
            w.bullets[bi] = b;
            continue;
        }
        'sub: for _ in 0..4 {
            b.x += b.vx / 4;
            b.y += b.vy / 4;
            if is_wall(m, b.x >> 8, b.y >> 8) {
                b.ttl = 0;
                break 'sub;
            }
            for s in 0..MAXP {
                if s as u32 == b.owner || same_team(room, s, b.owner as usize) {
                    continue;
                }
                let q = w.players[s];
                if q.alive == 0 {
                    continue;
                }
                if dist2(q.x, q.y, b.x, b.y) < ((PLAYER_R + 18) as i64).pow(2) {
                    let from = atan2(-b.vy, -b.vx);
                    damage(w, killer, s, b.dmg, b.owner, from, tick);
                    b.ttl = 0;
                    break 'sub;
                }
            }
        }
        if b.ttl > 0 {
            b.ttl -= 1;
        }
        w.bullets[bi] = b;
    }
}

pub fn step_pickups(room: &Room, w: &mut World, loot_events: &mut [(i32, i32); 4], n_loot_events: &mut usize) {
    // 4. pickups
    for li in 0..MAXL {
        let l = w.loot[li];
        if l.active == 0 {
            continue;
        }
        for s in 0..MAXP {
            let human = room.is_bot[s] == 0;
            let p = &mut w.players[s];
            if p.alive != 1 || dist2(p.x, p.y, l.x, l.y) > (PICK_R as i64).pow(2) {
                continue;
            }
            // bots don't carry gadgets
            if !human && (is_gadget_loot(l.kind) || l.kind == LOOT_GHILLIE) {
                continue;
            }
            if is_gadget_loot(l.kind) {
                let g = l.kind - LOOT_FRAG + 1;
                let b = &mut w.bots[s];
                let (sec, sm) = inv_sec(b);
                let (cg, cn) = inv_gadget(b);
                let n = if cg == g { (cn + if g == G_NVG { 1 } else { 2 }).min(4) } else if g == G_NVG { 1 } else { 2 };
                inv_set(b, sec, sm, g, n);
                w.loot[li].active = 0;
                if *n_loot_events < 4 {
                    loot_events[*n_loot_events] = (l.x, l.y);
                    *n_loot_events += 1;
                }
                break;
            }
            match l.kind {
                LOOT_MEDKIT => p.hp = (p.hp + 50).min(100),
                LOOT_ARMOR => p.armor = (p.armor + 50).min(100),
                LOOT_GHILLIE => w.bots[s].stuck = 1,
                LOOT_SMG | LOOT_SHOTGUN | LOOT_AR | LOOT_SNIPER | LOOT_DMR | LOOT_LMG | LOOT_XBOW => {
                    let wpn = loot_gun(l.kind).unwrap_or(W_SNIPER);
                    // a second gun goes in the free slot; with both full it replaces the one in hand
                    let full = WEAPONS[wpn as usize].mag;
                    if human && p.weapon != W_PISTOL {
                        let b = &mut w.bots[s];
                        let (sec, _) = inv_sec(b);
                        let (g, n) = inv_gadget(b);
                        if sec == 0 || sec - 1 == W_PISTOL {
                            inv_set(b, p.weapon + 1, p.mag, g, n);
                        }
                    }
                    p.weapon = wpn;
                    p.mag = full;
                    p.reload = 0;
                }
                LOOT_FLARE => p.flare = FLARE_TICKS,
                LOOT_DROP => {
                    // the good stuff: a Talon, a full vest, patched up
                    p.weapon = W_SNIPER;
                    p.mag = WEAPONS[W_SNIPER as usize].mag;
                    p.reload = 0;
                    p.armor = 100;
                    p.hp = 100;
                }
                _ => {}
            }
            w.loot[li].active = 0;
            if *n_loot_events < 4 {
                loot_events[*n_loot_events] = (l.x, l.y);
                *n_loot_events += 1;
            }
            break;
