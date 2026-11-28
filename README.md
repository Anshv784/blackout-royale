<div align="center">

<img src="docs/assets/banner.png" alt="BLACKOUT: nobody can see you" width="100%">

## A battle royale where nobody can see you, not even the chain

Up to 8 players drop into a dark map for five minutes. Every position, bullet and loot crate stays sealed inside MagicBlock's TEE, so no player, RPC node or block explorer can see where you are. When the lights come on, the whole night is made public and anyone can replay it.

<a href="https://app.dev3pack.xyz/"><img src="https://img.shields.io/badge/BUILT%20FOR-DEV3PACK%20UNIVERSITY%20HACKATHON-FF7A59?style=for-the-badge&labelColor=1b1d24" alt="Built for the Dev3pack University Hackathon"></a>
<a href="https://explorer.solana.com/address/Bnubudx8dh5skgYdmQSpWnnAap1vLiNeuydxJCTCLYNt?cluster=devnet"><img src="https://img.shields.io/badge/PROGRAM-SOLANA%20DEVNET-14F195?style=for-the-badge&labelColor=1b1d24" alt="Program on Solana devnet"></a>
<a href="docs/staking.md"><img src="https://img.shields.io/badge/STAKED%20NIGHTS-WINNER%20TAKES%20ALL-FFD166?style=for-the-badge&labelColor=1b1d24" alt="Winner takes all"></a>
<a href="docs/architecture.md"><img src="https://img.shields.io/badge/SIMULATION-20%20TICKS%2FS%20ON--CHAIN-B48CFF?style=for-the-badge&labelColor=1b1d24" alt="20 ticks a second"></a>

<img src="https://img.shields.io/badge/MagicBlock-Private%20ER%20(TEE)-7C3AED?style=flat-square&labelColor=2b2d35" alt="MagicBlock TEE">
<img src="https://img.shields.io/badge/MagicBlock-VRF-7C3AED?style=flat-square&labelColor=2b2d35" alt="MagicBlock VRF">
<img src="https://img.shields.io/badge/Anchor-1.0-512DA8?style=flat-square&labelColor=2b2d35" alt="Anchor">
<img src="https://img.shields.io/badge/Rust-program-CE422B?style=flat-square&logo=rust&logoColor=white&labelColor=2b2d35" alt="Rust">
<img src="https://img.shields.io/badge/React-Three.js-61DAFB?style=flat-square&logo=react&logoColor=61DAFB&labelColor=2b2d35" alt="React and Three.js">
<img src="https://img.shields.io/badge/TypeScript-client-3178C6?style=flat-square&logo=typescript&logoColor=white&labelColor=2b2d35" alt="TypeScript">
<img src="https://img.shields.io/badge/Android-Seeker%20%C2%B7%20MWA-3DDC84?style=flat-square&logo=android&logoColor=white&labelColor=2b2d35" alt="Android, Seeker, Mobile Wallet Adapter">
<img src="https://img.shields.io/badge/Godot-4-478CBF?style=flat-square&logo=godotengine&logoColor=white&labelColor=2b2d35" alt="Godot 4">
<img src="https://img.shields.io/badge/ElevenLabs-voice-000000?style=flat-square&labelColor=2b2d35" alt="Voice by ElevenLabs">

<br>

<img src="docs/assets/partners.png" alt="Dev3pack · Solana Mobile Seeker · MagicBlock · ElevenLabs" width="720">

<sub>Built for the <a href="https://app.dev3pack.xyz/">Dev3pack University Hackathon</a> · on <a href="https://solana.com">Solana</a> and the <a href="https://solanamobile.com/seeker">Solana Mobile Seeker</a> · powered by <a href="https://www.magicblock.xyz/">MagicBlock</a> · voiced by <a href="https://elevenlabs.io">ElevenLabs</a></sub>

</div>

---

## For judges: try it in 60 seconds

| | |
|---|---|
| 🎮 **Play in the browser** | **[blackout-royale.vercel.app](https://blackout-royale.vercel.app)**: press **PLAY NOW**, no wallet needed. Bots fill the empty seats. |
| 📱 **Play on Android (Seeker)** | **[Download the APK](https://github.com/Anshv784/blackout-royale/releases/latest)**: native app, same rooms as the web. |
| 🔒 **See the privacy for yourself** | On the site, open **How it works → Try to cheat**: the TEE serves the public Room but **refuses** the sealed World and other players' Views. |
| 📄 **Read the docs** | [Overview](docs/pdf/1-overview.pdf) · [Architecture](docs/pdf/3-architecture.pdf) · [Code Map](docs/pdf/2-code-map.pdf) (every integration point, with real code and line numbers) |
| ⛓️ **Check the chain** | Program [`Bnubudx8…CLYNt`](https://explorer.solana.com/address/Bnubudx8dh5skgYdmQSpWnnAap1vLiNeuydxJCTCLYNt?cluster=devnet) on Solana devnet |

### Tracks and where to look

| Track | What BLACKOUT does | Where to see it |
|---|---|---|
| **Best App Overall on Solana** | A real-time (20 ticks/s) battle royale with real hidden information, running entirely on-chain, with no game server. Staked tables pay the winner through a Magic Action. | [Architecture](docs/pdf/3-architecture.pdf) · [`programs/blackout`](programs/blackout/src) |
| **Best Seeker Mobile App** | A native Android app (Godot + Rust), not a web wrapper. It signs staked-table tickets with **Mobile Wallet Adapter** (Seed Vault, Phantom, Solflare), and moves are gasless. | [`mobile/`](mobile/) · [MWA plugin](mobile/android-plugin/plugin/src/main/java/xyz/blackoutroyale/wallet/BlackoutWallet.kt) · [APK](https://github.com/Anshv784/blackout-royale/releases/latest) |
| **Best Solana app built with ElevenLabs** | Every voice: an 18-line narrated story and a 15-line in-game announcer in one narrator voice, on web and Android. | [`announcer.ts`](app/src/game/announcer.ts) · [voice lines](app/public/voice/) · [section below](#voice-by-elevenlabs) |

---

## The idea

On-chain games usually have one big problem: everything on chain is public. In a shooter, that means anyone can read every player's position straight from an RPC node. Fog of war doesn't exist.

BLACKOUT runs the whole match inside a **MagicBlock Ephemeral Rollup on a Trusted Execution Environment (TEE)**. The full game state stays sealed inside the enclave. Each player gets a private **View** account that only their own session key can read, holding only what their character can actually see or hear. When the night ends, the lights come on: the full recording is made public, so anyone can replay the match and check that nobody cheated.

There's no game server. The rules, the bots, the zone and the hit detection are all Rust code in one Solana program, ticking 20 times a second.

## Screenshots

| A night in progress | The map (Tab) |
|---|---|
| ![In game](docs/assets/storm.jpg) | ![Map](docs/assets/map.jpg) |

| Your room | Lights on: results and replay |
|---|---|
| ![Lobby](docs/assets/lobby.jpg) | ![Results](docs/assets/verdict.jpg) |

| Operators | Gunsmith |
|---|---|
| ![Operators](docs/assets/operator.jpg) | ![Gunsmith](docs/assets/gunsmith.jpg) |

## How a night plays

1. **Sit down.** Create a room, join an open one, or enter a friend's code. Empty seats fill with bots.
2. **The lights go out.** A VRF seed rolls the spawns, the loot and the night's modifier. Nobody, including the host, can pick them.
3. **Hunt in the dark.** You see only your flashlight's cone and a small circle around you. Footsteps, gunshots and reloads give people away, a muzzle flash lights up the shooter, and standing under a street lamp makes you visible from far off. Halfway through, every flashlight dies for 10 seconds.
4. **The zone closes.** Stay inside it or bleed out.
5. **Lights on.** The winner is decided on chain, the recording goes public, and everyone can watch the replay.

**Two maps:** The Yard (containers, warehouses, floodlights) and The Meadow (open fields, hedgerows, a creek).
**Eight guns:** pistol, SMG, shotgun, assault rifle, marksman rifle, bolt sniper, LMG and a silent crossbow.
**Six gadgets:** frag, smoke, flashbang, decoy, sensor and night vision.
**Night modifiers:** Fog Night, Hunter's Moon, Sniper Night, No Lamps, Gadget Night, and One Light (one flashlight in the whole map, which passes to whoever kills its carrier).
**Modes:** solo or duos, 2 to 8 seats, easy, medium or hard bots.

Full rules: [docs/gameplay.md](docs/gameplay.md).

## Voice by ElevenLabs

Every voice in BLACKOUT was made with **[ElevenLabs](https://elevenlabs.io)**, in one narrator voice:

- **The story intro**: 18 narrated lines that open the game (`app/public/story/`).
- **The announcer**: during a night, the same voice calls out the big moments: *"First blood." "Three remain." "Two left. Only one walks out." "Blackout in ten seconds." "The zone is moving." "Final circle." "You are the kill leader. They are coming for you." "Last one standing."* (15 lines in `app/public/voice/`, played by `app/src/game/announcer.ts`; the Android app plays the same lines.)

The announcer follows the master volume and mute.

## On your phone (Solana Mobile · Seeker)

BLACKOUT also comes as a **native Android app** in [`mobile/`](mobile/), built for the Seeker: Godot for the game, Rust for the rules and the Solana client, and Solana Mobile's **Mobile Wallet Adapter** for the phone wallet (Phantom, Solflare, Seed Vault). It plays in the same rooms as the web game, so phone and browser players meet in the same lobbies. The APK is on the [Releases](https://github.com/Anshv784/blackout-royale/releases) page.

## Staked nights: winner takes all

Two tables are played for real SOL: **0.01 SOL** and **0.05 SOL** a seat.

- Each player buys a ticket. The stake goes into the table's on-chain bank account.
- Staked tables are humans only. No bots.
- When the night ends, the rollup commits the result to Solana, and a **Magic Action** runs `settle` in the same step. It pays the **entire pot** to the winner's wallet.
- **There is no house fee.** Nothing is taken out of the pot.
- If a night is called off before anyone wins, every seated ticket carries over to a later night at the same stake.

How the money is kept safe: [docs/staking.md](docs/staking.md).

## Architecture at a glance

```mermaid
flowchart LR
    P["🎮 <b>Player</b><br/>browser · React + Three.js<br/><br/>session key signs every move<br/>wallet only buys tickets"]
    T["🔒 <b>MagicBlock rollup in a TEE</b><br/><br/>World · sealed true positions<br/>View × 8 · one per player<br/>Recorder · sealed until lights on<br/>crank 20 ticks/s · VRF seed"]
    S["◎ <b>Solana</b><br/><br/>rooms · banks · tickets<br/>settle · leaderboard"]
    W(["🏆 Winner"])

    P -- "moves & shots" --> T
    T -. "your View only" .-> P
    P -- "buy_ticket" --> S
    T -- "lights on:<br/>commit + Magic Action" --> S
    S -- "whole pot" --> W
```

Deep dive: [docs/architecture.md](docs/architecture.md).

## Live on devnet

| | Address |
|---|---|
| Program | [`Bnubudx8dh5skgYdmQSpWnnAap1vLiNeuydxJCTCLYNt`](https://explorer.solana.com/address/Bnubudx8dh5skgYdmQSpWnnAap1vLiNeuydxJCTCLYNt?cluster=devnet) |
| Admin / upgrade authority | [`R1XNVTfYJLLkH26gy1YmKTwRSDE5SJkgvkHGvVShURr`](https://explorer.solana.com/address/R1XNVTfYJLLkH26gy1YmKTwRSDE5SJkgvkHGvVShURr?cluster=devnet) |
| Leaderboard | [`3HWSNqZtMhMBbUY4Nj3bYPg79KLGRLSjGeQBkDvp3hda`](https://explorer.solana.com/address/3HWSNqZtMhMBbUY4Nj3bYPg79KLGRLSjGeQBkDvp3hda?cluster=devnet) |

Every room address is listed in [docs/addresses.md](docs/addresses.md).

## Quick start

```bash
# play locally against the devnet deployment
cd app
npm install
npm run dev          # http://localhost:5173
```

You can play as a guest straight away: the browser makes a throwaway session key, and rollup transactions are free. A wallet is only needed for staked tables.

To build and deploy your own copy of the program, see [docs/deploy.md](docs/deploy.md).

## Repository layout

```
programs/blackout/     Anchor program: rules, simulation, money (Rust)
  src/sim/             the game simulation (movement, vision, bots, zone, loot)
  src/instructions/    admin, lobby, night, stake, setup
app/                   the game client (React, Three.js, Vite)
  src/chain/           program client, account layouts, IDL
  src/game/            session, input, audio, verification
  src/scene/           3D maps, characters, effects
  src/ui/              screens and HUD
shared/                map source files shared by program and client
scripts/               admin, deploy and end-to-end test scripts
worker/                Cloudflare Worker: static hosting + small API
mobile/                native Android app (Godot + Rust + Mobile Wallet Adapter)
docs/                  documentation
```

## Documentation

| Doc | What's in it |
|---|---|
| [Gameplay](docs/gameplay.md) | Controls, vision and sound, weapons, gadgets, the zone, modifiers |
| [Architecture](docs/architecture.md) | Accounts, the TEE, sessions, ticks, VRF, the reveal |
| [Staked nights](docs/staking.md) | Tickets, the bank, settle, carry-over, safety checks |
| [Development](docs/development.md) | Running locally, tests, project scripts |
| [Deploying](docs/deploy.md) | Building, deploying the program, creating rooms |
| [Addresses](docs/addresses.md) | Every devnet account |
| [PDFs](docs/pdf/) | Overview, Architecture and Code Map as printable documents |

## Tests

```bash
cargo test --manifest-path programs/blackout/Cargo.toml   # simulation + rules (49 tests)
npx tsx scripts/e2e_money.ts 900                          # real-money rules on devnet
npx tsx scripts/e2e_lobby.ts 4 8                          # lobby time limits on devnet
```

## Hackathon

BLACKOUT is built for the **[Dev3pack University Hackathon](https://app.dev3pack.xyz/)**. The home screen links to the hackathon and to [MagicBlock](https://www.magicblock.xyz/), whose Ephemeral Rollups, TEE privacy, VRF and cranks the game runs on.

## Built with

- [Solana](https://solana.com) and [Anchor](https://www.anchor-lang.com)
- [MagicBlock](https://www.magicblock.xyz/): Ephemeral Rollups, TEE access control, VRF and cranks
- [ElevenLabs](https://elevenlabs.io): the story narration and the in-game announcer
- [React Three Fiber](https://r3f.docs.pmnd.rs), [three.js](https://threejs.org) and [Vite](https://vite.dev)
