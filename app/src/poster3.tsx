// Dev-only poster (not committed): the last one standing in the light, a crowned winner (3 gold
// stars, one per win) above him, points raining down. No text.
import { createRoot } from "react-dom/client";
import { Suspense, useEffect, useMemo, useRef } from "react";
import { Canvas, useFrame, useThree } from "@react-three/fiber";
import { EffectComposer, Bloom, Vignette } from "@react-three/postprocessing";
import { RoomEnvironment } from "three/examples/jsm/environments/RoomEnvironment.js";
import * as THREE from "three";
import { Avatar } from "./scene/Avatar";
import { stillMotion, type Motion } from "./scene/Soldier";
import { DEFAULT_LOOK } from "./game/look";

const rnd = (s: number) => ((Math.sin(s * 12.9898 + 78.233) * 43758.5453) % 1 + 1) % 1;

function Env() {
  const { gl, scene } = useThree();
  useEffect(() => {
    const pm = new THREE.PMREMGenerator(gl);
    scene.environment = pm.fromScene(new RoomEnvironment(), 0.04).texture;
    (scene as any).environmentIntensity = 0.08;
  }, [gl, scene]);
  return null;
}

function Cam() {
  const { camera } = useThree();
  useEffect(() => {
    camera.position.set(0.0, 1.25, 4.6);
    camera.lookAt(0, 1.3, 0);
  }, [camera]);
  return null;
}

function Hero() {
  const motion = useRef<Motion>({ ...stillMotion(), torch: true });
  useEffect(() => {
    const t = setTimeout(() => {
      motion.current.emote = 4; // dance
      motion.current.emoteAt = performance.now();
    }, Number(new URLSearchParams(location.search).get("emote") ?? 8000));
    return () => clearTimeout(t);
  }, []);
  return (
    <group rotation-y={-Math.PI / 2 + 0.25}>
      <Avatar color="#ffd166" ring={false} weapon={3} motion={motion} look={{ ...DEFAULT_LOOK, char: 1 }} />
    </group>
  );
}

/** beaten rivals, crouched in the dark at the edges */
function Rivals() {
  // every rival has found him: torches on, all aiming at the guy dancing in the light
  const ops: { char: number; pos: [number, number, number]; rot: number }[] = [
    { char: 2, pos: [-1.5, 0, -1.2], rot: 0 },
    { char: 5, pos: [1.55, 0, -1.15], rot: 0 },
    { char: 6, pos: [-1.75, 0, 0.95], rot: 0 },
    { char: 3, pos: [1.8, 0, 1.0], rot: 0 },
  ];
  return (
    <>
      {ops.map((o, i) => (
        // soldiers face +x: turn each one to face the dancer
        <Rival key={i} {...o} rot={Math.atan2(o.pos[2], -o.pos[0])} />
      ))}
      <pointLight position={[0, 2.2, -2.6]} intensity={9} distance={7} color="#8fa6ff" />
      <pointLight position={[0, 1.4, 3.2]} intensity={3} distance={6} color="#8fa6ff" />
    </>
  );
}

function Rival({ char, pos, rot }: { char: number; pos: [number, number, number]; rot: number }) {
  const motion = useRef<Motion>({ ...stillMotion(), torch: true });
  return (
    <group position={pos} rotation-y={rot}>
      <Avatar color="#555" ring={false} weapon={3} motion={motion} look={{ ...DEFAULT_LOOK, char }} />
    </group>
  );
}

/** a red laser sight from a rival's gun to a dot on the dancer's chest */
function Laser({ from, to }: { from: [number, number, number]; to: [number, number, number] }) {
  const { pos, quat, len } = useMemo(() => {
    const a = new THREE.Vector3(...from), b = new THREE.Vector3(...to);
    const d = b.clone().sub(a);
    const len = d.length();
    const quat = new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), d.clone().normalize());
    return { pos: a.clone().add(d.multiplyScalar(0.5)), quat, len };
  }, [from, to]);
  return (
    <>
      <mesh position={pos} quaternion={quat}>
        <cylinderGeometry args={[0.004, 0.004, len, 8]} />
        <meshBasicMaterial color="#ff2a2a" toneMapped={false} />
      </mesh>
      <mesh position={to}>
        <sphereGeometry args={[0.022, 16, 16]} />
        <meshBasicMaterial color="#ff4040" toneMapped={false} />
      </mesh>
      <pointLight position={to} intensity={0.25} distance={0.4} color="#ff3030" />
    </>
  );
}

function starShape(r1: number, r2: number) {
  const s = new THREE.Shape();
  for (let i = 0; i < 10; i++) {
    const a = (i / 10) * Math.PI * 2 + Math.PI / 2;
    const r = i % 2 ? r2 : r1;
    const x = Math.cos(a) * r;
    const y = Math.sin(a) * r;
    if (i === 0) s.moveTo(x, y);
    else s.lineTo(x, y);
  }
  s.closePath();
  return s;
}

/** the winner's crown: three gold stars in an arc over his head, the middle one biggest */
function Stars() {
  const geo = useMemo(() => new THREE.ExtrudeGeometry(starShape(0.22, 0.095), { depth: 0.06, bevelEnabled: true, bevelSize: 0.02, bevelThickness: 0.02, bevelSegments: 3 }), []);
  const g = useRef<THREE.Group>(null);
  useFrame(({ clock }) => g.current?.children.forEach((c, i) => (c.rotation.y = Math.sin(clock.elapsedTime * 0.8 + i) * 0.35)));
  const at: [number, number, number, number][] = [
    [-0.5, 2.12, 0, 0.6],
    [0, 2.32, 0, 0.85],
    [0.5, 2.12, 0, 0.6],
  ];
  return (
    <group ref={g}>
      {at.map(([x, y, z, s], i) => (
        <mesh key={i} geometry={geo} position={[x, y, z]} scale={s}>
          <meshStandardMaterial color="#ffd166" emissive="#ffb020" emissiveIntensity={2.2} metalness={0.85} roughness={0.25} />
        </mesh>
      ))}
    </group>
  );
}

/** points falling out of the light */
function Rain() {
  const coins = useMemo(
    () =>
      Array.from({ length: 26 }, (_, i) => {
        const a = rnd(i + 1) * Math.PI * 2;
        const r = 0.45 + rnd(i + 2) * 0.9;
        return {
          p: [Math.cos(a) * r, 0.25 + rnd(i + 3) * 2.6, Math.sin(a) * r * 0.6] as [number, number, number],
          rot: [rnd(i + 4) * 3, rnd(i + 5) * 3, rnd(i + 6) * 3] as [number, number, number],
          s: 0.6 + rnd(i + 7) * 0.7,
        };
      }),
    [],
  );
  return (
    <>
      {coins.map((c, i) => (
        <mesh key={i} position={c.p} rotation={c.rot} scale={c.s}>
          <cylinderGeometry args={[0.05, 0.05, 0.012, 24]} />
          <meshStandardMaterial color="#ffcc55" emissive="#ffa818" emissiveIntensity={1.4} metalness={0.9} roughness={0.25} />
        </mesh>
      ))}
      {/* a few landed at his feet */}
      {Array.from({ length: 14 }, (_, i) => {
        const a = rnd(i + 40) * Math.PI * 2;
        const r = 0.25 + rnd(i + 41) * 0.75;
        return (
          <mesh key={`f${i}`} position={[Math.cos(a) * r, 0.007, Math.sin(a) * r]} rotation-y={rnd(i + 42) * 3}>
            <cylinderGeometry args={[0.05, 0.05, 0.012, 24]} />
            <meshStandardMaterial color="#ffcc55" emissive="#ffa818" emissiveIntensity={0.9} metalness={0.9} roughness={0.25} />
          </mesh>
        );
      })}
    </>
  );
}

/** the single beam from above: the lights are on for the winner only */
function Light() {
  const spot = useRef<THREE.SpotLight>(null);
  const tgt = useMemo(() => new THREE.Object3D(), []);
  useEffect(() => {
    tgt.position.set(0, 0, 0);
    if (spot.current) spot.current.target = tgt;
  }, [tgt]);
  return (
    <>
      <primitive object={tgt} />
      <spotLight ref={spot} position={[0, 7, 0.6]} angle={0.2} penumbra={0.55} intensity={110} distance={14} color="#ffe6b0" castShadow />
      {/* the visible shaft of light */}
      {[0.014, 0.009, 0.005].map((o, i) => (
        <mesh key={i} position={[0, 3.5, 0.3]}>
          <cylinderGeometry args={[0.45 + i * 0.15, 1.15 + i * 0.3, 7, 48, 1, true]} />
          <meshBasicMaterial color="#ffdca0" transparent opacity={o} blending={THREE.AdditiveBlending} depthWrite={false} side={THREE.DoubleSide} />
        </mesh>
      ))}
      {/* warm glow from the stars onto him */}
      <pointLight position={[0, 2.4, 0.6]} intensity={3} distance={4} color="#ffb84d" />
      {/* soft front fill so his face and kit read */}
      <pointLight position={[0.4, 1.5, 2.2]} intensity={5} distance={5} color="#ffe2b8" />
    </>
  );
}

function Floor() {
  return (
    <mesh rotation-x={-Math.PI / 2} receiveShadow>
      <planeGeometry args={[40, 40]} />
      <meshStandardMaterial color="#14161b" roughness={0.9} />
    </mesh>
  );
}

function Scene() {
  return (
    <>
      <color attach="background" args={["#030407"]} />
      <fog attach="fog" args={["#030407", 4, 11]} />
      <Env />
      <Cam />
      <ambientLight intensity={0.03} />
      <directionalLight position={[-3, 4, -6]} intensity={0.35} color="#5b6fb0" />
      <Suspense fallback={null}>
        <Floor />
        <Hero />
        <Rivals />
        <Stars />
        <Rain />
        <Light />
      </Suspense>
      <EffectComposer>
        <Bloom intensity={1.0} luminanceThreshold={0.55} luminanceSmoothing={0.3} mipmapBlur />
        <Vignette darkness={0.8} offset={0.25} />
      </EffectComposer>
    </>
  );
}

createRoot(document.getElementById("r")!).render(
  <Canvas shadows dpr={2} camera={{ fov: 42, near: 0.05, far: 80 }} gl={{ antialias: true, preserveDrawingBuffer: true }}>
    <Scene />
  </Canvas>,
);
