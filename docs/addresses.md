# Devnet addresses

Everything below is on **Solana devnet**. Rooms are delegated to MagicBlock's devnet TEE (`devnet-tee.magicblock.app`).

## Program

| | Address |
|---|---|
| Program | [`Bnubudx8dh5skgYdmQSpWnnAap1vLiNeuydxJCTCLYNt`](https://explorer.solana.com/address/Bnubudx8dh5skgYdmQSpWnnAap1vLiNeuydxJCTCLYNt?cluster=devnet) |
| Program data | [`Fs73ymfcdndYm8SnPsbDTiDi3YnPHKcE9KfpbeJNbQBG`](https://explorer.solana.com/address/Fs73ymfcdndYm8SnPsbDTiDi3YnPHKcE9KfpbeJNbQBG?cluster=devnet) |
| Admin / upgrade authority | [`R1XNVTfYJLLkH26gy1YmKTwRSDE5SJkgvkHGvVShURr`](https://explorer.solana.com/address/R1XNVTfYJLLkH26gy1YmKTwRSDE5SJkgvkHGvVShURr?cluster=devnet) |

## Shared accounts

| | Address |
|---|---|
| Leaderboard (`board3`) | [`3HWSNqZtMhMBbUY4Nj3bYPg79KLGRLSjGeQBkDvp3hda`](https://explorer.solana.com/address/3HWSNqZtMhMBbUY4Nj3bYPg79KLGRLSjGeQBkDvp3hda?cluster=devnet) |
| Table fund (`table_fund`) | [`5Kni79yzDeViQHAJYnCcEZggztqYPsybRn5sUiRtiiCf`](https://explorer.solana.com/address/5Kni79yzDeViQHAJYnCcEZggztqYPsybRn5sUiRtiiCf?cluster=devnet) |

## Rooms

| Room | Kind | Address |
|---|---|---|
| 1 | public | `78Z1abNJdYSTvUp233mA7WEsGVUg35VcesChPy9XWdUm` |
| 2 | public | `HKN3GPyvwy85ZmXfWZktuc1m57BwGdRM1GQnbgDf5GjB` |
| 3 | public | `2YbzcwHzpBeQfCuBZWcw46FkpVymDSvurdPaS5FisMLV` |
| 4 | public | `4pUe6JyFaTvnt8iQAkVzoRAgYyBdJToQNoq7iAiJ4SF1` |
| 5 | public | `CQ4QRMDc8TZnhRWtkv93ShkhxHQm5F1Sj7pW4nw9C938` |
| 6 | public | `DC7SHSASpnpyUebNsGUC3tzo9T8rHtfLVPj8SWpqkVi5` |
| 7 | private | `CX2HTTpJZRFcef1HJPH1XmRRmbmusJ4UbirSXkRfXjfk` |
| 8 | private | `2Z74wkrDv8UuzLDHxbr6Yy6SSzje2s5ZmNsZhTcvHuzJ` |
| 9 | private | `AiBiwwAL4UUxbHq7LhtoyeE7Tv3t3qsA7XmXfwLBy3bC` |
| 10 | private | `7N3ZHM4AnUWuwm7jbQcjbf5uMaistJDeutBLt2nfQP6C` |
| 11 | staked, 0.01 SOL | `75uosxSFUxY2FKyTYAiJCmoRNcCiMmptv1feXAs1VVTZ` |
| 12 | staked, 0.05 SOL | `HsJXpa9oobb1UxwE1MgiDZnHnoZhGGRBNFosMMdaZs7F` |

Each room's other accounts (World, Views, Recorder, Bank, Tickets) are PDAs of the program. `app/src/chain/client.ts` derives them (`worldPda`, `viewPda`, `recPda`, `bankPda`, `ticketPda`).

## MagicBlock

| | Address |
|---|---|
| TEE validator | `MTEWGuqxUpYZGFJQcp8tLN7x5v9BSeoFHYWQQ3n3xzo` |
| Delegation program | `DELeGGvXpWV2fqJUhqcF5ZSYMS4JTLjteaAMARRSaeSh` |
| VRF queue (ephemeral) | `5hBR571xnXppuCPveTrctfTU7tJLSN94nq7kv7FRK5Tc` |
