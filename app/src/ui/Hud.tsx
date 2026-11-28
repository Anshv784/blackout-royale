import { EmoteWheel } from "./EmoteWheel";
import { useLook } from "../game/look";
import { useEffect, useRef, useState } from "react";
import { useStore } from "../game/store";
import { KeyGuide, ActionHints } from "./KeyGuide";
import { useTouch } from "./TouchControls";
import type { Session } from "../game/session";
import { ST_COUNTDOWN, ST_ENDED, ST_LIVE, ST_REVEALED, ST_STARTING, WEAPON_NAME, GADGET_NAME, NIGHT_MOD, DOWNED, VIS_WATCHED, MOD_ONE_LIGHT } from "../chain/layout";
import { angleToRad } from "../game/sim";
import { SEAT_COLORS } from "../game/colors";
import { GameMenu, MatchClock } from "./GameMenu";
import { onBanner, type Banner } from "../game/feel";
import { GunIcon, GadgetIcon, FireMode, AmmoTicks, EyeIcon, VestIcon, CrossIcon } from "./Icons";
import { FATIGUE_MAX } from "../game/sim";
import { controls } from "../game/controls";

const MAX_MAG = [10, 30, 5, 30, 5];
const PING_GLYPH = ["", "👣", "💥", "✦", "⟳", "📦", "🎯", "☁", "📡", "💣"];

export function Hud({ session }: { session: Session }) {
  const [wheel, setWheel] = useState(false);
  // back into the game after the wheel: capture the mouse again (the click is the user gesture it needs)
  const relock = () => {
    if (!controls.wheelUnlock) return;
    const c = document.querySelector(".game canvas, canvas") as HTMLCanvasElement | null;
    try {
      c?.requestPointerLock();
    } catch {
      /* the next click on the game captures it */
    }
  };
  const emoteLook = useLook((st) => st.look);
  const setEmoteLook = useLook((st) => st.set);
  useEffect(() => {
    const open = () => setWheel(true);
    window.addEventListener("bo-emote-wheel", open);
    return () => window.removeEventListener("bo-emote-wheel", open);
  }, []);
  const room = useStore((s) => s.room);
  const view = useStore((s) => s.view);
  const touch = useTouch();
  const [pings, setPings] = useState<{ id: number; angle: number; kind: number; at: number; dist: number }[]>([]);
  const [hit, setHit] = useState<{ angle: number; at: number } | null>(null);
  const seen = useRef(0);

  useEffect(() => {
    const t = setInterval(() => {
      const now = performance.now();
      const fx = session.fx.filter((f) => f.id > seen.current);
      if (fx.length) seen.current = fx[fx.length - 1].id;
      const newP = fx.filter((f) => f.kind === "ping").map((f) => ({ id: f.id, angle: f.angle ?? 0, kind: f.sub ?? 1, at: f.at, dist: f.dist ?? 8 }));
      const newH = fx.filter((f) => f.kind === "hit").pop();
      if (newH) setHit({ angle: newH.angle ?? 0, at: newH.at });
      setPings((p) => [...p.filter((x) => now - x.at < 1600), ...newP].slice(-10));
    }, 60);
    return () => clearInterval(t);
  }, [session]);

  const lost = (() => {
    const now = performance.now();
    for (const tr of session.tracks.values()) if (!tr.visible && now - tr.lastSeen < 1600 && now - tr.lastSeen > 280) return room?.names[tr.seat] || "someone";
    return null;
  })();
  if (!room || !view) return <div className="hud"><div className="center-msg">Opening your private view…</div></div>;
  const me = view.me;
  const aim = session.input.aim;
  const countdown = room.status === ST_COUNTDOWN ? Math.max(1, Math.ceil((60 - room.tick) / 20)) : null;
  const hitAge = hit ? (performance.now() - hit.at) / 900 : 1;
  const myPos = session.myPos();
  const death = room.feed.slice(0, Math.min(16, room.feedHead)).find((f) => f.victim === session.mySeat) ?? null;
  const survived = Math.max(0, ((death ? death.tick : room.tick) - 60) / 20);
  const humansAlive = room.alive.filter((a, i) => a === 1 && room.isBot[i] === 0 && i !== session.mySeat).length;
  // death cam: the full "you died" card shows for 2.5 s, then the view is your killer's
  const watching = view.spectating ? view.players.find((p) => (p.flags & VIS_WATCHED) !== 0) ?? null : null;
  const watchingFor = death ? (room.tick - death.tick) * 50 : 0;
  // a world direction on screen: over the shoulder, ahead of you is up; from above, north stays up
  const toScreen = (rad: number) => (controls.view === "chase" ? rad - controls.camYaw - Math.PI / 2 : rad);
  const outside = myPos && Math.hypot(myPos.x - room.zone.x, myPos.y - room.zone.y) > room.zone.r;

  return (
    <div className={`hud ${room.status === ST_LIVE && !me.alive ? "is-dead" : ""}`}>
      <div className="hud-top-left pubg">
        <div className="chip-stat">
          <b>{room.aliveCount}</b>
          <span>ALIVE</span>
        </div>
        <div className="chip-stat kill">
          <b>{view.kills}</b>
          <span>KILLED</span>
        </div>
      </div>
      <Compass session={session} />
      {/* the night card owns the top of the screen during the countdown */}
      {!countdown && <MatchClock room={room} />}
      {!countdown && room.nightMod > 0 && <div className="mod-chip">{NIGHT_MOD[room.nightMod]}</div>}
      {!countdown && room.nightMod === MOD_ONE_LIGHT && me.alive === 1 && (
        <div className="light-chip">{view.carriesLight ? "YOU CARRY THE LIGHT · everyone sees it" : "NO LIGHT · hunt by sound"}</div>
      )}
      {wheel && me.alive === 1 && (
        <EmoteWheel
          x={window.innerWidth / 2}
          y={window.innerHeight / 2}
          current={emoteLook.emote}
          onClose={() => {
            setWheel(false);
            relock();
          }}
          onPick={(k) => {
            setEmoteLook({ emote: k });
            controls.emoteAt = performance.now();
            setWheel(false);
            relock();
          }}
        />
      )}
      {view.ghillie && me.alive === 1 && <div className="ghillie-chip">GHILLIE SUIT · crouch to vanish</div>}
      {watching && (
        <div className="watch-chip">
          WATCHING <b style={{ color: SEAT_COLORS[watching.seat] }}>{room.names[watching.seat]}</b> · the one who got you
        </div>
      )}
      {view.inv.nvg > 0 && me.alive === 1 && <div className="nvg-tint" />}
      {view.inv.blind > 0 && <div className="flash-white" style={{ opacity: Math.min(1, view.inv.blind / 40) }} />}
      {room.duos && <Partner view={view} room={room} mySeat={session.mySeat} />}
      {me.alive === DOWNED && (
        <div className="downed">
          <b>YOU'RE DOWN</b>
          <small>crawl to cover · your partner can revive you</small>
          <div className="dn-bar bleed">
            <i style={{ width: `${(me.armor / 300) * 100}%` }} />
            <span>BLEEDING OUT</span>
          </div>
          {me.hp > 0 && (
            <div className="dn-bar revive">
              <i style={{ width: `${(me.hp / 60) * 100}%` }} />
              <span>BEING REVIVED</span>
            </div>
          )}
        </div>
      )}
      <GameMenu session={session} room={room} />

      {room.status === ST_STARTING && (
        <div className="center-msg">
          <div className="spinner" />
          Requesting a seed from MagicBlock VRF…
          <small>spawns, loot and the zone are rolled from it — and sealed in the TEE</small>
        </div>
      )}
      {countdown && (
        <div className="night-card">
          <div className="nc-kicker">THE WARDEN IS WATCHING</div>
          <h1>NIGHT {room.matchNo}</h1>
          <div className="nc-roster">
            {room.names.map((n, i) =>
              n ? (
                <span key={i} style={{ ["--c" as any]: SEAT_COLORS[i], animationDelay: `${i * 0.12}s` }} className={i === session.mySeat ? "me" : ""}>
                  {n}
                </span>
              ) : null,
            )}
          </div>
          <div className="nc-count" key={countdown}>
            {countdown}
          </div>
          <small>find the dark · your gun gives you away</small>
        </div>
      )}
      {(room.status === ST_ENDED || room.status === ST_REVEALED) && (
        <div className="center-msg big">
          {room.winner === session.mySeat ? "👑 LAST ONE STANDING" : `${room.names[room.winner] ?? "?"} WINS`}
          <small>turning the lights on…</small>
        </div>
      )}
      {room.status === ST_LIVE && !me.alive && (
        <DeathScreen
          line={death ? (death.killer === 255 ? "THE ZONE TOOK YOU" : <>
              <b style={{ color: SEAT_COLORS[death.killer] }}>{room.names[death.killer]}</b> · {WEAPON_NAME[death.weapon] ?? "?"}
            </>) : null}
        >
        <div className="dead" style={watching && watchingFor > 2500 ? { display: "none" } : undefined}>
          <div className="dead-kicker">THE DARK TOOK YOU</div>
          <h2>#{view.place || "?"}</h2>
          <p className="killer">
            {death ? (death.killer === 255 ? "lost outside the zone" : <>
                killed by <b style={{ color: SEAT_COLORS[death.killer] }}>{room.names[death.killer]}</b> · {WEAPON_NAME[death.weapon] ?? "?"}
              </>) : "eliminated"}
          </p>
          <div className="dead-stats">
            <div>
              <b>{fmt(survived)}</b>
              <span>survived</span>
            </div>
            <div>
              <b>{view.kills}</b>
              <span>kills</span>
            </div>
            <div>
              <b>{room.aliveCount}</b>
              <span>still alive</span>
            </div>
          </div>
          <small>
            {humansAlive > 0
              ? watching
                ? "Your killer is still out there: you'll watch through their eyes. The lights come on when the last one falls."
                : `${humansAlive} other player${humansAlive > 1 ? "s" : ""} still in the dark. The lights come on when they fall.`
              : "Turning the lights on…"}
          </small>
          <a className="btn ghost" style={{ pointerEvents: "auto", marginTop: 16 }} href="#/">
            LEAVE TO THE GATE
          </a>
        </div>
        </DeathScreen>
      )}
      {outside && room.status === ST_LIVE && me.alive ? <div className="zone-warn">OUTSIDE THE ZONE — GET TO THE CIRCLE</div> : null}

      {/* sound pings around the screen edge */}
      <div className="ping-ring">
        {pings.map((p) => {
          const rel = toScreen(angleToRad(p.angle));
          const age = (performance.now() - p.at) / 1600;
          // closer sounds are bigger and pulse: you can tell a step next to you from one across the yard
          const near = Math.max(0, Math.min(1, 1 - p.dist / 10));
          return (
            <div
              key={p.id}
              className={`ping k${p.kind}${near > 0.6 ? " near" : ""}`}
              style={{ transform: `rotate(${(rel * 180) / Math.PI}deg) translateX(min(38vw, 38vh))`, opacity: 1 - age }}
            >
              <i className="sonar" style={{ transform: `scale(${0.6 + near})` }} />
              <span style={{ transform: `rotate(${(-rel * 180) / Math.PI}deg) scale(${0.8 + near * 0.6})` }}>{PING_GLYPH[p.kind]}</span>
            </div>
          );
        })}
      </div>
      {hit && hitAge < 1 && (
        <div className="hit-arc" style={{ transform: `rotate(${(toScreen(angleToRad(hit.angle)) * 180) / Math.PI}deg)`, opacity: 1 - hitAge }} />
      )}
      {hit && hitAge < 0.4 && <div className="hit-flash" style={{ opacity: 0.4 - hitAge }} />}
      {lost && room.status === ST_LIVE && me.alive ? <div className="lost-hint">{lost} slipped into the dark</div> : null}
      {me.flare > 0 && <div className="flare-banner">FLARE · YOU SEE EVERYONE · {Math.ceil(me.flare / 20)}s</div>}

      {me.alive && me.hp <= 35 && room.status === ST_LIVE && <div className="low-hp" style={{ ["--k" as any]: String(1 - me.hp / 35) }} />}
      {!countdown && me.alive !== 0 && <Banners />}
      <KeyGuide session={session} touch={touch} />
      <ActionHints session={session} touch={touch} />
      {me.alive && room.status === ST_LIVE && <ClickToPlay />}
      <div className="hud-health">
        <Stamina session={session} />
        {me.armor > 0 && (
          <div className="armor-row">
            <VestIcon />
            <div className="bar armor">
              <i style={{ width: `${me.armor}%` }} />
            </div>
          </div>
        )}
        <div className="hp-row">
          <CrossIcon />
          <div className={`bar hp ${me.hp <= 35 ? "low" : ""}`}>
            <i style={{ width: `${me.hp}%` }} />
            <span>{me.hp}</span>
          </div>
        </div>
      </div>
      {/* weapons & pockets: icons, not words */}
      <div className="hud-loadout">
        <div className="lo-gadget-row">
          {view.inv.nvg > 0 && (
            <div className="lo-chip nvg" title="night vision">
              <EyeIcon />
              <i style={{ width: `${(view.inv.nvg / 300) * 100}%` }} />
            </div>
          )}
          <div className={`lo-gadget ${view.inv.gadget ? "" : "empty"}`} title={view.inv.gadget ? GADGET_NAME[view.inv.gadget] : "no gadget"}>
            <GadgetIcon gadget={view.inv.gadget || 1} />
            {view.inv.gadget > 0 && <b>{view.inv.count}</b>}
            <kbd>G</kbd>
          </div>
        </div>
        <div className={`lo-slot sec ${view.inv.sec >= 0 ? "" : "empty"}`} title={view.inv.sec >= 0 ? WEAPON_NAME[view.inv.sec] : "second slot"}>
          {view.inv.sec >= 0 ? <GunIcon weapon={view.inv.sec} /> : <span className="lo-plus">+</span>}
          {view.inv.sec >= 0 && <em>{view.inv.secMag}</em>}
          <kbd>X</kbd>
        </div>
        <div key={me.weapon} className={`lo-slot main swapped ${me.mag === 0 && me.reload === 0 ? "empty-mag" : ""}`} title={WEAPON_NAME[me.weapon]}>
          <GunIcon weapon={me.weapon} />
          <div className="lo-ammo">
            {me.reload > 0 ? (
              <span className="lo-reload">
                <i />
              </span>
            ) : (
