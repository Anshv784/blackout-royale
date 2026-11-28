import { MapPicker } from "./MapPicker";
import { friendlyError } from "../game/errors";
import { EmoteWheel } from "./EmoteWheel";
import { EMOTES, useLook } from "../game/look";
import { lazy, Suspense, useEffect, useMemo, useRef, useState } from "react";
import { PublicKey } from "@solana/web3.js";
import { Session, stakedStartAt, stakersSeated } from "../game/session";
import { useStore } from "../game/store";
import { client } from "../game/identity";
import { ST_LOBBY, ST_STARTING, ST_COUNTDOWN, ST_LIVE, ST_ENDED, ST_REVEALED, STATUS_NAME, BOT_LEVEL_NAME, lobbyDeadline, type Room } from "../chain/layout";
import { Hud } from "./Hud";
import { Reveal } from "./Reveal";
import { TouchControls, useTouch } from "./TouchControls";
import { LagCheck } from "./LagCheck";
import { fullscreenOnTouch } from "./Fullscreen";
import { controls } from "../game/controls";
import { ChainPanel } from "./ChainPanel";
import { Crosshair } from "./Crosshair";
import { roomLink, STALE_SLOTS } from "../config";
import { go } from "../App";
import { audio } from "../game/audio";
import { connectWallet, requireRealWallet, requireWallet } from "../game/wallet";
import { codeToText, newCode, seatElsewhere, sweepRooms, textToCode } from "../game/rooms";
import { AlreadyInRoom } from "./AlreadyInRoom";
import { forgetFriendCode, keepTable, myFriendCode, releaseTable, releaseTableOnExit, rememberFriendCode, reserveTable, reservedTables, tableForCode } from "../game/friends";
import { TopBar } from "./TopBar";
import type { SeatInfo } from "../scene/LobbyStage";

const GameScene = lazy(() => import("../scene/GameScene").then((m) => ({ default: m.GameScene })));
const LobbyStage = lazy(() => import("../scene/LobbyStage").then((m) => ({ default: m.LobbyStage })));
const Backdrop = lazy(() => import("../scene/Backdrop").then((m) => ({ default: m.Backdrop })));

const EMPTY = "11111111111111111111111111111111";
const flags = () => new URLSearchParams(window.location.hash.split("?")[1] ?? "");

export function RoomPage({ roomId }: { roomId: bigint }) {
  const touch = useTouch();
  const session = useMemo(() => new Session(roomId), [roomId]);
  const room = useStore((s) => s.room);
  const mySeat = useStore((s) => s.mySeat);
  const [err, setErr] = useState<string | null>(null);
  // the end of a night gets its moment: after a night you played, the game view stays up a few
  // seconds after the room flips to the reveal (longer if you won) before the replay takes over
  const sawLive = useRef(false);
  const endedAt = useRef<number | null>(null);
  const [, rerender] = useState(0);
  // per night: PLAY AGAIN puts the same room back in the lobby, and the next night gets its own moment
  if (room?.status === ST_LIVE) sawLive.current = true;
  else if (room?.status === ST_LOBBY) sawLive.current = false;
  const over = !!room && (room.status === ST_ENDED || room.status === ST_REVEALED);
  if (!over) endedAt.current = null;
  else if (endedAt.current === null) endedAt.current = performance.now();
  const lingerFor = room && mySeat !== null && room.winner === mySeat ? 6000 : 4000;
  // only for a seat at the table (someone just watching goes straight to the reveal)
  const linger =
    !!room && mySeat !== null && room.status === ST_REVEALED && sawLive.current && endedAt.current !== null && performance.now() - endedAt.current < lingerFor;
  useEffect(() => {
    if (!linger) return;
    const k = window.setTimeout(() => rerender((x) => x + 1), 400);
    return () => clearTimeout(k);
  });

  // once you're watching a replay it stays on your screen after the room reopens for the next night,
  // until you leave it or the next night starts
  const holding = useRef(false);
  if (room?.status === ST_REVEALED && !linger) holding.current = true;
  else if (room && room.status !== ST_LOBBY && room.status !== ST_REVEALED) holding.current = false;

  useEffect(() => {
    useStore.getState().set({ room: null, view: null, mySeat: null, reveal: null });
    session.start().catch((e) => setErr(friendlyError(e)));
    // test handles for scripts/ui (dev server only, never in the live build)
    if (import.meta.env.DEV) Object.assign(window as any, { __session: session, __controls: controls, __store: useStore, __look: useLook });
    const bye = () => {
      // walking away from a lobby frees your seat (and the room, if you were alone)
      if (session.room?.status === ST_LOBBY && session.mySeat !== null) session.leave().catch(() => {});
    };
    window.addEventListener("pagehide", bye);
    return () => {
      window.removeEventListener("pagehide", bye);
      bye();
      session.stop();
    };
  }, [session]);

  if (err) return <Center title="The Warden isn't answering" sub={err} />;
  if (!room) return <Center title="Opening the gate…" sub="authenticating with the Warden (MagicBlock TEE)" spinner />;

  const playing = mySeat !== null && ([ST_STARTING, ST_COUNTDOWN, ST_LIVE, ST_ENDED].includes(room.status) || linger);
  if ((room.status === ST_REVEALED && !linger) || (holding.current && room.status === ST_LOBBY))
    return (
      <Reveal
        session={session}
        onDone={() => {
          holding.current = false;
          rerender((x) => x + 1);
        }}
      />
    );
  if (playing)
    return (
      <div className={`game ${touch ? "touch" : ""}`}>
        <Suspense fallback={null}>
          <GameScene session={session} />
        </Suspense>
        <Hud session={session} />
        <TouchControls session={session} />
        {touch && (
          <div className="rotate-hint">
            <svg viewBox="0 0 24 24"><rect x="7" y="3" width="10" height="18" rx="2" /><path d="M20 9a8 8 0 0 1 0 6M4 9a8 8 0 0 0 0 6" /></svg>
            <b>TURN YOUR PHONE</b>
            <small>the night plays sideways</small>
          </div>
        )}
        <ChainPanel session={session} />
        <LagCheck session={session} />
        <Crosshair />
      </div>
    );
  if (room.status !== ST_LOBBY) return <Spectate room={room} />;
  return <Lobby session={session} room={room} />;
}

/** A free lobby can't wait forever: a public one starts itself with bots, a private one closes. */
function LobbyClock({ room }: { room: Room }) {
  const [, tick] = useState(0);
  useEffect(() => {
    const k = window.setInterval(() => tick((n) => n + 1), 1000);
    return () => clearInterval(k);
  }, []);
  const limit = lobbyDeadline(room);
  if (limit === null) return null;
  const left = Math.max(0, Math.ceil(limit - Date.now() / 1000));
  const t = `${Math.floor(left / 60)}:${String(left % 60).padStart(2, "0")}`;
  return (
    <div className={`lobby-clock ${left <= 30 ? "soon" : ""}`}>
      {room.unlisted ? (
        left > 0 ? (
          <>room closes in <b>{t}</b> unless the night starts</>
        ) : (
          "closing the room…"
        )
      ) : left > 0 ? (
        <>night starts by itself in <b>{t}</b> · bots fill the empty seats</>
      ) : (
        "starting the night…"
      )}
    </div>
  );
}

function Center({ title, sub, spinner }: { title: string; sub?: string; spinner?: boolean }) {
  return (
    <div className="center-screen">
      {spinner && <div className="warden-loader" />}
      <h2>{title}</h2>
      {sub && <p>{sub}</p>}
      <a className="back" onClick={() => go("/")}>
        ← back to the gate
      </a>
    </div>
  );
}

function Spectate({ room }: { room: Room }) {
  // a finished night nobody called finish on: do it, so the lights come on for everyone
  useEffect(() => {
    if (room.status === ST_ENDED) sweepRooms({ [Number(room.roomId)]: room }, 0);
  }, [room.status]);
  return (
    <div className="gate">
      <Suspense fallback={<div className="backdrop" />}>
        <Backdrop focus="lobby" />
      </Suspense>
      <div className="gate-shade" />
      <TopBar />
      <div className="spectate-card">
        <div className="kicker">
          <span className="dot red" /> ROOM {room.roomId.toString()} · NIGHT {room.matchNo} · {STATUS_NAME[room.status]}
        </div>
        <h2>The match is sealed.</h2>
        <p>
          <b>{room.aliveCount}</b> still alive. Spectators see nothing — every position lives in a TEE account with zero readers. The moment the last one falls, the lights come
          on and the full replay unlocks right here.
        </p>
        <div className="row">
          <button className="btn" onClick={() => go("/")}>
            BACK TO THE GATE
          </button>
        </div>
      </div>
    </div>
  );
}

function Lobby({ session, room }: { session: Session; room: Room }) {
  const name = useStore((s) => s.name);
  const toast = useStore((s) => s.toast);
  const mySeat = useStore((s) => s.mySeat);
  const wallet = useStore((s) => s.wallet);
  const [busy, setBusy] = useState<string | null>(null);
  const startAsk = useStore((s) => s.startAsk);
  const [askedAt, setAskedAt] = useState(0);
  const [, setNow] = useState(0);
  useEffect(() => {
    // the "asked" states fade after 15 s
    if (!startAsk && !askedAt) return;
    const k = window.setTimeout(() => setNow(Date.now()), 15100);
    return () => clearTimeout(k);
  }, [startAsk, askedAt]);
  const [fill, setFill] = useState(6);
  const [copied, setCopied] = useState(false);
  const quick = useRef(flags().get("quick") === "1");
  const invite = flags().get("invite") === "1";
  const urlCode = textToCode(flags().get("code") ?? "");
  const autoDone = useRef(false);

  // mirror the on-chain host rule: a host who stopped heart-beating is replaced by the first live seat
  const nowSlot = Math.max(...room.lastSeen);
  const fresh = (i: number) => room.players[i].toBase58() !== EMPTY && room.isBot[i] === 0 && nowSlot - room.lastSeen[i] <= STALE_SLOTS;
  // the host is the room's creator; no hand-offs — if they're gone the room is closed
  const hostIdx = room.players.findIndex((p, i) => room.isBot[i] === 0 && room.host.toBase58() !== EMPTY && p.equals(room.host));
  const hostPresent = hostIdx >= 0 && fresh(hostIdx);
  const effectiveHost = hostPresent ? hostIdx : -1;
  // a staked table has no host (it starts itself): only free rooms have someone in charge
  const canStart = mySeat !== null && room.stake === 0n && hostIdx === mySeat;
  const closed = !hostPresent && room.stake === 0n && !canStart && !busy;
  // only people still here count (stale seats are cleared on-chain when the night starts)
  const humans = [0, 1, 2, 3, 4, 5, 6, 7].filter(fresh).length;
  const staked = room.stake > 0n;
  // private rooms: you need the code (from the creator's link, or typed in) to sit down
  const isPrivate = room.unlisted && room.privateCode !== 0;
  const codeText = isPrivate ? codeToText(room.privateCode) : "";
  const link = isPrivate ? `${roomLink(room.roomId)}?code=${codeText.replace("-", "")}` : roomLink(room.roomId);
  const friendsLink = (c: number | null) => (c ? `${roomLink(room.roomId)}?fc=${codeToText(c).replace("-", "")}` : roomLink(room.roomId));
  const [typed, setTyped] = useState("");
  const knownCode = textToCode(typed) ?? urlCode;
  const locked = isPrivate && mySeat === null && knownCode !== room.privateCode;
  // ---- friends-only staked table (soft lock via the worker: see game/friends.ts)
  const rid = Number(room.roomId);
  const [fcode, setFcode] = useState<number | null>(() => {
    const u = textToCode(flags().get("fc") ?? "");
    if (u) rememberFriendCode(rid, u);
    return u ?? myFriendCode(rid);
  });
  const [tableTaken, setTableTaken] = useState<boolean | null>(null);
  const [fTyped, setFTyped] = useState("");
  const [fErr, setFErr] = useState("");
  useEffect(() => {
    if (!staked) return;
    let dead = false;
    // a code from an earlier game may have lapsed: check it still opens this table
    if (fcode) tableForCode(fcode).then((t) => !dead && t !== rid && (forgetFriendCode(rid), setFcode(null)));
    const load = () => reservedTables([rid]).then((r) => !dead && setTableTaken(!!r[rid]));
    load();
    const t = setInterval(load, 8000);
    return () => {
      dead = true;
      clearInterval(t);
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [staked, rid]);
  // hold the table while anyone with the code has it open (seated or not); let it go when the
  // night is over. If the table lapsed meanwhile (everyone gone), the code is dropped.
  useEffect(() => {
    if (!staked || !fcode) return;
    if (room.status === ST_REVEALED) {
      releaseTable(rid, fcode, true);
      forgetFriendCode(rid);
      return;
    }
    const keep = () =>
      keepTable(rid, fcode).then((alive) => {
        if (!alive) {
          forgetFriendCode(rid);
          setFcode(null);
        }
      });
    keep();
    const t = setInterval(keep, 30_000);
    return () => clearInterval(t);
  }, [staked, fcode, room.status, rid]);
  // leaving a table nobody is sitting at frees it at once (exit button, back, closing the tab)
  const emptyRef = useRef(true);
  emptyRef.current = humans === 0 || (humans === 1 && mySeat !== null); // nobody sitting but (maybe) you
  const fcodeRef = useRef(fcode);
  fcodeRef.current = fcode;
  const stakedRef = useRef(staked);
  stakedRef.current = staked;
  const lobbyRef = useRef(true);
  lobbyRef.current = room.status === ST_LOBBY;
  // leaving a table nobody is sitting at frees it at once: the EXIT button, BACK, closing the tab.
  // (Not on unmount: the page rebuilds itself while the room loads.) Otherwise it lapses on its own.
  const releaseIfEmpty = async () => {
    if (stakedRef.current && fcodeRef.current && lobbyRef.current) {
      const c = fcodeRef.current;
      forgetFriendCode(rid);
      await releaseTable(rid, c);
    }
  };
  useEffect(() => {
    const bye = () => {
      // tell the worker you've gone; it frees the table once nobody has it open
      if (stakedRef.current && fcodeRef.current && lobbyRef.current) releaseTableOnExit(rid, fcodeRef.current);
    };
    // leaving the room page any other way (top menu, browser back): same as EXIT
    const away = () => {
      if (!window.location.hash.startsWith(`#/r/${rid}`)) bye();
    };
    window.addEventListener("pagehide", bye);
    window.addEventListener("hashchange", away);
    return () => {
      window.removeEventListener("pagehide", bye);
      window.removeEventListener("hashchange", away);
      // the page closing because you went elsewhere (the app swaps pages before "hashchange"
      // listeners here run); a rebuild while the room loads keeps this room's address, so it's not
      away();
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);
  const friendsLocked = staked && mySeat === null && !fcode && room.status === ST_LOBBY;
  const fCodeText = fcode ? codeToText(fcode) : "";
  const shareLink = staked ? friendsLink(fcode) : link;
  const tryFriendCode = async (text: string) => {
    const n = textToCode(text);
    if (!n) return;
    const t = await tableForCode(n);
    if (t === rid) {
      rememberFriendCode(rid, n);
      setFcode(n);
      setFErr("");
    } else setFErr(t === null ? "That code doesn't open a table. Check it with your friend." : "That code is for the other table.");
  };
  const startFriends = async () => {
    const r = await reserveTable(rid).catch(() => null);
    if (r === "busy") setTableTaken(true);
    else if (r) setFcode(r.code);
  };
  const [askKick, setAskKick] = useState<number | null>(null);
  // one room at a time: are you seated somewhere else?
  const [other, setOther] = useState<{ id: number; room: Room } | null>(null);
  const [showOther, setShowOther] = useState(false);
  useEffect(() => {
    if (mySeat !== null) return;
    seatElsewhere(Number(room.roomId)).then((o) => {
      setOther(o);
      if (o) setShowOther(true);
    });
  }, [room.roomId, mySeat]);
  const LEVELS = BOT_LEVEL_NAME.map((n) => n.toUpperCase());
  // you were seated, the host is still here, and you didn't leave: the host removed you
  const wasIn = useRef(false);
  const leaving = useRef(false);
  const [kicked, setKicked] = useState(false);
  useEffect(() => {
    if (mySeat !== null) wasIn.current = true;
    else if (wasIn.current && !leaving.current && hostPresent) setKicked(true);
  }, [mySeat]);

  // optimistic seat count so rapid clicks build on each other instead of re-sending the same value
  const [pendingSize, setPendingSize] = useState<number | null>(null);
  useEffect(() => {
    if (pendingSize !== null && room.maxPlayers === pendingSize) setPendingSize(null);
  }, [room.maxPlayers, pendingSize]);
  const size = pendingSize ?? room.maxPlayers;
  const resize = (n: number) => {
    setPendingSize(n);
    session.setSize(n).catch((e) => {
      setPendingSize(null);
      toast(friendlyError(e));
    });
  };
  const myLook = useLook((st) => st.look);
  const setLook = useLook((st) => st.set);
  const [lobbyEmote, setLobbyEmote] = useState(0);
  // the others' lobby emotes: a seat's counter (128-255, see set_look) changing means "play it now".
  // The value already there when the page opens is ignored.
  const killsKey = room.kills.join(",");
  const seenKills = useRef<number[] | null>(null);
  const [othersEmote, setOthersEmote] = useState<number[]>(() => Array(8).fill(0));
  useEffect(() => {
    const prev = seenKills.current;
    seenKills.current = room.kills.slice();
    if (!prev) return;
    const now = performance.now();
    let changed = false;
    const next = othersEmote.slice();
    room.kills.forEach((k, s) => {
      if (s !== mySeat && k >= 128 && k !== prev[s]) {
        next[s] = now;
        changed = true;
      }
    });
    if (changed) setOthersEmote(next);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [killsKey]);
  const [wheel, setWheel] = useState<{ x: number; y: number } | null>(null);
  useEffect(() => {
    const k = (e: KeyboardEvent) => {
      if ((e.target as HTMLElement)?.tagName === "INPUT") return;
      if (e.key.toLowerCase() === "b" && !e.repeat) setWheel({ x: window.innerWidth / 2, y: window.innerHeight * 0.45 });
    };
    window.addEventListener("keydown", k);
    return () => window.removeEventListener("keydown", k);
  }, []);
  const seats: SeatInfo[] = Array.from({ length: staked ? 8 : size }, (_, i) => {
    const taken = room.players[i].toBase58() !== EMPTY || room.isBot[i] === 1;
    return {
      name: room.names[i],
      look: i === mySeat ? myLook : room.looks[i],
      emoteAt: i === mySeat ? lobbyEmote : othersEmote[i] || undefined,
      taken,
      bot: room.isBot[i] === 1,
      me: i === mySeat,
      host: taken && i === effectiveHost,
      away: taken && room.isBot[i] === 0 && !fresh(i),
      canMakeHost: canStart && taken && room.isBot[i] === 0 && i !== mySeat && fresh(i),
      canKick: canStart && !staked && taken && room.isBot[i] === 0 && i !== mySeat,
      openHint: staked ? "stake to sit" : room.duos ? `team ${(i >> 1) + 1} · bot if empty` : undefined,
      team: room.duos ? (i >> 1) + 1 : undefined,
    };
  });

  const run = async (label: string, f: () => Promise<void>) => {
    audio.unlock();
    setBusy(label);
    try {
      await f();
    } catch (e: any) {
      toast(friendlyError(e));
    } finally {
      setBusy(null);
    }
  };

  const take = (seat?: number) =>
    other
      ? (setShowOther(true), Promise.resolve())
      : new Promise<void>((resolve) => (staked ? requireRealWallet : requireWallet)(() => resolve(doTake(seat))));
  const doTake = (seat?: number) =>
    run("join", async () => {
      if (staked) {
        const { provider } = await import("../game/wallet");
        const sol = provider();
        if (!sol) throw new Error("Staked tables need a Solana wallet, like Phantom. Install one and try again.");
        const pk = await connectWallet();
        await session.reclaimTickets();
        await session.buyTicket(sol);
        await session.join(name || "GHOST", new PublicKey(pk), 0, seat);
      } else {
        const w = useStore.getState().wallet;
        await session.join(useStore.getState().name || name || "GHOST", w ? new PublicKey(w) : null, isPrivate ? (knownCode ?? 0) : 0, seat);
      }
    });

  // arriving from an invite link: sit down right away (wallet gate first if needed)
  useEffect(() => {
    if (autoDone.current || staked || mySeat !== null || busy) return;
    if ((quick.current || invite || urlCode) && !locked) {
      autoDone.current = true;
      take();
    }
  }, [mySeat, busy]);

  const [askExit, setAskExit] = useState(false);
  const exit = () => (mySeat !== null ? setAskExit(true) : void releaseIfEmpty().finally(() => go("/")));
  const doExit = () =>
    run("leave", async () => {
      setAskExit(false);
      leaving.current = true;
      if (mySeat !== null) await session.leave().catch(() => {});
      emptyRef.current = humans <= 1;
      await releaseIfEmpty();
      go("/");
    });

  const copy = () => {
    navigator.clipboard?.writeText(shareLink);
    setCopied(true);
    setTimeout(() => setCopied(false), 1500);
  };

  return (
    <div className="lobby2">
      <Suspense fallback={<div className="backdrop" />}>
        <LobbyStage seats={seats} onTake={(i) => mySeat === null && !locked && take(i)} onMakeHost={(i) => run("host", () => session.makeHost(i))} onKick={(i) => setAskKick(i)} onSelf={(x, y) => setWheel({ x, y })} />
      </Suspense>
      <TopBar />
      <div className="lobby2-head">
        <div className="kicker">
          <span className="dot" /> {isPrivate ? "🔒 PRIVATE ROOM" : `ROOM ${room.roomId}`} · NIGHT {room.matchNo + 1} {staked ? `· ${(Number(room.stake) / 1e9).toFixed(2)} SOL STAKE` : ""}
        </div>
        <h2>
          {mySeat === null
            ? `${room.names[effectiveHost] || "Someone"}'s room — take a seat.`
            : canStart
              ? "Your room. Pick the seats, then start the night."
              : `Waiting for ${room.names[effectiveHost] || "the host"} to start…`}
        </h2>
        {staked && <p className="sub">Pot {(Number(room.pot) / 1e9).toFixed(2)} SOL · humans only, no bots. The winner is paid on Solana by a Magic Action the moment the match commits, and staked wins are what the leaderboard ranks.</p>}
        {quick.current && <p className="sub">Opening the gate for you…</p>}
      </div>

      <MapPicker value={room.map} canChange={!!canStart} drawn={staked} busy={!!busy} onPick={(id) => run("map", () => session.setMode(room.duos, id))} />
      <button className="exit-room" onClick={exit} disabled={busy === "leave"}>
        ← {canStart ? "CLOSE ROOM" : "EXIT ROOM"}
      </button>
      {askExit && (
        <div className="room-closed" onClick={() => setAskExit(false)}>
          <div className="room-closed-card" onClick={(e) => e.stopPropagation()}>
            <div className="vc-kicker">{canStart ? "CLOSE ROOM" : "EXIT ROOM"}</div>
            <h2>{canStart ? "Close this room?" : "Leave this room?"}</h2>
            <p>
              {canStart
                ? humans > 1
                  ? `You're the host. Everyone inside (${humans - 1} other ${humans - 1 === 1 ? "player" : "players"}) will be sent back to the gate.`
                  : "You're the host. The room closes and frees up for someone else."
                : "You'll give up your seat and go back to the gate."}
            </p>
            {canStart && humans > 1 && (
              <div className="handover">
                <label>OR HAND THE ROOM OVER AND LEAVE</label>
                <div className="row center wrap">
                  {[0, 1, 2, 3, 4, 5, 6, 7]
                    .filter((i) => i !== mySeat && fresh(i))
                    .map((i) => (
                      <button
                        key={i}
                        className="btn small"
                        onClick={() =>
                          run("leave", async () => {
                            await session.makeHost(i);
                            setAskExit(false);
                            leaving.current = true;
                            await session.leave().catch(() => {});
                            go("/");
                          })
                        }
                      >
                        {room.names[i]} becomes host
                      </button>
                    ))}
                </div>
              </div>
            )}
            <div className="row center">
              <button className="btn" onClick={() => setAskExit(false)}>
                STAY
              </button>
              <button className="btn danger" onClick={doExit} disabled={busy === "leave"}>
                {busy === "leave" ? "CLOSING…" : canStart ? "CLOSE ROOM" : "LEAVE"}
              </button>
            </div>
          </div>
        </div>
      )}
      {showOther && other && mySeat === null && (
        <AlreadyInRoom
          id={other.id}
          room={other.room}
          onClose={() => setShowOther(false)}
          onLeft={() => {
            setOther(null);
            toast(`Left room ${other.id}. You can sit down here now.`);
          }}
        />
      )}
      {askKick !== null && (
        <div className="room-closed" onClick={() => setAskKick(null)}>
          <div className="room-closed-card" onClick={(e) => e.stopPropagation()}>
            <div className="vc-kicker">KICK PLAYER</div>
            <h2>Remove {room.names[askKick] || "this player"}?</h2>
            <p>{isPrivate ? "They're sent back to the gate and the room gets a new code, so their old one stops working. Share the new code with anyone still on the way." : "They're sent back to the gate. This is a public room, so they could take a seat again."}</p>
            <div className="row center">
              <button className="btn" onClick={() => setAskKick(null)}>
                CANCEL
              </button>
              <button
                className="btn danger"
                disabled={busy === "kick"}
                onClick={() => {
                  const seat = askKick;
                  setAskKick(null);
                  run("kick", () => session.kick(seat, isPrivate ? newCode() : 0));
                }}
              >
                KICK
