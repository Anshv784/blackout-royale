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

</div>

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
