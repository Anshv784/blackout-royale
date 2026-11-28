// dev-only (not shipped, never committed): measure and inspect how guns sit in the hands.
//   /hands.html?mode=gun&w=3          the gun alone, side view, in part space with a 5 cm grid
import { Buffer } from "buffer";
(globalThis as any).Buffer = Buffer;
import { createRoot } from "react-dom/client";
import { Canvas } from "@react-three/fiber";
import { OrthographicCamera } from "@react-three/drei";
import * as THREE from "three";
import { Suspense } from "react";
import { Gun, GUN_MODELS } from "./scene/Gun";
import { Soldier, type Motion } from "./scene/Soldier";
import { useFrame } from "@react-three/fiber";
import { useRef } from "react";
import { DEFAULT_LOOK } from "./game/look";

const q = new URLSearchParams(location.search);
const w = Number(q.get("w") ?? 3);
const view = q.get("view") ?? "side"; // side (looking at +z... from -z), top (looking down)

function Grid() {
  const lines: JSX.Element[] = [];
  for (let x = -0.2; x <= 1.4001; x += 0.05) {
    const major = Math.abs(Math.round(x * 10) - x * 10) < 1e-6;
    lines.push(<mesh key={"x" + x} position={[x, 0, -0.3]}><boxGeometry args={[major ? 0.003 : 0.0012, 0.6, 0.001]} /><meshBasicMaterial color={major ? "#5a6680" : "#2c3344"} /></mesh>);
  }
  for (let y = -0.3; y <= 0.3001; y += 0.05) {
    const major = Math.abs(Math.round(y * 10) - y * 10) < 1e-6;
    lines.push(<mesh key={"y" + y} position={[0.6, y, -0.3]}><boxGeometry args={[1.6, major ? 0.003 : 0.0012, 0.001]} /><meshBasicMaterial color={major ? "#5a6680" : "#2c3344"} /></mesh>);
  }
  return <>{lines}</>;
}
function Dot({ p, c }: { p?: number[]; c: string }) {
  if (!p) return null;
  return <mesh position={p as any} renderOrder={10}><sphereGeometry args={[0.012, 12, 8]} /><meshBasicMaterial color={c} depthTest={false} /></mesh>;
}

function App() {
  const m = GUN_MODELS[w];
  return (
    <Canvas gl={{ antialias: true }} dpr={2}>
      <OrthographicCamera makeDefault zoom={Number(q.get("zoom") ?? 1100)} position={view === "top" ? [0.6, 2, 0] : [0.6, 0, 2]} up={view === "top" ? [0, 0, -1] : [0, 1, 0]} onUpdate={(c) => c.lookAt(0.6, 0, 0)} />
      <ambientLight intensity={1.6} />
      <directionalLight position={[1, 2, 3]} intensity={2.2} />
      <Grid />
      <Suspense fallback={null}><Gun weapon={w} /></Suspense>
      <Dot p={m?.grip} c="#ff3355" />
      <Dot p={m?.front} c="#33d1ff" />
    </Canvas>
  );
}
/** ?mode=hold&op=1..6&w=0..7&pose=idle|walk|run|crouch|cwalk|prone|fire|reload&rp=0.3&c=x,y,z&t=x,y,z */
function HoldSoldier() {
  const pose = q.get("pose") ?? "idle";
  const motion = useRef<Motion>({ speed: pose === "walk" || pose === "cwalk" || pose === "strafe" || pose === "back" ? 1 : pose === "run" ? 2 : 0, dir: pose === "strafe" ? Math.PI / 2 : pose === "back" ? Math.PI : 0, firing: pose === "fire", reloading: pose === "reload", downed: false, throwAt: 0, torch: true, crouch: pose === "crouch" || pose === "cwalk", prone: pose === "prone" });
  useFrame(() => {
    const now = performance.now();
    // one shot when the page opens, then the trigger stays held (a real shot time changes per shot, not per frame)
    if (pose === "fire" && motion.current.shotAt === undefined) motion.current.shotAt = now;
    if (pose === "reload") { motion.current.reloading = true; motion.current.reloadDur = 2000; motion.current.reloadAt = now - Number(q.get("rp") ?? 0.3) * 2000; }
  });
  const sk = Number(q.get("sk") ?? 0);
  return <Soldier color="#ffd166" weapon={w} motion={motion} look={{ ...DEFAULT_LOOK, char: Number(q.get("op") ?? 1), finish: Number(q.get("fin") ?? 0), skins: Array(8).fill(sk) }} />;
}
function Cam() {
  const [cx, cy, cz] = (q.get("c") ?? "0.9,1.25,1.1").split(",").map(Number);
  const [tx, ty, tz] = (q.get("t") ?? "0.25,1.0,0.05").split(",").map(Number);
  const focus = q.get("focus");
  const v = new THREE.Vector3();
  useFrame(({ camera, scene }) => {
    if (focus) {
      // frame one hand: the right from outside right, the left from outside left, or both from above
      const hand = (n: string) => { const o = scene.getObjectByName(n); return o ? o.getWorldPosition(new THREE.Vector3()) : null; };
      const r = hand("mixamorigRightHand"), l = hand("mixamorigLeftHand");
      if (!r || !l) return;
      if (focus === "r") { v.copy(r); camera.position.set(r.x + 0.05, r.y + 0.06, r.z + 0.42); }
      else if (focus === "l") { v.copy(l); camera.position.set(l.x + 0.08, l.y + 0.02, l.z - 0.42); }
      else if (focus === "lb") { v.copy(l); camera.position.set(l.x + 0.1, l.y - 0.3, l.z - 0.25); }
      else if (focus === "lf") { v.copy(l); camera.position.set(l.x + 0.4, l.y + 0.05, l.z - 0.12); }
      else if (focus === "rf") { v.copy(r); camera.position.set(r.x + 0.4, r.y + 0.08, r.z + 0.15); }
      else { v.copy(r).lerp(l, 0.5); camera.position.set(v.x - 0.05, v.y + 0.6, v.z + 0.12); }
      camera.lookAt(v);
      return;
    }
    camera.position.set(cx, cy, cz); camera.lookAt(tx, ty, tz);
  });
  return null;
}
function HoldApp() {
  return (
    <Canvas camera={{ fov: 35, near: 0.02 }} gl={{ antialias: true }} dpr={1.5} onCreated={({ gl }) => { gl.toneMapping = THREE.ACESFilmicToneMapping; }}>
      <color attach="background" args={["#4a5262"]} />
      <hemisphereLight args={["#ffffff", "#8a7a66", 3.2]} />
      <directionalLight position={[2, 3, 2]} intensity={3.5} />
      <directionalLight position={[-2, 1, -2]} intensity={2.5} />
      <directionalLight position={[1, -2, 0]} intensity={1.5} />
      <Cam />
      <Suspense fallback={null}><HoldSoldier /></Suspense>
    </Canvas>
  );
}
if (q.get("mode") === "hero") for (const el of [document.documentElement, document.body, document.getElementById("r")!]) el.style.background = "transparent";
/** ?mode=hero: an operator on a transparent background, lit like a poster (for the README banner) */
function HeroApp() {
  return (
    <Canvas camera={{ fov: 24, near: 0.05 }} gl={{ antialias: true, alpha: true, preserveDrawingBuffer: true }} dpr={2} onCreated={({ gl }) => { gl.toneMapping = THREE.ACESFilmicToneMapping; gl.toneMappingExposure = 1.15; gl.setClearColor(0x000000, 0); }}>
      <hemisphereLight args={["#9fb4e6", "#1a1410", 0.9]} />
      {/* key: warm torchlight from the front */}
      <spotLight position={[2.2, 2.6, 2.4]} angle={0.5} penumbra={0.8} intensity={60} color="#ffd9a0" />
      {/* rims: cold moonlight behind one shoulder, gold behind the other */}
      <directionalLight position={[-2.5, 2.2, -2.5]} intensity={5} color="#8fb0ff" />
      <directionalLight position={[2.5, 1.5, -2.5]} intensity={4} color="#ffc070" />
      <directionalLight position={[0, -1, 2]} intensity={0.6} color="#ffd166" />
      <Cam />
      <Suspense fallback={null}><HoldSoldier /></Suspense>
    </Canvas>
  );
}
createRoot(document.getElementById("r")!).render(q.get("mode") === "hold" ? <HoldApp /> : q.get("mode") === "hero" ? <HeroApp /> : <App />);
// labels: every 0.1 along x and y, drawn in HTML over the canvas
const lab = document.createElement("div");
lab.style.cssText = "position:fixed;inset:0;pointer-events:none;font:12px monospace;color:#9fb0d0";
document.body.appendChild(lab);
if (q.get("mode") !== "hold" && q.get("mode") !== "hero") setTimeout(() => {
  const W = innerWidth, H = innerHeight, z = Number(q.get("zoom") ?? 1100);
  for (let x = -0.2; x <= 1.4; x += 0.1) { const d = document.createElement("div"); d.textContent = x.toFixed(1); d.style.cssText = `position:absolute;left:${W / 2 + (x - 0.6) * z - 10}px;top:${H - 18}px`; lab.appendChild(d); }
  for (let y = -0.3; y <= 0.3; y += 0.1) { const d = document.createElement("div"); d.textContent = y.toFixed(1); d.style.cssText = `position:absolute;left:4px;top:${H / 2 - y * z - 7}px`; lab.appendChild(d); }
}, 50);
