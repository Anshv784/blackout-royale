# Deploying

This guide deploys the program to devnet, creates the rooms and points the app at them.

## 1. Keys

```bash
# the admin: pays for deploys, creates rooms, is the upgrade authority
solana-keygen new -o ~/.config/solana/blackout-game-devnet.json

# the program id
mkdir -p target/deploy
solana-keygen new -o target/deploy/blackout-keypair.json
```

Back both files up. Then put the two public keys into the code:

| File | What to set |
|---|---|
| `programs/blackout/src/lib.rs` | `declare_id!("<program id>")` |
| `programs/blackout/src/config.rs` | `ADMIN`: the admin's public key |
| `Anchor.toml` | `[programs.devnet] blackout = "<program id>"` |
| `app/src/chain/client.ts` | `TREASURY`: the admin's public key |

## 2. Build

```bash
cargo build-sbf --manifest-path programs/blackout/Cargo.toml
anchor idl build -o target/idl/blackout.json
cp target/idl/blackout.json app/src/idl/
```

Use `cargo build-sbf` rather than `anchor build`. `anchor build` rewrites `declare_id!` from whatever keypair is in `target/deploy`, which is easy to get wrong.

## 3. Deploy

The program is about 650 KB, so a deploy needs about **3.4 SOL** of rent, which you get back if you ever close the program. Fund the admin with about 4 SOL:

```bash
solana airdrop 2 -k ~/.config/solana/blackout-game-devnet.json -u https://rpc.magicblock.app/devnet
```

Then deploy:

```bash
solana program deploy target/deploy/blackout.so \
  --program-id target/deploy/blackout-keypair.json \
  -k ~/.config/solana/blackout-game-devnet.json \
  -u https://rpc.magicblock.app/devnet \
  --with-compute-unit-price 1000 --max-sign-attempts 100
```

Later upgrades: `scripts/deploy.sh` builds, upgrades and copies the IDL in one step. An upgrade can't make the program bigger than its first deploy without extending it first (`solana program extend`).

### Check what's live

```bash
solana program dump <program id> /tmp/live.so -u devnet
cmp <(head -c $(stat -f%z target/deploy/blackout.so) /tmp/live.so) target/deploy/blackout.so && echo same
```

## 4. Create the game's accounts

```bash
npx tsx scripts/admin.ts board                     # the leaderboard
npx tsx scripts/admin.ts rooms 1 2 3 4 5 6 7 8 9 10 # free rooms: 1-6 public, 7-10 private
npx tsx scripts/admin.ts room 11 0.01 0 0.05        # staked table, 0.01 SOL a seat
npx tsx scripts/admin.ts room 12 0.05 0 0.05        # staked table, 0.05 SOL a seat
npx tsx scripts/admin.ts fund 11 12                 # check the table fund and both tables
```

Each room is created on Solana, delegated to the TEE validator, and its sealed accounts (World, Views, Recorder and their permissions) are set up inside the rollup. The last number on a `room` line is the room's own SOL for MagicBlock's commit fees. Staked tables commit once per night, so give them more.

Which room ids are public, private or staked is set in `app/src/config.ts`.

Rough devnet costs:

| Item | SOL |
|---|---|
| program | ~3.32 |
| leaderboard | ~0.04 |
| free room | ~0.016 each |
| staked table | ~0.06 each |

## 5. Run the app

```bash
cd app
npm run dev           # local
npm run build         # static build in app/dist
```

`app/dist` can go on any static host. To serve it with the worker as well:

```bash
npx wrangler deploy   # uses wrangler.jsonc at the repo root
```

The worker's friends-table lock and play counter need a KV namespace bound as `CLAIMS` and a secret `ADMIN_TOKEN` (for `/api/stats`). Add these to `wrangler.jsonc` before deploying the worker. The game itself works without them.

## Admin commands

| Command | What it does |
|---|---|
| `admin.ts board` | create the leaderboard |
| `admin.ts rooms <ids…>` | create free rooms |
| `admin.ts room <id> <stake SOL> <code> [prefund SOL]` | create one room (a stake makes it a staked table) |
| `admin.ts fund [ids]` | show the table fund and each staked table's rollup balance |
| `admin.ts refill <ids>` | move 0.02 SOL from the fund into a staked table now |
| `admin.ts clear <ids>` | clear stale seats from rooms (needed before closing one) |
| `admin.ts close <ids>` | hand rooms back to Solana and take their SOL back |
| `admin.ts close-board` | close the leaderboard |
| `admin.ts drain-fund` | move the table fund's SOL back to the admin |
| `admin.ts fairplay [--all]` | flag wallets worth a look from staked nights' records |

To top up the table fund, send SOL to its address (see [addresses.md](addresses.md)).

## Mainnet

The program and the app can be built for mainnet:

- Program: `cargo build-sbf --manifest-path programs/blackout/Cargo.toml --features mainnet`. This switches the rollup slot timing (`SLOT_MS`) to mainnet's.
- App: set `VITE_CLUSTER=mainnet`, `VITE_PROGRAM_ID` and `VITE_BASE_RPC` at build time.
- `scripts/deploy-mainnet.sh` builds, prints the cost, and deploys only with `CONFIRM=yes`.

Before putting real money on it, move the upgrade authority and admin to a multisig or hardware wallet.
