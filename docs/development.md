# Development

## Requirements

| Tool | Version used |
|---|---|
| Rust + Solana CLI (Agave) | solana-cli 3.1 |
| Anchor CLI | 1.1.2 (`anchor-lang` 1.0) |
| Node.js | 24 |
| Python 3 | for the map generator |

## Run the game locally

The app talks to the devnet deployment by default. You don't need to deploy anything to play.

```bash
npm install            # root: scripts and tests
cd app
npm install
npm run dev            # http://localhost:5173
```

Open the page and pick **Play as guest**. The browser makes a session key, and rollup transactions are free. To try a staked table you need a devnet wallet with a little SOL (Phantom, Backpack or Solflare, set to devnet).

### Environment variables (app, at build time)

| Variable | Default | Meaning |
|---|---|---|
| `VITE_CLUSTER` | devnet | `mainnet` switches the network, explorer links and slot timing |
| `VITE_PROGRAM_ID` | the IDL's address | play against a different deployment of the program |
| `VITE_BASE_RPC` | public devnet RPC | Solana RPC for tickets, banks and the leaderboard |

## Project scripts

All of these are run from the repository root with `npx tsx`.

| Script | What it does |
|---|---|
| `scripts/admin.ts` | create the leaderboard and rooms, check and refill the table fund, close rooms (see [deploy.md](deploy.md)) |
| `scripts/deploy.sh` | build and upgrade the devnet program, then copy the new IDL into the app |
| `scripts/e2e_money.ts <base>` | the real-money rules, end to end on devnet (uses 5 fresh room ids from `<base>`) |
| `scripts/e2e_lobby.ts <pub> <priv>` | the 5- and 10-minute lobby limits, on one public and one private room |
| `scripts/e2e_stake.ts` | one staked night with two funded players, paid by the Magic Action |
| `scripts/kick.ts` | push stuck rooms forward: finish ended rooms, reset revealed ones |
| `scripts/sweep_tickets.ts` | close every spent ticket and hand its rent back to its owner |
| `scripts/fairplay.ts` | read staked nights' records and flag wallets worth a look |
| `scripts/stats.ts` | read the anonymous player counter from the worker |
| `scripts/mirror.ts` | check that the client's movement prediction (`app/src/game/sim.ts`) matches the program |
| `scripts/gen.py` | regenerate the map tables (Rust and TypeScript) from `shared/*.txt` |
| `scripts/ui/*.ts` | browser runs with Playwright: playtests, phone layout, screenshots |

Scripts that sign as the admin read the key from `~/.config/solana/blackout-game-devnet.json`. Set `ADMIN_KEY=<path>` to use another one.

## Tests

### Program (Rust)

```bash
cargo test --manifest-path programs/blackout/Cargo.toml
```

This runs 49 tests: lobby limits, staked countdowns, ticket rules, bot behaviour, and a **golden test** that plays a whole night from a fixed seed and checks a fingerprint of the outcome. If you change gameplay on purpose, update the fingerprint in `sim/tests.rs`.

### On devnet

```bash
npx tsx scripts/e2e_money.ts 900      # 900-904 must be unused room ids
npx tsx scripts/e2e_lobby.ts 4 8      # a free public room and a free private room
```

The money test checks, among other things, that:

- the winner gets the whole pot, at both stakes
- neither the admin wallet nor the table fund takes anything
- a ticket the night didn't use is never refunded, but carries over
- the host can't end a staked night early
- joining and leaving can't inflate the pot
- a free night never touches Solana

The lobby test holds two rooms for over 10 minutes, so give it about 12 minutes.

### Screenshots

With `npm run dev` running:

```bash
npx tsx scripts/ui/readme_shots.ts        # writes docs/assets/*.jpg
```

## Changing the maps

Maps are text grids in `shared/map.txt` (The Yard) and `shared/map_meadow.txt` (The Meadow). After editing one:

```bash
python3 scripts/gen.py
```

This regenerates `programs/blackout/src/gen.rs` and `app/src/game/gen.ts`, so the program and the browser use the same walls.

## Code style

- The simulation is integer-only and deterministic. No floats in `sim/`.
- Any rule the client needs to predict or verify (movement, loot rolls) is mirrored in TypeScript. `scripts/mirror.ts` checks movement agrees.
- Account layouts are zero-copy (`#[account(zero_copy)]`). `app/src/chain/layout.ts` decodes them by hand, so a layout change needs both sides updated.
