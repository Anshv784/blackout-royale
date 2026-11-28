import { memo, Suspense, useEffect, useMemo, useRef, useState } from "react";
import "./perf";
import { muzzleAt } from "./Gun";
import { Canvas, useFrame, useThree } from "@react-three/fiber";
import { Html, PerformanceMonitor, useGLTF } from "@react-three/drei";
import { EffectComposer, Bloom, Vignette, Noise, ChromaticAberration } from "@react-three/postprocessing";
import { BlendFunction } from "postprocessing";
import * as THREE from "three";
import { Meadow } from "./Meadow";
import { useMapStore } from "../game/maps";
import { Arena, occlusion } from "./Arena";
import { Avatar, Gun, SEAT_COLORS, aimToRotY } from "./Avatar";
import { stillMotion, SOLDIER_URL, type Motion } from "./Soldier";
import type { Session } from "../game/session";
import { getLook, useLook } from "../game/look";
import { ST_COUNTDOWN, ST_LIVE, ST_ENDED, MOD_ONE_LIGHT, VIS_LIGHT, VIS_WATCHED, VIS_GHILLIE } from "../chain/layout";
import { controls, wheelInput, gadgetCancel } from "../game/controls";
import { prefs, usePrefs, gfx, setPref } from "../game/prefs";
import { feel } from "../game/feel";
import { useStore } from "../game/store";
import { Effects, sparks } from "./Effects";
import { radToAngle, angleToRad, isWall, lightsOut, predictThrow, THROW_MAX_TILES, THROW_PER_TILE } from "../game/sim";
import { Details, ejectCasing } from "./Details";
import { MAP_W } from "../game/gen";
import { audio } from "../game/audio";

const CONE_RAD = (7000 / 65536) * Math.PI * 2; // half-angle used on chain
const VISION_TILES = 10;
const LOOT_COLORS = ["#fff", "#06d6a0", "#4cc9f0", "#ff8c42", "#ef476f", "#f15bb5", "#ffd166", "#c77dff", "#ff3b3b", "#9ae64a", "#c9ccd1", "#ffffff", "#ffb347", "#38e1ff", "#3cff7a", "#ffcf6e", "#ff7a3d", "#b9f27c", "#7fd36b"];
const LOOT_LABEL = ["", "MEDKIT", "ARMOR", "HORNET", "MAUL", "FLARE", "KESTREL", "TALON", "SUPPLY DROP", "FRAG", "SMOKE", "FLASHBANG", "DECOY", "SENSOR", "NIGHT VISION", "LANCE", "BULWARK", "WHISPER", "GHILLIE SUIT"];
const COOLDOWN_MS = [350, 100, 800, 150, 1500, 450, 100, 1300];
// crosshair kick per shot (vertical, horizontal jitter) — PUBG-style: you pull it back down
const RECOIL = [[0.02, 0.004], [0.009, 0.006], [0.045, 0.01], [0.013, 0.005], [0.07, 0.002], [0.035, 0.003], [0.011, 0.011], [0.012, 0.001]];

const TOUCH = typeof matchMedia !== "undefined" && matchMedia("(pointer: coarse)").matches;
const CENTER = new THREE.Vector2(0, 0);

function beamMaterial() {
  return new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    blending: THREE.AdditiveBlending,
    side: THREE.DoubleSide,
    uniforms: { uColor: { value: new THREE.Color("#ffe9b0") }, uStrength: { value: 0.07 } },
    vertexShader: `varying float vY; varying vec3 vN; varying vec3 vV;
      void main(){ vY = position.y; vN = normalize(normalMatrix*normal); vec4 mv = modelViewMatrix*vec4(position,1.0); vV = normalize(-mv.xyz); gl_Position = projectionMatrix*mv; }`,
    fragmentShader: `uniform vec3 uColor; uniform float uStrength; varying float vY; varying vec3 vN; varying vec3 vV;
      void main(){ float along = clamp(0.5 - vY/${VISION_TILES.toFixed(1)}, 0.0, 1.0); float rim = pow(abs(dot(vN, vV)), 1.5);
      gl_FragColor = vec4(uColor, uStrength * pow(along, 1.6) * rim); }`,
  });
}

function MyPlayer({ session }: { session: Session }) {
  const group = useRef<THREE.Group>(null);
  const aimGroup = useRef<THREE.Group>(null);
  const spot = useRef<THREE.SpotLight>(null);
  const target = useMemo(() => new THREE.Object3D(), []);
  const flash = useRef<THREE.PointLight>(null);
  const beam = useMemo(beamMaterial, []);
  const lastShot = useRef(0);
  const trigWas = useRef(false);
  const dryAt = useRef(0);
  const lastPos = useRef({ x: 0, y: 0 });
  const myWeapon = useStore((s) => s.view?.me.weapon ?? 0);
  const myGhillie = useStore((s) => !!s.view?.ghillie);
  const myLook = useLook((s) => s.look);
  const myAlive = useStore((s) => (s.view?.me.alive ?? 1) !== 0);
  const lastWeaponSound = useRef(myWeapon);
  useEffect(() => {
    if (myWeapon !== lastWeaponSound.current && session.room?.status === ST_LIVE) audio.swap();
    lastWeaponSound.current = myWeapon;
  }, [myWeapon]);
  const motion = useRef<Motion>(stillMotion());
  const lastAir = useRef(0);
  const diedAim = useRef(0);
  const deadPos = useRef<{ x: number; y: number } | null>(null);
  const lastGadget = useRef(0);
  const lastCount = useRef(0);
  const gait = useRef(0);
  const { scene } = useThree();
  useEffect(() => {
    scene.add(target);
    return () => {
      scene.remove(target);
    };
  }, [scene, target]);
  useEffect(() => {
    if (spot.current) spot.current.target = target;
  }, [target]);

  useFrame(() => {
    const v = session.view;
    const pos = session.myPos();
    const g = group.current;
    if (!g || !pos || !v) {
      if (g) g.visible = false;
      return;
    }
    g.visible = true;
    const alive = v.me.alive === 1;
    // walk cycle: bob while moving (faster when sprinting), lean into the run
    const t = performance.now() / 1000;
    const step = Math.hypot(pos.x - lastPos.current.x, pos.y - lastPos.current.y);
    lastPos.current = { x: pos.x, y: pos.y };
    gait.current += ((step > 0.5 ? 1 : 0) - gait.current) * 0.15;
    void t;
    // a body doesn't move: pin it where you fell (prediction keeps reconciling after death)
    if (v.me.alive === 0 && session.room?.status === ST_LIVE) {
      if (!deadPos.current) deadPos.current = { x: pos.x, y: pos.y };
      g.position.set(deadPos.current.x / 256, 0, deadPos.current.y / 256);
    } else {
      deadPos.current = null;
      g.position.set(pos.x / 256, 0, pos.y / 256);
    }
    // what the soldier's body does this frame
    const mo = motion.current;
    mo.speed = gait.current < 0.5 ? 0 : session.sprinting ? 2 : 1;
    // which way the legs go relative to the body (walk, back up, strafe): from the input you're giving
    if (Math.hypot(session.input.dx, session.input.dy) > 20) {
      const mv = Math.atan2(session.input.dy, session.input.dx);
      const face = ((session.input.aim & 0xffff) / 65536) * Math.PI * 2;
      mo.dir = Math.atan2(Math.sin(mv - face), Math.cos(mv - face));
    }
    mo.firing = (session.input.buttons & 1) === 1 && alive && v.me.reload === 0 && v.me.mag > 0;
    mo.reloading = v.me.reload > 0;
    mo.reloadAt = feel.reloadAt;
    mo.reloadDur = feel.reloadDur;
    mo.pickAt = feel.pickAt;
    mo.downed = v.me.alive === 2;
    // killed: the body falls where you stood (the night after this one starts you alive again)
    const killed = v.me.alive === 0 && session.room?.status === ST_LIVE;
    if (killed && !mo.deadAt) {
      mo.deadAt = performance.now();
      diedAim.current = session.input.aim;
      setTimeout(() => audio.bodyFall(0, 1), 450);
    }
    if (!killed) mo.deadAt = undefined;
    // crouch / jump come from the predicted movement word (bit 3, bits 4-7)
    const pm = session.predMoved;
    mo.crouch = (pm & 8) !== 0;
    mo.prone = controls.prone && !mo.downed;
    // your own emote plays the moment you press B (the others see it from the chain)
    if (controls.emoteAt && mo.emoteAt !== controls.emoteAt) {
      mo.emote = getLook().emote;
      mo.emoteAt = controls.emoteAt;
    } else if (!controls.emoteAt) mo.emoteAt = 0;
    const air = (pm >> 4) & 15;
    if (air > lastAir.current) mo.jumpAt = performance.now();
    lastAir.current = air;
    const cnt = v.inv?.count ?? 0;
    // the slot empties after the last one, so go by what it held a frame ago
    if (cnt < lastCount.current && lastGadget.current !== 6) {
      mo.throwAt = performance.now();
      audio.toss(lastGadget.current);
    }
    lastCount.current = cnt;
    lastGadget.current = v.inv?.gadget ?? 0;
    const aim = session.input.aim;
    if (aimGroup.current && !killed) {
      aimGroup.current.rotation.y = aimToRotY(aim);
      aimGroup.current.rotation.z = 0;
    }
    const a = angleToRad(aim);
    target.position.set(pos.x / 256 + Math.cos(a) * 6, 0.2, pos.y / 256 + Math.sin(a) * 6);
    const flare = v.me.flare > 0;
    const r0 = session.room;
    const dark = !!r0 && r0.status === ST_LIVE && lightsOut(r0.matchLen, Math.max(0, r0.tick - 60));
    // One Light nights: only the carrier has a flashlight
    const noLight = session.room?.nightMod === MOD_ONE_LIGHT && !v.carriesLight;
    mo.torch = alive && !dark && !noLight; // the lens on your gun glows while your light is on
    (globalThis as any).__boLightsOut = dark; // street lamps and the searchlight die too
    const now0 = performance.now();
    if (spot.current && killed) {
      // the torch fell with you: it lies by the gun and lights the body along the ground, flickering
      const fa = angleToRad(diedAim.current);
      spot.current.position.set(Math.cos(fa) * 0.5, 0.12, Math.sin(fa) * 0.5);
      const dp = deadPos.current ?? pos;
      target.position.set(dp.x / 256 - Math.cos(fa) * 2.5, 0, dp.y / 256 - Math.sin(fa) * 2.5);
      const t = (now0 - (mo.deadAt ?? now0)) / 1000;
      spot.current.intensity = t < 0.6 ? 0 : 22; // steady: flicker on a body reads as it shaking
      spot.current.angle = CONE_RAD * 1.3;
      spot.current.distance = 5;
      spot.current.color.set("#fff1d0");
    } else if (spot.current) {
      spot.current.position.set(0, 1.75, 0);
      const nvg = (v.inv?.nvg ?? 0) > 0;
      spot.current.intensity = alive && !dark && !noLight ? (flare ? 0 : nvg ? 70 : 55) : 0;
      spot.current.angle = nvg ? CONE_RAD * 1.5 : CONE_RAD;
      spot.current.distance = nvg ? VISION_TILES + 5 : VISION_TILES + 1;
      spot.current.color.set(nvg ? "#b6ffc8" : "#fff1d0");
    }
    // the light shaft reads well from above but becomes a giant dome from behind
    beam.uniforms.uStrength.value = alive && !flare && controls.view === "top" ? 0.07 : 0;
    // local muzzle flash on fire (server is authoritative for the bullet)
    const now = performance.now();
    const firing = (session.input.buttons & 1) === 1 && alive && v.me.reload === 0 && v.me.mag > 0 && session.room?.status === ST_LIVE;
    // trigger on an empty chamber (or mid-reload): the click you feel before you think
    const trigger = (session.input.buttons & 1) === 1 && alive && session.room?.status === ST_LIVE;
    if (trigger && !trigWas.current && (v.me.mag === 0 || v.me.reload > 0) && now - dryAt.current > 220) {
      dryAt.current = now;
      audio.dryFire();
    }
    trigWas.current = trigger;
    if (firing && now - lastShot.current > (COOLDOWN_MS[v.me.weapon] ?? 350)) {
      lastShot.current = now;
      motion.current.shotAt = now;
      audio.shoot(v.me.weapon);
      session.fireLocal(v.me.weapon, pos.x, pos.y, session.input.aim, (session.predMoved & 8) !== 0);
      ejectCasing(pos.x / 256, pos.y / 256, angleToRad(session.input.aim), v.me.weapon, (session.predMoved & 8) !== 0 ? 0.74 : 1.0);
      if (flash.current) flash.current.intensity = 14;
      feel.recoil = Math.min(1.8, feel.recoil + [0.8, 0.45, 1.3, 0.55, 1.8][v.me.weapon]);
      const [ky, kx] = RECOIL[v.me.weapon] ?? RECOIL[0];
      const steady = 1 - controls.adsK * 0.4;
      controls.camPitch = Math.max(0.02, controls.camPitch - ky * 0.7 * steady);
      controls.camYaw += (Math.random() - 0.5) * 2 * kx * 0.8 * steady;
      const mz = muzzleAt(pos.x / 256, pos.y / 256, a, v.me.weapon, (session.predMoved & 8) !== 0);
      sparks(mz.x, mz.y, mz.z, "#ffd27a", v.me.weapon === 2 ? 10 : 5, {
        speed: 5,
        dir: a,
        spread: 0.6,
        up: 0.3,
        life: 0.1,
        grav: 0,
      });
    }
    if (flash.current) flash.current.intensity *= 0.72;
  });

  return (
    <group ref={group}>
      <group ref={aimGroup}>
        <Avatar color={SEAT_COLORS[session.mySeat ?? 0]} me weapon={myWeapon} motion={motion} ring={myAlive} ghillie={myGhillie} look={myLook} />
        {/* volumetric beam: a cone lying along +x */}
        <mesh position={[VISION_TILES / 2 + 0.3, 0.75, 0]} rotation-z={Math.PI / 2} material={beam}>
          <coneGeometry args={[Math.tan(CONE_RAD) * VISION_TILES, VISION_TILES, 48, 1, true]} />
        </mesh>
        <pointLight ref={flash} position={[0.75, 1.0, 0.02]} color="#ffcf7a" intensity={0} distance={5} decay={1.6} />
      </group>
      <spotLight
        ref={spot}
        position={[0, 1.75, 0]}
        angle={CONE_RAD}
        penumbra={0.35}
        distance={VISION_TILES + 1}
        decay={1.1}
        intensity={55}
        color="#fff1d0"
        castShadow
        shadow-mapSize={[1024, 1024]}
        shadow-bias={-0.0004}
        shadow-normalBias={0.04}
        shadow-camera-near={0.2}
        shadow-camera-far={13}
      />
      {/* "feel" radius — the 2-tile circle you sense in any direction */}
      <pointLight position={[0, 1.3, 0]} intensity={2.2} distance={2.9} decay={1.4} color="#9fb4ff" />
    </group>
  );
}

/** Bodies of players you saw go down: they fall where they were hit and stay for the night. */
function Corpses({ session }: { session: Session }) {
  type Body = { seat: number; x: number; y: number; aim: number; weapon: number; motion: { current: Motion } };
  const [bodies, setBodies] = useState<Body[]>([]);
  const lastFx = useRef(0);
  const live = useStore((s) => s.room?.status === ST_LIVE);
  useEffect(() => {
    if (!live) setBodies([]);
  }, [live]);
  useFrame(() => {
    let add: Body[] = [];
    for (const f of session.fx) {
      if (f.id <= lastFx.current) continue;
      lastFx.current = f.id;
      if (f.kind !== "death" || f.sub === undefined || f.sub === session.mySeat) continue;
      const tr = session.tracks.get(f.sub);
      const sm = tr?.samples[tr.samples.length - 1];
      add.push({ seat: f.sub, x: f.x, y: f.y, aim: sm?.aim ?? 0, weapon: sm?.weapon ?? 0, motion: { current: { ...stillMotion(), deadAt: performance.now() } } });
      const me = session.myPos();
      if (me) {
        const d = Math.hypot(f.x - me.x, f.y - me.y) / 256;
        const pan = Math.sin(Math.atan2(f.y - me.y, f.x - me.x) - angleToRad(session.input.aim));
        setTimeout(() => audio.bodyFall(pan, Math.max(0.15, 1 - d / 14)), 450);
      }
    }
    if (add.length) setBodies((b) => [...b.filter((o) => !add.some((n) => n.seat === o.seat)), ...add]);
    add = [];
  });
  return (
    <>
      {bodies.map((b) => (
        <group key={`${b.seat}-${b.motion.current.deadAt}`} position={[b.x / 256, 0, b.y / 256]} rotation-y={aimToRotY(b.aim)}>
          <Avatar color={SEAT_COLORS[b.seat]} weapon={b.weapon} motion={b.motion} ring={false} look={b.seat === session.mySeat ? getLook() : session.room?.looks[b.seat]} />
        </group>
      ))}
    </>
  );
}

function Others({ session }: { session: Session }) {
  const refs = useRef<(THREE.Group | null)[]>([]);
  const ghosts = useRef<(THREE.Group | null)[]>([]);
  const labels = useRef<(HTMLDivElement | null)[]>([]);
  const hpBars = useRef<(HTMLElement | null)[]>([]);
  const room = session.room;
  const lastAt = useRef<({ x: number; y: number } | null)[]>(Array(8).fill(null));
  const gaits = useRef<number[]>(Array(8).fill(0));
  const motions = useRef<Motion[]>(Array.from({ length: 8 }, stillMotion));
  const airs = useRef<boolean[]>(Array(8).fill(false));
  const lastT = useRef<number[]>(Array(8).fill(0));
  const motionRefs = useMemo(() => Array.from({ length: 8 }, (_, i) => ({ get current() { return motions.current[i]; }, set current(v: Motion) { motions.current[i] = v; } })), []);
  // re-render only when someone's gun changes
  const seen = useStore((st) => st.view?.players.map((p) => `${p.seat}:${p.weapon}:${p.flags & VIS_GHILLIE ? 1 : 0}`).join(",") ?? "");
  const lastWeapon = useRef<number[]>(Array(8).fill(0));
  const lastGhillie = useRef<boolean[]>(Array(8).fill(false));
  for (const kv of seen.split(",")) {
    const [a, b, c] = kv.split(":").map(Number);
    if (kv && a >= 0 && a < 8) {
      lastWeapon.current[a] = b;
      lastGhillie.current[a] = c === 1;
    }
  }
  const weapons = lastWeapon.current;
  const GRACE = 280; // ms an enemy stays solid after leaving your view (kills cone-edge flicker)
  const FADE = 2000; // ms the last-known silhouette lingers
  useFrame(() => {
    const now = performance.now();
    for (let s = 0; s < 8; s++) {
      const g = refs.current[s];
      const gh = ghosts.current[s];
      if (!g || !gh) continue;
      const tr = session.tracks.get(s);
      const lab = labels.current[s];
      // the dead see nobody, unless the death cam is showing them their killer's view
      if (!tr || s === session.mySeat || (!session.view?.me.alive && !session.view?.spectating) || !tr.samples.length) {
        g.visible = false;
        gh.visible = false;
        if (lab) lab.style.display = "none";
        continue;
      }
      const since = now - tr.lastSeen;
      const solid = tr.visible || since < GRACE;
      const last = tr.samples[tr.samples.length - 1];
      if (solid) {
        const smp = tr.visible ? session.sampleTrack(tr, now) ?? last : last;
        g.visible = true;
        gh.visible = false;
        const lp = lastAt.current[s];
        const moving = lp ? Math.hypot(smp.x - lp.x, smp.y - lp.y) > 0.5 : false;
        lastAt.current[s] = { x: smp.x, y: smp.y };
        // units per second, so it doesn't depend on frame rate (walk ≈ 1120, sprint ≈ 1680)
        const dtS = Math.max(1e-3, (now - (lastT.current[s] || now - 16)) / 1000);
        lastT.current[s] = now;
        const spd = lp ? Math.hypot(smp.x - lp.x, smp.y - lp.y) / dtS : 0;
        gaits.current[s] += ((moving ? 1 : 0) - gaits.current[s]) * 0.15;
        g.position.set(smp.x / 256, 0, smp.y / 256);
        g.rotation.y = aimToRotY(smp.aim);
        const mo = motions.current[s];
        mo.speed = gaits.current[s] < 0.5 ? 0 : spd > 1400 ? 2 : 1;
        if (lp && moving) {
          const mv = Math.atan2(smp.y - lp.y, smp.x - lp.x);
          const face = ((smp.aim & 0xffff) / 65536) * Math.PI * 2;
          const d = Math.atan2(Math.sin(mv - face), Math.cos(mv - face));
          mo.dir = mo.dir === undefined ? d : Math.atan2(Math.sin(mo.dir) * 0.8 + Math.sin(d) * 0.2, Math.cos(mo.dir) * 0.8 + Math.cos(d) * 0.2);
        }
        mo.firing = (smp.flags & 4) !== 0;
        if (mo.firing && now - (mo.shotAt ?? 0) > (COOLDOWN_MS[smp.weapon] ?? 300)) mo.shotAt = now;
        mo.downed = (smp.flags & 16) !== 0;
        mo.crouch = (smp.flags & 256) !== 0;
        mo.prone = (smp.flags & (1 << 16)) !== 0;
        const em = (smp.flags >> 12) & 15;
        if (em && (mo.emote !== em - 1 || !mo.emoteAt)) {
          mo.emote = em - 1;
          mo.emoteAt = now;
        } else if (!em) mo.emoteAt = 0;
        // One Light nights: only the carrier's torch burns, and it's how you find them
        mo.torch = session.room?.nightMod !== MOD_ONE_LIGHT || (smp.flags & VIS_LIGHT) !== 0;
        const inAir = (smp.flags & 128) !== 0;
        if (inAir && !airs.current[s]) mo.jumpAt = now;
        airs.current[s] = inAir;
        // partners get their own tag
        if (lab) lab.classList.toggle("mate", (smp.flags & 32) !== 0);
        const hp = hpBars.current[s];
        if (hp) hp.style.width = `${Math.max(0, smp.hp)}%`;
        if (lab) lab.style.display = "flex";
      } else {
        g.visible = false;
        if (lab) lab.style.display = "none";
        const k = (since - GRACE) / FADE;
        // the dead leave a body (Corpses), not a standing silhouette
        gh.visible = k < 1 && session.room?.alive[s] !== 0;
        if (k < 1) {
          gh.position.set(last.x / 256, 0, last.y / 256);
          gh.rotation.y = aimToRotY(last.aim);
          gh.traverse((o) => {
            const m = (o as THREE.Mesh).material as THREE.Material | undefined;
            if (m) {
              m.transparent = true;
              m.opacity = 0.32 * (1 - k);
              m.depthWrite = false;
            }
          });
        }
      }
    }
  });
  return (
    <>
      {Array.from({ length: 8 }, (_, s) => (
        <group key={s}>
          <group ref={(el) => (refs.current[s] = el)} visible={false}>
            <Avatar color={SEAT_COLORS[s]} weapon={weapons[s]} motion={motionRefs[s]} ghillie={lastGhillie.current[s]} look={session.room?.looks[s]} />
            <Html position={[0, 1.6, 0]} center zIndexRange={[4, 0]} style={{ pointerEvents: "none" }}>
              <div className="tag" ref={(el) => (labels.current[s] = el)} style={{ ["--c" as any]: SEAT_COLORS[s] }}>
                <span>{room?.names[s] || `#${s}`}</span>
                <i>
                  <b ref={(el) => (hpBars.current[s] = el)} />
                </i>
              </div>
            </Html>
          </group>
          {/* last-known silhouette, fading into the dark */}
          <group ref={(el) => (ghosts.current[s] = el)} visible={false}>
            <Avatar color={SEAT_COLORS[s]} ghost />
          </group>
        </group>
      ))}
    </>
  );
}

function Bullets({ session }: { session: Session }) {
  const mesh = useRef<THREE.InstancedMesh>(null);
  const tmp = useMemo(() => new THREE.Object3D(), []);
  useFrame(() => {
    const m = mesh.current;
    if (!m) return;
    const k = Math.min(1.5, (performance.now() - session.bulletsAt) / 50);
    let n = 0;
    for (const b of session.bullets) {
      const x = (b.x + b.vx * k) / 256;
      const z = (b.y + b.vy * k) / 256;
      tmp.position.set(x, 0.7, z);
      tmp.rotation.set(0, -Math.atan2(b.vy, b.vx), 0);
      tmp.scale.set(0.55, 1, 1);
      tmp.updateMatrix();
      m.setMatrixAt(n++, tmp.matrix);
    }
    m.count = n;
    m.instanceMatrix.needsUpdate = true;
  });
  return (
    <instancedMesh ref={mesh} args={[undefined, undefined, 32]} frustumCulled={false}>
      <boxGeometry args={[1, 0.05, 0.05]} />
      <meshBasicMaterial color="#fff3c4" toneMapped={false} />
    </instancedMesh>
  );
}

const LOOT_GUN: Record<number, number> = { 3: 1, 4: 2, 6: 3, 7: 4, 15: 5, 16: 6, 17: 7 };

/** A real crate per loot kind: medkit case, vest box, flare canister, or a gun case with the gun on top. */
function Crate({ kind }: { kind: number }) {
  const c = LOOT_COLORS[kind] ?? "#fff";
  const gun = LOOT_GUN[kind];
  return (
    <group>
      {/* glow on the ground so it reads in the dark */}
      <mesh rotation-x={-Math.PI / 2} position={[0, 0.025, 0]}>
        <ringGeometry args={[0.46, 0.56, 40]} />
        <meshBasicMaterial color={c} transparent opacity={0.85} toneMapped={false} blending={THREE.AdditiveBlending} depthWrite={false} />
      </mesh>
      {kind === 1 && (
        <group position={[0, 0.17, 0]}>
          <mesh>
            <boxGeometry args={[0.52, 0.32, 0.38]} />
            <meshStandardMaterial color="#e9ecef" roughness={0.45} />
          </mesh>
          <mesh position={[0, 0.165, 0]}>
            <boxGeometry args={[0.24, 0.01, 0.07]} />
            <meshBasicMaterial color="#e5383b" toneMapped={false} />
          </mesh>
          <mesh position={[0, 0.165, 0]}>
            <boxGeometry args={[0.07, 0.01, 0.24]} />
            <meshBasicMaterial color="#e5383b" toneMapped={false} />
          </mesh>
          <mesh position={[0, 0.01, 0.192]}>
            <boxGeometry args={[0.16, 0.05, 0.005]} />
            <meshBasicMaterial color="#e5383b" toneMapped={false} />
          </mesh>
          <mesh position={[0, 0.01, 0.192]}>
            <boxGeometry args={[0.05, 0.16, 0.005]} />
            <meshBasicMaterial color="#e5383b" toneMapped={false} />
          </mesh>
          <mesh position={[0, 0.2, 0]}>
            <boxGeometry args={[0.2, 0.04, 0.04]} />
            <meshStandardMaterial color="#2b2d33" roughness={0.6} />
          </mesh>
        </group>
      )}
      {kind === 2 && (
        <group position={[0, 0.16, 0]}>
          <mesh>
            <boxGeometry args={[0.58, 0.3, 0.44]} />
            <meshStandardMaterial color="#33402f" roughness={0.8} />
          </mesh>
          <mesh position={[0, 0.04, 0]}>
            <boxGeometry args={[0.6, 0.05, 0.46]} />
            <meshStandardMaterial color="#4cc9f0" emissive="#4cc9f0" emissiveIntensity={1.4} toneMapped={false} />
          </mesh>
          {/* the vest folded on the lid */}
          <mesh position={[0, 0.2, 0]}>
            <boxGeometry args={[0.36, 0.09, 0.3]} />
            <meshStandardMaterial color="#20262f" roughness={0.7} />
          </mesh>
          <mesh position={[0.1, 0.25, 0]}>
            <boxGeometry args={[0.08, 0.02, 0.28]} />
            <meshStandardMaterial color="#2f3a4a" roughness={0.6} />
          </mesh>
        </group>
      )}
      {kind === 8 && (
        <group position={[0, 0.3, 0]}>
          <mesh>
            <boxGeometry args={[0.85, 0.6, 0.85]} />
            <meshStandardMaterial color="#c9ccd1" roughness={0.6} metalness={0.3} />
          </mesh>
          {[-0.3, 0, 0.3].map((y) => (
            <mesh key={y} position={[0, y * 0.6, 0]}>
              <boxGeometry args={[0.87, 0.07, 0.87]} />
              <meshStandardMaterial color="#d62828" emissive="#d62828" emissiveIntensity={0.6} />
            </mesh>
          ))}
          <mesh position={[0, 0.33, 0]}>
            <boxGeometry args={[0.5, 0.05, 0.5]} />
            <meshBasicMaterial color="#ff3b3b" toneMapped={false} />
          </mesh>
        </group>
      )}
      {kind >= 9 && kind <= 14 && (
        <group position={[0, 0.13, 0]}>
          <mesh>
            <boxGeometry args={[0.42, 0.24, 0.32]} />
            <meshStandardMaterial color="#2b2f36" roughness={0.7} />
          </mesh>
          <mesh position={[0, 0.125, 0]}>
            <boxGeometry args={[0.3, 0.012, 0.2]} />
            <meshBasicMaterial color={c} toneMapped={false} />
          </mesh>
          {kind === 9 && (
            <mesh position={[0, 0.2, 0]}>
              <sphereGeometry args={[0.09, 12, 10]} />
              <meshStandardMaterial color="#4b5d2a" roughness={0.6} />
            </mesh>
          )}
          {(kind === 10 || kind === 11) && (
            <mesh position={[0, 0.22, 0]}>
              <cylinderGeometry args={[0.06, 0.06, 0.2, 12]} />
              <meshStandardMaterial color={kind === 10 ? "#8a8f98" : "#d9dde3"} roughness={0.5} />
            </mesh>
          )}
          {kind === 14 && (
            <mesh position={[0, 0.2, 0]}>
              <boxGeometry args={[0.24, 0.08, 0.12]} />
              <meshBasicMaterial color="#3cff7a" toneMapped={false} />
            </mesh>
          )}
        </group>
      )}
      {kind === 5 && (
        <group>
          <mesh position={[0, 0.06, 0]}>
            <boxGeometry args={[0.34, 0.12, 0.34]} />
            <meshStandardMaterial color="#2b2d33" roughness={0.7} />
          </mesh>
          <mesh position={[0, 0.36, 0]}>
            <cylinderGeometry args={[0.08, 0.08, 0.46, 16]} />
            <meshStandardMaterial color="#ff7b2e" roughness={0.5} />
          </mesh>
          <mesh position={[0, 0.62, 0]}>
            <cylinderGeometry args={[0.085, 0.085, 0.06, 16]} />
            <meshBasicMaterial color="#ff3b8f" toneMapped={false} />
          </mesh>
        </group>
      )}
      {gun !== undefined && (
        <group>
          {/* weapon case */}
          <mesh position={[0, 0.1, 0]}>
            <boxGeometry args={[1.05, 0.2, 0.4]} />
            <meshStandardMaterial color="#3d4630" roughness={0.75} metalness={0.15} />
          </mesh>
          <mesh position={[0, 0.205, 0]}>
            <boxGeometry args={[1.07, 0.012, 0.42]} />
            <meshStandardMaterial color="#2a3022" roughness={0.8} />
          </mesh>
          {[-0.3, 0.3].map((x) => (
            <mesh key={x} position={[x, 0.12, 0.205]}>
              <boxGeometry args={[0.08, 0.06, 0.02]} />
              <meshStandardMaterial color="#9aa0a6" metalness={0.9} roughness={0.3} />
            </mesh>
          ))}
          <mesh position={[0, 0.215, 0]}>
            <boxGeometry args={[0.95, 0.005, 0.03]} />
            <meshBasicMaterial color={c} toneMapped={false} />
          </mesh>
          {/* the gun itself, laid on the lid */}
          <group position={[-0.62 * (gun === 4 || gun === 6 ? 1.05 : 0.95), 0.27, -0.05]} scale={gun === 4 || gun === 6 ? 0.8 : 1}>
            <Gun weapon={gun} display />
          </group>
        </group>
      )}
    </group>
  );
}

function LootCrates({ session }: { session: Session }) {
  const refs = useRef<(THREE.Group | null)[]>([]);
  const labels = useRef<(HTMLDivElement | null)[]>([]);
  // which kind sits in each slot (re-render only when that changes)
  const kinds = useStore((st) => st.view?.loot.map((l) => `${l.id}:${l.kind}`).join(",") ?? "");
  const kindOf = useRef<number[]>(Array(12).fill(0));
  for (const kv of kinds.split(",")) {
    const [a, b] = kv.split(":").map(Number);
    if (kv && a >= 0 && a < 12) kindOf.current[a] = b;
  }
  useFrame(({ clock }) => {
    const loot = session.view?.loot ?? [];
    for (let i = 0; i < 12; i++) {
      const g = refs.current[i];
      if (!g) continue;
      const l = loot.find((x) => x.id === i);
      g.visible = !!l;
      const lab = labels.current[i];
      if (lab) lab.style.display = l ? "block" : "none";
      if (!l) continue;
      g.position.set(l.x / 256, 0, l.y / 256);
      g.rotation.y = i * 1.7 + Math.sin(clock.elapsedTime * 0.4 + i) * 0.08;
      if (lab && lab.textContent !== LOOT_LABEL[l.kind]) {
        lab.textContent = LOOT_LABEL[l.kind];
        lab.style.color = LOOT_COLORS[l.kind];
      }
    }
  });
  return (
    <>
      {Array.from({ length: 12 }, (_, i) => (
        <group key={i} ref={(el) => (refs.current[i] = el)} visible={false}>
          {kindOf.current[i] > 0 && <Crate kind={kindOf.current[i]} />}
          {/* phones skip the floating loot names: 12 page elements moved every frame is real lag there */}
          {!TOUCH && (
            <Html position={[0, 0.95, 0]} center zIndexRange={[4, 0]} style={{ pointerEvents: "none" }}>
              <div className="loot-tag" ref={(el) => (labels.current[i] = el)} />
            </Html>
          )}
        </group>
      ))}
    </>
  );
}

function zoneMaterial(color: string) {
  return new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    side: THREE.DoubleSide,
    blending: THREE.AdditiveBlending,
    uniforms: { uTime: { value: 0 }, uColor: { value: new THREE.Color(color) } },
    vertexShader: `varying vec2 vUv; void main(){ vUv = uv; gl_Position = projectionMatrix*modelViewMatrix*vec4(position,1.0); }`,
    fragmentShader: `uniform float uTime; uniform vec3 uColor; varying vec2 vUv;
      float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
      void main(){
        float lines = 0.5 + 0.5*sin(vUv.y*60.0 - uTime*4.0);
        float cols = 0.5 + 0.5*sin(vUv.x*420.0 + uTime*1.5);
        float fade = pow(1.0 - vUv.y, 1.6);
        float base = smoothstep(0.08, 0.0, vUv.y) * 1.2;
        float flick = 0.85 + 0.15 * h(vec2(floor(uTime*12.0), floor(vUv.x*80.0)));
        gl_FragColor = vec4(uColor * (1.0 + base), ((0.08 + 0.22*lines + 0.08*cols) * fade + base * 0.5) * flick); }`,
  });
}

function Zone({ session }: { session: Session }) {
  const wall = useRef<THREE.Mesh>(null);
  const next = useRef<THREE.Mesh>(null);
  const mat = useMemo(() => zoneMaterial("#a64dff"), []);
  useFrame(({ clock }) => {
    const r = session.room;
    mat.uniforms.uTime.value = clock.elapsedTime;
    if (!r || !wall.current || !next.current) return;
    const show = r.status === ST_LIVE || r.status === ST_COUNTDOWN || r.status === ST_ENDED;
    wall.current.visible = show && r.zone.r > 0;
    wall.current.position.set(r.zone.x / 256, 2, r.zone.y / 256);
    wall.current.scale.set(r.zone.r / 256, 1, r.zone.r / 256);
    const nr = r.next.r;
    next.current.visible = show && nr > 0 && nr < r.zone.r - 10;
    next.current.position.set(r.next.x / 256, 0.04, r.next.y / 256);
    next.current.scale.set(nr / 256, nr / 256, 1);
    // danger hum when outside
    const p = session.myPos();
    if (p && session.view?.me.alive && r.status === ST_LIVE) {
      const d = Math.hypot(p.x - r.zone.x, p.y - r.zone.y);
      audio.setZoneDanger(d > r.zone.r ? 1 : 0);
    } else audio.setZoneDanger(0);
  });
  return (
    <>
      <mesh ref={wall} material={mat} visible={false}>
        <cylinderGeometry args={[1, 1, 4, 128, 1, true]} />
      </mesh>
      <mesh ref={next} rotation-x={-Math.PI / 2} visible={false}>
        <ringGeometry args={[0.992, 1, 160]} />
        <meshBasicMaterial color="#cfd8ff" transparent opacity={0.32} />
      </mesh>
    </>
  );
}

const PING_COLORS = ["#fff", "#9fb4ff", "#ff5d5d", "#ffd166", "#c9c9c9", "#ff3b3b", "#ffd166", "#c9ccd1", "#38e1ff", "#ff9a3c"];

function Fx({ session }: { session: Session }) {
  const lowGfx = gfx(usePrefs()) === "low";
  const rings = useRef<(THREE.Mesh | null)[]>([]);
  const flashes = useRef<(THREE.PointLight | null)[]>([]);
  useFrame(() => {
    const now = performance.now();
    const pings = session.fx.filter((f) => f.kind === "ping" && now - f.at < 1400).slice(-10);
    for (let i = 0; i < 10; i++) {
      const m = rings.current[i];
      if (!m) continue;
      const f = pings[i];
      m.visible = !!f;
      if (!f) continue;
      const age = (now - f.at) / 1400;
      const me = session.myPos() ?? { x: f.x, y: f.y };
      const a = angleToRad(f.angle ?? 0);
      // an arc around you, pointing where the sound came from; closer sounds hug you tighter
      const radius = 1.3 + Math.min(f.dist ?? 4, 12) * 0.12 + age * 0.6;
      m.position.set(me.x / 256, 0.06, me.y / 256);
      m.rotation.set(-Math.PI / 2, 0, -a);
      m.scale.set(radius, radius, 1);
      const mat = m.material as THREE.MeshBasicMaterial;
      mat.color.set(PING_COLORS[f.sub ?? 1]);
      mat.opacity = 0.85 * (1 - age);
    }
    const shots = session.fx.filter((f) => f.kind === "shot" && now - f.at < 120).slice(-3);
    for (let i = 0; i < 3; i++) {
      const l = flashes.current[i];
      if (!l) continue;
      const f = shots[i];
      if (!f) {
        l.intensity = 0;
        continue;
      }
      const a = angleToRad(f.angle ?? 0);
      l.position.set(f.x / 256 + Math.cos(a) * 0.7, 1.0, f.y / 256 + Math.sin(a) * 0.7);
      l.intensity = 10 * (1 - (now - f.at) / 120);
    }
  });
  return (
    <>
      {Array.from({ length: 10 }, (_, i) => (
        <mesh key={i} ref={(el) => (rings.current[i] = el)} rotation-x={-Math.PI / 2} visible={false}>
          <ringGeometry args={[0.86, 1, 24, 1, -0.32, 0.64]} />
          <meshBasicMaterial transparent opacity={0} toneMapped={false} side={THREE.DoubleSide} />
        </mesh>
      ))}
      {Array.from({ length: TOUCH ? 0 : lowGfx ? 1 : 3 }, (_, i) => (
        <pointLight key={i} ref={(el) => (flashes.current[i] = el)} color="#ffb347" intensity={0} distance={4} decay={1.5} />
      ))}
    </>
  );
}

function CameraRig({ session }: { session: Session }) {
  const { camera } = useThree();
  useEffect(
    () => () => {
      occlusion.active = false;
    },
    [],
  );
  const look = useRef(new THREE.Vector3(16, 0, 16));
  const diedAt = useRef(0);
  const diedYaw = useRef(0);
  const diedPos = useRef({ x: 0, y: 0 });
  const startedNight = useRef("");
  const pos = useRef(new THREE.Vector3(16, 30, 30));
  // scratch vectors: the camera runs every frame, so it allocates nothing
  const wantPos = useMemo(() => new THREE.Vector3(), []);
  const wantLook = useMemo(() => new THREE.Vector3(), []);
  /** the shoulder camera's distance: pulls in at once when a wall gets behind you, eases back out */
  const camDist = useRef(-1);
  useFrame((_, dt) => {
    const p = session.myPos();
    const r = session.room;
    const playing = p && r && (r.status === ST_LIVE || r.status === ST_COUNTDOWN) && session.view?.me.alive;
    // a new night: start behind your own back, looking the way you spawned facing
    const night = r ? `${r.matchNo}:${r.status === ST_COUNTDOWN || r.status === ST_LIVE}` : "";
    if (r && (r.status === ST_COUNTDOWN || r.status === ST_LIVE) && session.view && night !== startedNight.current) {
      startedNight.current = night;
      controls.view = "chase";
      // face the crossroads: open ground, not the wall you spawned against
      const me = session.view.me;
      controls.camYaw = Math.atan2((MAP_W / 2) * 256 - me.y, (MAP_W / 2) * 256 - me.x);
      controls.camPitch = 0.14;
    }
    // killed: the camera leaves your shoulder and rises slowly over the body
    const killed = !!p && !!r && r.status === ST_LIVE && session.view?.me.alive === 0;
    if (killed && !diedAt.current) {
      diedAt.current = performance.now();
      diedYaw.current = angleToRad(session.input.aim); // the way the body faced: it falls back from there
      diedPos.current = { x: p!.x, y: p!.y };
    }
    if (!killed) diedAt.current = 0;
    // death cam: over the shoulder of whoever killed you
    const watched = killed ? session.view?.players.find((q) => (q.flags & VIS_WATCHED) !== 0) : undefined;
    if (watched && performance.now() - diedAt.current > 2500) {
      const a = angleToRad(watched.aim);
      const wx = watched.x / 256;
      const wz = watched.y / 256;
      wantPos.set(wx - Math.cos(a) * 3.4, 2.4, wz - Math.sin(a) * 3.4);
      wantLook.set(wx + Math.cos(a) * 3, 0.8, wz + Math.sin(a) * 3);
      const k = 1 - Math.pow(0.05, dt);
      pos.current.lerp(wantPos, k);
      look.current.lerp(wantLook, k);
    } else if (killed) {
      const t = (performance.now() - diedAt.current) / 1000;
      const rise = 1 - Math.exp(-t / 1.6);
      const yaw = diedYaw.current + t * 0.18;
      const bx = diedPos.current.x / 256 - Math.cos(diedYaw.current) * 0.7; // the chest, after falling back
      const bz = diedPos.current.y / 256 - Math.sin(diedYaw.current) * 0.7;
      const dist = 2.4 + 3.2 * rise;
      wantPos.set(bx - Math.cos(yaw) * dist, 1.5 + 5 * rise, bz - Math.sin(yaw) * dist);
      wantLook.set(bx, 0.2, bz);
      const k = 1 - Math.pow(0.02, dt);
      pos.current.lerp(wantPos, k);
      look.current.lerp(wantLook, k);
    } else if (playing && controls.view === "chase" && controls.touchAim === null) {
      // PUBG-style third person: the mouse turns the camera (yaw) and tilts it (pitch);
      // you face where it looks and the crosshair sits dead centre.
      const a = controls.camYaw;
      const pitch = controls.camPitch;
      const ads = controls.adsK;
      const sniper = session.view?.me.weapon === 4;
      const fx = Math.cos(a);
      const fz = Math.sin(a);
      const shoulder = 0.42 + 0.3 * ads; // the body sits just left of the crosshair: back and gun in view
      // the point the camera orbits: just above and right of your shoulder
      const tx = p!.x / 256 - fz * shoulder;
      const tz = p!.y / 256 + fx * shoulder;
      const ty = 1.15 + controls.chaseHeight * 0.06;
      const dir = { x: fx * Math.cos(pitch), y: -Math.sin(pitch), z: fz * Math.cos(pitch) };
      let d = controls.chaseDist * 0.62 + ((sniper ? 1.8 : 2.3) - controls.chaseDist * 0.62) * ads;
      // pull in before a wall gets between the camera and you
      const steps = Math.ceil(d / 0.12);
      for (let i = 1; i <= steps; i++) {
        const t = (i / steps) * d;
        const sx = tx - dir.x * t;
        const sy = ty - dir.y * t;
        const sz = tz - dir.z * t;
        if (sy < 2.0 && isWall(Math.floor(sx), Math.floor(sz))) {
