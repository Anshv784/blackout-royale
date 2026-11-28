// dev-only inspection page (not shipped): look at the Yard from any point.
// ?c=x,y,z camera  &t=x,y,z target  &lit=1 for a flat fill light  &shots=1 to fire into a wall
import { Buffer } from "buffer";
(globalThis as any).Buffer = Buffer;
import { createRoot } from "react-dom/client";
import { Canvas, useFrame } from "@react-three/fiber";
import * as THREE from "three";
import { Arena } from "./scene/Arena";
import { Details, ejectCasing, bulletHole } from "./scene/Details";
import { Soldier, type Motion } from "./scene/Soldier";
import { Suspense, useRef } from "react";

const q = new URLSearchParams(location.search);
const v3 = (s: string | null, d: number[]) => (s ? s.split(",").map(Number) : d);
const [cx, cy, cz] = v3(q.get("c"), [20, 2, 20]);
const [tx, ty, tz] = v3(q.get("t"), [22, 1, 22]);
const [sx, , sz] = v3(q.get("s"), [cx, cy, cz]);
const [lx, ly, lz] = v3(q.get("l"), [tx, ty, tz]);
const fakeSession: any = { room: { matchNo: 1 }, myPos: () => null, looted: [] };
// ?looted=1: four emptied crates (gun case, medkit, vest, gadget) in a row in front of x=12,z=2.5
if (q.get("looted")) setTimeout(() => [3, 1, 2, 9].forEach((kind, i) => fakeSession.looted.push({ x: (12.6 + i * 0.95) * 256, y: 2.0 * 256, kind, at: performance.now() })), 2500);

function Rig() {
  useFrame(({ camera }) => {
    camera.position.set(cx, cy, cz);
    camera.lookAt(lx, ly, lz);
  });
  return null;
}

/** ?soldier=x,z&w=weapon&rp=0.4 (reload frozen at 40%) &pk=0.5 (pickup frozen at 50%) &yaw=rad */
function QaSoldier() {
  const [sx2, sz2] = (q.get("soldier") ?? "").split(",").map(Number);
  const weapon = Number(q.get("w") ?? 3);
  const rp = q.get("rp");
  const pk = q.get("pk");
  const dur = 2000;
  const motion = useRef<Motion>({ speed: 0, firing: false, reloading: !!rp, downed: false, throwAt: 0, torch: true });
  useFrame(() => {
    const now = performance.now();
    if (rp) {
      motion.current.reloading = true;
      motion.current.reloadDur = dur;
      // ?rp=loop plays it over and over; a number freezes it there
      motion.current.reloadAt = rp === "loop" ? now - ((now / dur) % 1) * dur : now - Number(rp) * dur;
    }
    if (pk) motion.current.pickAt = now - Number(pk) * 600;
  });
  if (!q.get("soldier")) return null;
  return (
    <group position={[sx2, 0, sz2]} rotation-y={-Number(q.get("yaw") ?? 0)}>
      <Soldier color="#ffd166" weapon={weapon} motion={motion} />
    </group>
  );
}

function Shots() {
  // driven by rendered frames, not timers: shader compiles can stall the page for seconds
  let frame = 0;
  let fired = 0;
  useFrame(() => {
    if (!q.get("shots")) return;
    frame++;
    if (frame < 20 || fired >= 20 || frame % 2) return;
    fired++;
    const a = Math.atan2(tz - sz, tx - sx);
    const j = (Math.random() - 0.5) * 0.25;
    bulletHole(sx * 256, sz * 256, (tx + Math.cos(a + j) * 0.05) * 256, (tz + Math.sin(a + j) * 0.05) * 256, 0.6 + Math.random() * 0.8);
    ejectCasing(sx, sz, a, Math.floor(Math.random() * 5), 1.0, 0);
    (window as any).__fired = fired;
  });
  return null;
}

createRoot(document.getElementById("r")!).render(
  <Canvas camera={{ fov: 60, near: 0.05 }} gl={{ antialias: true }} onCreated={({ gl, scene }) => { gl.toneMapping = THREE.ACESFilmicToneMapping; (window as any).__scene = scene; (window as any).__gl = gl; }}>
    <color attach="background" args={["#020203"]} />
    <ambientLight intensity={q.get("lit") ? 1.2 : 0.08} />
    {/* a torch from the camera */}
    <spotLight position={[cx, cy, cz]} angle={0.6} penumbra={0.5} distance={14} decay={1.2} intensity={30} color="#fff1d0" />
    <Rig />
    <Arena />
    <Details session={fakeSession} />
    <Shots />
    <Suspense fallback={null}>
      <QaSoldier />
    </Suspense>
  </Canvas>,
);
