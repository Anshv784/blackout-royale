# BLACKOUT for Android

A native Android version of BLACKOUT, built for Solana Mobile and the Seeker. It plays the same nights, in the same rooms, against the same devnet program as the web game: players on phones and in browsers meet in the same lobbies.

**Devnet only.** Package: `xyz.blackoutroyale.app`.

## How it's built

```mermaid
flowchart LR
    G["Godot 4<br/>3D, UI, touch controls"] --> R["Rust core (GDExtension)<br/>the program's own sim<br/>+ Solana client"]
    G --> K["Kotlin plugin<br/>Mobile Wallet Adapter"]
    R --> T["MagicBlock TEE rollup<br/>rooms, views, ticks"]
    R --> S["Solana devnet<br/>tickets, banks, leaderboard"]
    K --> W["Phantom · Solflare · Seed Vault"]
```

| Part | What it does |
|---|---|
| `godot/` | The game: maps, operators, guns, HUD, menus, touch controls, results, leaderboard, settings |
| `rust/blackout-core` | Compiles the on-chain program's own rules (`config.rs`, `gen.rs`, `state.rs`, `sim/`) unchanged, so the phone runs the same simulation as the chain |
| `rust/blackout-chain` | Solana client: session key, TEE auth token, account decoders, every instruction the game sends (checked against the program's IDL in tests) |
| `rust/blackout-gd` | The bridge Godot calls: requests, live room and view streams |
| `android-plugin/` | Kotlin plugin using Solana Mobile's `mobile-wallet-adapter-clientlib-ktx`: connect a wallet, sign the ticket for a staked table |

## Why native

- **Same rules as the chain.** No third copy of the game logic: the phone compiles the program's sim.
- **Phone speed.** Godot's mobile renderer, one draw call for the walls, baked animations: 45–60 FPS on a mid-range phone.
- **Real phone wallet.** Mobile Wallet Adapter hands the ticket transaction to Phantom, Solflare or Seed Vault on the Seeker. Moves during a night are signed silently by a session key, so no popups mid-fight.

## What's in it

- Practice against bots, offline
- Online nights on devnet: create a room, join an open one, or enter a friend's code
- Staked tables (0.01 and 0.05 devnet SOL) through the phone wallet: winner takes the whole pot
- Both maps (The Yard, The Meadow), all eight guns, gadgets, night modifiers
- Operators, outfits, Gunsmith with 28 skins, emote wheel
- The ElevenLabs announcer: first blood, final three, last two, zone moving, final circle, going down, the win
- Results screen, leaderboard, VERIFY (re-derives the night from its seed)
- Movable on-screen controls, settings for graphics, sound and controls

## Build

Requirements: Godot 4.5+, Rust with `cargo-ndk` and the `aarch64-linux-android` target, Android SDK + NDK, JDK 17.

```bash
# the wallet plugin (only after changing it)
cd android-plugin && gradle assembleRelease
cp plugin/build/outputs/aar/plugin-release.aar ../godot/addons/blackout_wallet/bin/blackout-wallet.aar

# the APK (builds the Rust core for arm64, then exports from Godot)
./build.sh            # → build/blackout-royale.apk
./build.sh install    # and install on a connected phone
```

Set `KEYSTORE` and `KEYSTORE_PASS_FILE` to sign with your own key.

### Run on desktop

```bash
cd rust && cargo build --release -p blackout-gd && cp target/release/libblackout_gd.dylib ../godot/bin/
godot --path godot
```

### End-to-end test

```bash
godot --path godot res://scenes/home.tscn -- --e2e
```

It claims a free room on devnet, plays a night against bots, reaches the results screen and comes back to the room.

### Tests

```bash
cd rust && cargo test
```
