// "Staked night": choose your table. Each one shows its stake, who's waiting and what's in the pot,
// read live from the rooms (nothing here is hard-coded).
import type { Room } from "../chain/layout";
import { ST_LOBBY, STATUS_NAME } from "../chain/layout";
import { STAKED_ROOMS } from "../config";
import { stakersSeated, stakedStartAt } from "../game/session";

const sol = (lamports: bigint) => {
  const n = Number(lamports) / 1e9;
  return n.toFixed(n < 0.1 ? 2 : 1).replace(/\.?0+$/, "");
};

export function StakeChoice({ rooms, reserved = {}, onPick, onClose }: { rooms: Record<number, Room | null>; reserved?: Record<number, boolean>; onPick: (id: number) => void; onClose: () => void }) {
  const tables = STAKED_ROOMS.map((id) => [id, rooms[id] ?? null] as const)
    .filter((t): t is readonly [number, Room] => !!t[1])
    .sort((a, b) => Number(a[1].stake - b[1].stake));
  return (
    <div className="room-closed sc-overlay" onClick={onClose}>
      <div className="room-closed-card stake-choice" onClick={(e) => e.stopPropagation()}>
        <div className="vc-kicker">STAKED NIGHT</div>
        <h2>Play with your friends</h2>
        <p>Pick a stake and you get a private code. Only friends with your code can sit at your table. Everyone puts in the same stake; the last one standing takes the whole pot. No fees.</p>
        <p className="sc-note">Stakes aren't refunded. Leave before the night starts and your ticket stays good for a later night at the same stake.</p>
        <div className="sc-list">
          {tables.length === 0 && <div className="sc-empty">Reading the tables…</div>}
          {tables.map(([id, r]) => {
            const seated = stakersSeated(r);
            const taken = !!reserved[id];
            const open = r.status === ST_LOBBY && seated < r.maxPlayers && !taken;
            const at = stakedStartAt(r);
            const left = at === null ? null : Math.max(0, Math.ceil(at - Date.now() / 1000));
            const state =
              taken
                ? "in use by a friends game"
                : r.status !== ST_LOBBY
                ? `night in progress (${STATUS_NAME[r.status]?.toLowerCase()})`
                : seated >= r.maxPlayers
                  ? "table full"
                  : seated === 0
                    ? "empty: be the first to sit"
                    : left !== null
                      ? `${seated} waiting · starts in ${left}s`
                      : `${seated} waiting for one more`;
            return (
              <button key={id} className={`sc-table ${open ? "" : "busy"}`} disabled={!open} onClick={() => onPick(id)}>
                <b>{sol(r.stake)} SOL</b>
                <span>
                  {seated}/{r.maxPlayers} seated · {state}
                </span>
                <em>{open ? `get a code · pot up to ${sol(r.stake * BigInt(r.maxPlayers))} SOL` : taken ? "have a code? join from the home screen" : "come back after this night"}</em>
              </button>
            );
          })}
        </div>
        <div className="row center wrap">
          <button className="btn" onClick={onClose}>
            CANCEL
          </button>
        </div>
      </div>
    </div>
  );
}
