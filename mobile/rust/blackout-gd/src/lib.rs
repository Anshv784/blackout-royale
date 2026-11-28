//! BLACKOUT's native core for Godot: the shared rules (blackout-core) exposed to the game scenes.
use godot::prelude::*;

mod map;
mod night;
mod convert;
mod net;

struct BlackoutExtension;

#[gdextension]
unsafe impl ExtensionLibrary for BlackoutExtension {}
