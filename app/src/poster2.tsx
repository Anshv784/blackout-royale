// Dev-only poster (not committed): "what you see" vs "what was actually there".
// ?lights=0 → only your torch; ?lights=1 → the lights come on and everyone is revealed.
import { createRoot } from "react-dom/client";
import { Suspense, useEffect, useMemo, useRef } from "react";
import { Canvas, useThree } from "@react-three/fiber";
import { EffectComposer, Bloom, Vignette } from "@react-three/postprocessing";
import { RoomEnvironment } from "three/examples/jsm/environments/RoomEnvironment.js";
import * as THREE from "three";
import { Avatar } from "./scene/Avatar";
import { stillMotion, type Motion } from "./scene/Soldier";
import { DEFAULT_LOOK } from "./game/look";

const LIGHTS = new URLSearchParams(location.search).get("lights") === "1";

function Env() {
  const { gl, scene } = useThree();
  useEffect(() => {
    const pm = new THREE.PMREMGenerator(gl);
    scene.environment = pm.fromScene(new RoomEnvironment(), 0.04).texture;
    (scene as any).environmentIntensity = LIGHTS ? 0.55 : 0.03;
  }, [gl, scene]);
  return null;
}

function Cam() {
  const { camera } = useThree();
  useEffect(() => {
    camera.position.set(1.7, 1.55, 4.3);
    camera.lookAt(-0.35, 0.75, -0.2);
  }, [camera]);
  return null;
}

type Op = { char: number; pos: [number, number, number]; rot: number; crouch?: boolean; emote?: number; torch?: boolean; weapon?: number; outfit?: number };
// you, in the middle, torch out ahead; the rest are crowded round you, just outside the beam
const OPS: Op[] = [
  { char: 3, pos: [0, 0, 0], rot: -0.25, torch: true, weapon: 3 },
  { char: 5, pos: [-0.75, 0, -0.35], rot: -0.6, crouch: true, weapon: 1 },
  { char: 2, pos: [-1.35, 0, 0.55], rot: -0.4, weapon: 2 },
  { char: 1, pos: [-0.35, 0, -1.25], rot: 0.2, emote: 3, weapon: 3 },
  { char: 6, pos: [0.45, 0, -0.85], rot: -1.4, crouch: true, weapon: 5 },
  { char: 4, pos: [-1.6, 0, -0.75], rot: 0.1, emote: 2, weapon: 0, outfit: 2 },
];

function Operator({ o }: { o: Op }) {
  const motion = useRef<Motion>({ ...stillMotion(), torch: !!o.torch, crouch: !!o.crouch });
  useEffect(() => {
    if (o.emote === undefined) return;
    const t = setTimeout(() => {
      motion.current.emote = o.emote;
      motion.current.emoteAt = performance.now();
    }, 2500);
    return () => clearTimeout(t);
  }, [o.emote]);
  return (
    <group position={o.pos} rotation-y={o.rot}>
      <Avatar color="#ffd166" ring={false} weapon={o.weapon ?? 3} motion={motion} look={{ ...DEFAULT_LOOK, char: o.char, outfit: o.outfit ?? 0 }} />
    </group>
  );
}

function Crates() {
  const crates: [number, number, number, number][] = [
    [-0.55, 0.25, 0.35, 0.5],
    [0.95, 0.3, -0.25, 0.6],
    [-2.3, 0.3, 0.1, 0.6],
    [1.2, 0.22, 1.2, 0.44],
  ];
  return (
    <>
      {crates.map(([x, y, z, s], i) => (
        <mesh key={i} position={[x, y, z]} rotation-y={i * 0.6} castShadow receiveShadow>
          <boxGeometry args={[s, s, s]} />
          <meshStandardMaterial color="#5b4a2f" roughness={0.9} />
        </mesh>
      ))}
    </>
  );
}

function Ground() {
  const tex = useMemo(() => {
    const c = document.createElement("canvas");
    c.width = c.height = 512;
    const x = c.getContext("2d")!;
    x.fillStyle = "#2a2d33";
    x.fillRect(0, 0, 512, 512);
    x.strokeStyle = "rgba(255,255,255,0.05)";
    for (let i = 0; i <= 512; i += 64) {
      x.beginPath(); x.moveTo(i, 0); x.lineTo(i, 512); x.stroke();
      x.beginPath(); x.moveTo(0, i); x.lineTo(512, i); x.stroke();
    }
    const t = new THREE.CanvasTexture(c);
    t.wrapS = t.wrapT = THREE.RepeatWrapping;
    t.repeat.set(10, 10);
    return t;
  }, []);
  return (
    <mesh rotation-x={-Math.PI / 2} receiveShadow>
      <planeGeometry args={[40, 40]} />
      <meshStandardMaterial map={tex} roughness={0.95} />
    </mesh>
  );
}

/** your torch: a beam out ahead (toward the camera's right) */
function Torch() {
  const spot = useRef<THREE.SpotLight>(null);
  const tgt = useMemo(() => new THREE.Object3D(), []);
  useEffect(() => {
    tgt.position.set(4.5, 0, 1.6);
    if (spot.current) spot.current.target = tgt;
  }, [tgt]);
  return (
    <>
      <primitive object={tgt} />
      <spotLight ref={spot} position={[0.55, 0.95, 0.15]} angle={0.36} penumbra={0.65} intensity={LIGHTS ? 6 : 40} distance={9} color="#ffe2a8" castShadow />
    </>
  );
}

function Scene() {
  return (
    <>
      <color attach="background" args={[LIGHTS ? "#3a4150" : "#030407"]} />
      <fog attach="fog" args={[LIGHTS ? "#3a4150" : "#030407", LIGHTS ? 8 : 3, LIGHTS ? 30 : 9]} />
      <Env />
      <Cam />
      {LIGHTS ? (
        <>
          <hemisphereLight args={["#e9eefc", "#3a3326", 1.4]} />
          <directionalLight position={[3, 7, 4]} intensity={2.4} color="#fff3dd" castShadow shadow-mapSize={[2048, 2048]} />
        </>
      ) : (
        <ambientLight intensity={0.012} />
      )}
      <Suspense fallback={null}>
        <Ground />
        <Crates />
        {OPS.map((o, i) => (
          <Operator key={i} o={o} />
        ))}
        <Torch />
      </Suspense>
      <EffectComposer>
        <Bloom intensity={LIGHTS ? 0.25 : 0.7} luminanceThreshold={0.7} mipmapBlur />
        <Vignette darkness={LIGHTS ? 0.4 : 0.75} offset={0.3} />
      </EffectComposer>
    </>
  );
}

createRoot(document.getElementById("r")!).render(
  <Canvas shadows dpr={2} camera={{ fov: 40, near: 0.05, far: 80 }} gl={{ antialias: true, preserveDrawingBuffer: true }}>
    <Scene />
  </Canvas>,
);
