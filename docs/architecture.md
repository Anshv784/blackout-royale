# Architecture

BLACKOUT has no game server. One Anchor program holds the rules, and it runs in two places:

- **Solana** (the base layer): rooms are created there, and the money lives there: banks, tickets, payouts and the leaderboard.
- **A MagicBlock Ephemeral Rollup running inside a TEE**: the match itself. Rooms are delegated to it, and it runs the simulation 20 times a second with no transaction fees.

## Accounts

| Account | Lives on | Visibility | Holds |
|---|---|---|---|
| `Room` | rollup (delegated) | public | lobby, seats, names, host, settings, scoreboard, kill feed, pot |
| `World` | rollup | **sealed** during the night | every player's position, health, ammo, bullets, loot, bot brains, the zone |
| `View` × 8 | rollup | **one player each** | what that seat can see and hear this tick |
| `Recorder` × 5 chunks | rollup | **sealed** until the reveal | every player's position, every tick, for the replay |
| `Bank` | Solana | public | a staked table's stakes; outstanding stake and ticket counts |
| `Ticket` | Solana | public | one player's paid seat for one match |
| `Board` | Solana | public | the staked-nights leaderboard (wins, kills, nights, SOL won) |
| table fund | Solana | public | a system-owned PDA that refills the staked tables' rollup wallets |

All of them are PDAs of the program. Seeds: `room`, `world`, `view`, `rec`, `bank`, `ticket`, `board3`, `table_fund`.

## Privacy: how "nobody can see you" works

```mermaid
flowchart TB
    subgraph TEE["Inside the TEE"]
        WD["World<br/>everyone's true position"]
        SIM["tick: sight cones, walls,<br/>smoke, lamps, sounds"]
        V0["View · seat 0"]
        V1["View · seat 1"]
        V7["View · seat 7"]
    end
    WD --> SIM
    SIM --> V0
    SIM --> V1
    SIM --> V7
    V0 -- "permission: player A's key" --> PA["Player A"]
    V1 -- "permission: player B's key" --> PB["Player B"]
    X["RPC node · explorer · other players"] -. "no permission" .-x WD
```

The rollup runs on a TEE validator, and MagicBlock's access-control program attaches a **permission** to every account:

- `Room` is readable by anyone holding a TEE auth token.
- `World` and the `Recorder` have a permission with **no members** while the night is live, so nobody can read them, not even the room's host.
- Each `View` has exactly one member: the session key of the player sitting in that seat. When someone sits down, `join` rewrites that seat's permission.

Every tick, the program works out who can see and hear whom (sight cones, walls, smoke, lamps, muzzle flashes, footsteps) inside the enclave. It writes into each `View` only what that seat is allowed to know. An RPC node, a block explorer or a modified client can't learn anything more than that.

## Session keys

When the page loads, the browser makes a fresh keypair: the **session key**. It holds no SOL, and on the rollup it doesn't need any. It signs every move, shot and heartbeat silently, so there's never a wallet popup during a match.

A real wallet is only needed for **staked tables**. It signs once, to buy the ticket on Solana. The ticket names a **payout wallet**, and the winnings go only to that wallet.

## A night, step by step

```mermaid
flowchart LR
    A["claim_room<br/>host takes a slot"] --> B["join<br/>players sit down"]
    B --> C["start_match<br/>bots fill · VRF asked · crank starts"]
    C --> D["on_seed<br/>spawns · loot · modifier"]
    D --> E["tick × 6,000<br/>every 50 ms"]
    E --> F["finish<br/>lights on"]
    F -->|staked| G["commit + settle<br/>on Solana"]
    F -->|free| H["reset<br/>next night"]
    G --> H
```

1. **`claim_room`**: the host takes a free room slot. The room keeps its lobby clock.
2. **`join`**: players sit down. On a staked table, `join` checks the player's ticket.
3. **`start_match`**: bots fill the empty seats (free rooms only). It asks MagicBlock VRF for randomness and schedules a **crank** that calls `tick` every 50 ms inside the rollup.
4. **`on_seed`**: the VRF callback. The seed decides spawns, loot, the night's modifier and, on staked tables, the map. If VRF doesn't answer in time, a free room can fall back to a local seed (`fallback_seed`). A staked start is called off instead.
5. **`input`**: each player's moves (direction, aim, buttons, throw strength), signed by their session key.
6. **`tick`**: one step of the simulation: movement, bullets, gadgets, bots, the zone, sight and sound, and the Views and Recorder get updated. Players' browsers also send ticks as a backup clock in case the crank stalls.
7. **`finish`**: once the night has ended, it flips the World and Recorder permissions to public. On a staked table it also commits the Room to Solana with a Magic Action that calls `settle`.
8. **`reset`**: puts the room back in the lobby for the next night.

## The simulation

`programs/blackout/src/sim/` is plain Rust with no Solana types in its hot loop:

| File | What it does |
|---|---|
| `rules.rs` | the numbers: weapons, ranges, timings, loot odds, modifiers |
| `math.rs` | fixed-point movement, collision and line of sight on a tile map |
| `step.rs` | one tick: movement, bullets, damage, gadgets, the zone, downed and revive |
| `sight.rs` | who sees whom and who hears what, every tick |
| `bots.rs` | campers, stalkers and rushers that pick waypoints and fight |
| `seed.rs` | turns the VRF seed into spawns, loot and the night's modifier |
| `recorder.rs` | writes each tick into the Recorder for the replay |
| `tests.rs` | a "golden" test that runs a full night and checks a fingerprint of the result |

All maths is integer and deterministic. That makes the night replayable: after the reveal, the client (`app/src/game/verify.ts`) can replay the public recording against the same rules and check the result matches.

Maps live in `shared/` as text grids. `scripts/gen.py` turns them into Rust and TypeScript, so the program and the client always use the same map.

## The client

`app/` is a React + Vite app that draws the game with three.js through React Three Fiber.

| Folder | What's in it |
|---|---|
| `src/chain/` | `client.ts` (builds and sends every instruction), `layout.ts` (decodes the zero-copy accounts), the IDL |
| `src/game/` | `session.ts` (subscribes to your View, sends inputs, keeps the clock going), controls, audio, verification |
| `src/scene/` | the maps, characters, guns, lighting and effects |
| `src/ui/` | home, room, HUD, results, leaderboard, operator and gunsmith screens |

The client never gets the full World during a night. It draws only what arrives in your View. Everyone else is just dark.

## The worker

`worker/index.ts` is a Cloudflare Worker that serves the built app and two small APIs:

- `/api/friends/*`: holds a staked table for a group of friends while one of them has it open. This is a soft lock the site enforces; the program doesn't.
- `/api/seen` and `/api/stats`: an anonymous play counter, keyed by a hash of the session key.

The game itself doesn't need the worker. The app works on any static host.
