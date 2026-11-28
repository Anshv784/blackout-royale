//! The two maps, straight from the program's generated tables (gen.rs).
use blackout_core::gen::*;
use godot::prelude::*;

#[derive(GodotClass)]
#[class(init, base = RefCounted)]
pub struct BlackoutMap {
    base: Base<RefCounted>,
}

fn walls(map: i64) -> &'static [u64; 48] {
    if map == 1 {
        &WALLS_MEADOW
    } else {
        &WALLS
    }
}

#[godot_api]
impl BlackoutMap {
    #[func]
    fn width() -> i64 {
        MAP_W as i64
    }
    #[func]
    fn height() -> i64 {
        MAP_H as i64
    }
    /// true where a wall stands (tile x, y)
    #[func]
    fn is_wall(map: i64, x: i64, y: i64) -> bool {
        if x < 0 || y < 0 || x >= MAP_W as i64 || y >= MAP_H as i64 {
            return true;
        }
        (walls(map)[y as usize] >> x) & 1 == 1
    }
    /// every wall tile as Vector2i, for building the level in one pass
    #[func]
    fn wall_tiles(map: i64) -> Array<Vector2i> {
        let mut out = Array::new();
        for y in 0..MAP_H {
            for x in 0..MAP_W {
                if (walls(map)[y as usize] >> x) & 1 == 1 {
                    out.push(Vector2i::new(x, y));
                }
            }
        }
        out
    }
    #[func]
    fn lamps(map: i64) -> Array<Vector2i> {
        let l: &[(u8, u8)] = if map == 1 { &LAMPS_MEADOW } else { &LAMPS };
        l.iter().map(|&(x, y)| Vector2i::new(x as i32, y as i32)).collect()
    }
    #[func]
    fn spawns(map: i64) -> Array<Vector2i> {
        let l: &[(u8, u8)] = if map == 1 { &SPAWNS_MEADOW } else { &SPAWNS };
        l.iter().map(|&(x, y)| Vector2i::new(x as i32, y as i32)).collect()
    }
    #[func]
    fn loot_spots(map: i64) -> Array<Vector2i> {
        let l: &[(u8, u8)] = if map == 1 { &LOOT_SPOTS_MEADOW } else { &LOOT_SPOTS };
        l.iter().map(|&(x, y)| Vector2i::new(x as i32, y as i32)).collect()
    }
}
