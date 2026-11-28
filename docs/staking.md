# Staked nights

Two tables are played for real SOL:

| Table | Room | Stake a seat |
|---|---|---|
| Low | 11 | 0.01 SOL |
| High | 12 | 0.05 SOL |

**Winner takes all.** The winner gets the whole pot, and there is no house fee. Staked tables are humans only, with no bots.

## The flow

```mermaid
sequenceDiagram
    autonumber
    actor P as Player wallet
    participant S as Solana (program)
    participant T as TEE rollup
    participant M as Magic Action
    P->>S: buy_ticket (stake goes to the Bank)
    P->>T: join (ticket checked)
    T->>T: countdown, VRF seed, the night (20 ticks/s)
    T->>S: finish: commit the room
    S->>M: settle runs right after the commit
    M->>S: count the used tickets, mark them spent
    M->>P: the whole pot to the winner's payout wallet
    M->>S: leaderboard + NightRecord event
```

1. **`buy_ticket`** (signed by the player's wallet on Solana): creates a `Ticket` PDA for this table and match, and moves the stake into the table's `Bank`. The ticket names the **payout wallet** that would receive the winnings.
2. **`join`** (on the rollup): the player sits down. The program checks there's an unused ticket for this seat.
3. **The countdown.** A staked table has no host. It starts on its own when it's full, or 60 seconds after the last staker sat down. The countdown restarts only when someone new sits down, and it never runs longer than 3 minutes from the first countdown.
4. **The map** is drawn from the night's VRF seed, so nobody picks it.
5. **`finish`**: when the night ends, the room is committed to Solana together with a **Magic Action**: an instruction MagicBlock runs on Solana right after the commit lands.
6. **`settle`** (the Magic Action): adds up the tickets this match used, takes exactly that amount out of the bank, and pays it all to the winner's payout wallet. It also writes the night onto the leaderboard and logs a `NightRecord` event.

## Why the money is safe

| Risk | What stops it |
|---|---|
| Someone calls `settle` directly with a fake result | `settle` only runs when the room's escrow PDA signs, and only MagicBlock's delegation program can sign for it, right after a real commit. |
| Settle pays the same night twice | the bank records the last paid match (`paid_match`); a second settle for it does nothing. |
| A loser leaves their ticket out of settle and refunds it later | `finish` works out every seated ticket's address itself. The caller can't choose which tickets go in. |
| Paying out to the wrong wallet | `finish` and `settle` both check the winner account against the payout wallet stored for the winning seat. |
| The host ends a staked night early to win it | `end_now` is refused on staked tables. |
| Joining and leaving to inflate the pot | the pot is one stake per seated ticket, counted from the tickets themselves. |
| A winner wallet that can't receive SOL | a winner whose payout account has become a program counts as no winner, so nothing gets stuck. |
| A night still running when its tickets expire | a staked night still running 5 minutes before its earliest ticket expires is called off. |
| Settle arriving late and finding a smaller bank | an expired ticket can only move to a later night 24 hours after it expired, unless its night already paid out. |

## When there's no winner

If a night is called off (VRF never answered, or it ran too close to ticket expiry), **stakes are not refunded**. Instead:

- **`reuse_ticket`** carries an unused ticket over to the next night at any table with the same stake. The stake moves from one bank to the other. No new stake is needed.
- **`close_ticket`** closes a ticket that a settled night used up, and returns its rent to the player.

The client does both on its own in the background: it reclaims ticket rent and carries unused tickets forward.

## Keeping the tables running

Every staked night commits once to Solana, and the rollup charges the room a small fee for that commit. Each staked table therefore has its own SOL balance inside the rollup.

- The **table fund** (a system-owned PDA) holds SOL that the admin tops up.
- **`refill_table`** moves 0.02 SOL from the fund into a staked table's rollup wallet. Anyone can send it, but the SOL can only ever go to one of this game's staked tables. Seated players' browsers send it on their own when a table runs low.
- The fund never takes anything from pots.

`npx tsx scripts/admin.ts fund` shows the fund and both tables' balances.

## Leaderboard

The `Board` account ranks wallets by staked wins, then SOL won, then kills. It holds 60 wallets. When it's full, a newcomer gets on by winning a night, replacing the entry with the fewest wins. Only real wallet-linked humans are listed. The board shows on the Leaderboard page and can be checked on the Solana explorer.

## Fair play

Every staked night logs a `NightRecord` event: who sat where, who killed whom, and the winner. `npx tsx scripts/admin.ts fairplay` reads those records and flags wallets worth a closer look, such as pairs that never shoot each other or unusually high win rates. It only flags; it never blocks anyone.
