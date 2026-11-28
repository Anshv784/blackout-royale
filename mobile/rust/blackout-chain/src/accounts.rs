//! Account decoding: the program's own structs (blackout-core::state), read straight from bytes.
//! Room / Board carry Anchor's 8-byte tag first; World / View are raw.
use blackout_core::state::{Board, Room, View, World};

fn read<T: bytemuck::Pod>(data: &[u8], offset: usize) -> Option<T> {
    let n = core::mem::size_of::<T>();
    (data.len() >= offset + n).then(|| bytemuck::pod_read_unaligned(&data[offset..offset + n]))
}
pub fn room(data: &[u8]) -> Option<Room> {
    read(data, 8)
}
pub fn board(data: &[u8]) -> Option<Board> {
    read(data, 8)
}
pub fn view(data: &[u8]) -> Option<View> {
    read(data, 0)
}
pub fn world(data: &[u8]) -> Option<World> {
    read(data, 0)
}
