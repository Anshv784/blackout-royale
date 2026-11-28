// Dev-only poster scene (not committed): an operator ploughing a dark field for points.
import { createRoot } from "react-dom/client";
import { Suspense, useEffect, useMemo, useRef } from "react";
import { Canvas, useFrame, useThree } from "@react-three/fiber";
import { EffectComposer, Bloom, Vignette } from "@react-three/postprocessing";
import { RoomEnvironment } from "three/examples/jsm/environments/RoomEnvironment.js";
import * as THREE from "three";
import { Avatar } from "./scene/Avatar";
import { stillMotion, type Motion } from "./scene/Soldier";
import { DEFAULT_LOOK } from "./game/look";

const WOOD = "#5a3a1e";
const IRON = "#6f747c";

function Env() {
  const { gl, scene } = useThree();
  useEffect(() => {
    const pm = new THREE.PMREMGenerator(gl);
    scene.environment = pm.fromScene(new RoomEnvironment(), 0.04).texture;
    (scene as any).environmentIntensity = 0.12;
  }, [gl, scene]);
  return null;
}

function Cam() {
  const { camera } = useThree();
  useEffect(() => {
    camera.position.set(-0.35, 1.2, 5.3);
    camera.lookAt(-0.95, 0.7, 0);
  }, [camera]);
  return null;
}

/** dark soil, the fresh furrow behind the plough, and older rows */
function Field() {
  const rows = useMemo(() => {
    const out: [number, number, number, number][] = [];
    for (const z of [-2.6, -1.3, 1.3, 2.6]) for (let x = 3; x > -16; x -= 0.9) out.push([x, z + 0.18, 0.86, 0.5]);
    return out;
  }, []);
  return (
    <group>
      <mesh rotation-x={-Math.PI / 2} receiveShadow>
        <planeGeometry args={[60, 60]} />
        <meshStandardMaterial color="#1a130d" roughness={1} />
      </mesh>
      {rows.map(([x, z, l, o], i) => (
        <mesh key={i} position={[x, 0.04, z]} receiveShadow castShadow>
          <boxGeometry args={[l, 0.08, 0.22]} />
          <meshStandardMaterial color="#1c140d" roughness={1} transparent opacity={o} />
        </mesh>
      ))}
      {/* the fresh furrow: two soil ridges and the cut between them, from the blade back */}
      {[-0.17, 0.17].map((z) => (
        <mesh key={z} position={[-6.8, 0.06, z]} castShadow receiveShadow>
          <boxGeometry args={[9.2, 0.12, 0.16]} />
          <meshStandardMaterial color="#2b1d12" roughness={1} />
        </mesh>
      ))}
      <mesh position={[-6.8, 0.012, 0]} rotation-x={-Math.PI / 2}>
        <planeGeometry args={[9.2, 0.2]} />
        <meshStandardMaterial color="#0a0705" roughness={1} />
      </mesh>
    </group>
  );
}

function Plough() {
  const rope = useMemo(() => {
    const c = new THREE.CatmullRomCurve3([new THREE.Vector3(-0.12, 0.78, 0.0), new THREE.Vector3(-0.6, 0.5, 0.02), new THREE.Vector3(-1.08, 0.46, 0)]);
    return new THREE.TubeGeometry(c, 24, 0.012, 6, false);
  }, []);
  return (
    <group>
      <mesh geometry={rope} castShadow>
        <meshStandardMaterial color="#b89a6a" roughness={0.9} />
      </mesh>
      {/* beam from the hitch back to the blade */}
      <mesh position={[-1.6, 0.36, 0]} rotation-z={0.22} castShadow>
        <boxGeometry args={[1.15, 0.07, 0.07]} />
        <meshStandardMaterial color={WOOD} roughness={0.8} />
      </mesh>
      {/* blade and share, dug into the soil */}
      <mesh position={[-2.12, 0.12, 0]} rotation-z={-0.5} castShadow>
        <boxGeometry args={[0.36, 0.26, 0.05]} />
        <meshStandardMaterial color={IRON} metalness={0.8} roughness={0.35} />
      </mesh>
      <mesh position={[-1.92, 0.03, 0]} rotation-z={Math.PI / 2} castShadow>
        <coneGeometry args={[0.07, 0.34, 4]} />
        <meshStandardMaterial color={IRON} metalness={0.8} roughness={0.35} />
      </mesh>
      {/* two handles rising back */}
      {[-0.17, 0.17].map((z) => (
        <mesh key={z} position={[-2.45, 0.42, z]} rotation-z={-0.75} castShadow>
          <boxGeometry args={[0.9, 0.05, 0.05]} />
          <meshStandardMaterial color={WOOD} roughness={0.8} />
        </mesh>
      ))}
      <mesh position={[-2.74, 0.73, 0]} castShadow>
        <boxGeometry args={[0.05, 0.05, 0.4]} />
        <meshStandardMaterial color={WOOD} roughness={0.8} />
      </mesh>
      {/* the hitch ring */}
      <mesh position={[-1.08, 0.46, 0]} rotation-y={Math.PI / 2}>
        <torusGeometry args={[0.04, 0.01, 8, 16]} />
        <meshStandardMaterial color={IRON} metalness={0.9} roughness={0.3} />
      </mesh>
    </group>
  );
}

/** gold points popping out of the fresh furrow */
function Points() {
  const coins = useMemo(() => {
    const r = (a: number, b: number, s: number) => a + (b - a) * ((Math.sin(s * 12.9898) * 43758.5453) % 1 + 1) % 1;
    return Array.from({ length: 16 }, (_, i) => ({
      p: [r(-2.4, -5.2, i + 1), r(0.12, 1.25, i + 7), r(-0.32, 0.32, i + 13)] as [number, number, number],
      rot: [r(0, 3, i + 3), r(0, 3, i + 5), r(0, 3, i + 9)] as [number, number, number],
      s: r(0.7, 1.15, i + 11),
    }));
  }, []);
  const g = useRef<THREE.Group>(null);
  useFrame(({ clock }) => g.current?.children.forEach((c, i) => (c.rotation.y = clock.elapsedTime * 1.4 + i)));
  return (
    <group ref={g}>
      {coins.map((c, i) => (
        <mesh key={i} position={c.p} rotation={c.rot} scale={c.s}>
          <cylinderGeometry args={[0.05, 0.05, 0.012, 24]} />
          <meshStandardMaterial color="#ffcc55" emissive="#ffb020" emissiveIntensity={1.6} metalness={0.9} roughness={0.25} />
        </mesh>
      ))}
      <pointLight position={[-3.4, 0.5, 0]} color="#ffb347" intensity={6} distance={3.5} />
    </group>
  );
}

function Operator() {
  const motion = useRef<Motion>({ ...stillMotion(), speed: 1, torch: true });
  return (
    <group rotation-y={0.05}>
      <Avatar color="#ffd166" ring={false} weapon={3} motion={motion} look={{ ...DEFAULT_LOOK, char: 1 }} />
    </group>
  );
}

/** the torch beam: a soft additive cone out ahead of him, and the light it throws on the field */
function Beam() {
  const spot = useRef<THREE.SpotLight>(null);
  const tgt = useMemo(() => new THREE.Object3D(), []);
  useEffect(() => {
    tgt.position.set(5, 0, 0.1);
    if (spot.current) spot.current.target = tgt;
  }, [tgt]);
  return (
    <group>
      <primitive object={tgt} />
      <group position={[0.5, 0.86, 0.05]} rotation-z={Math.PI / 2 + 0.16}>
        {[0.035, 0.022, 0.012].map((o, i) => (
          <mesh key={i} position={[0, -1.1 - i * 0.35, 0]}>
            <coneGeometry args={[0.35 + i * 0.25, 2.2 + i * 0.7, 48, 1, true]} />
            <meshBasicMaterial color="#ffd89a" transparent opacity={o} blending={THREE.AdditiveBlending} depthWrite={false} side={THREE.DoubleSide} fog={false} />
          </mesh>
        ))}
        {/* the torch lens itself, glowing */}
        <mesh position={[0, 0.02, 0]}>
          <sphereGeometry args={[0.03, 16, 16]} />
          <meshBasicMaterial color="#fff4d6" toneMapped={false} />
        </mesh>
      </group>
      <spotLight ref={spot} position={[0.62, 0.92, 0.04]} angle={0.38} penumbra={0.7} intensity={45} distance={10} color="#ffe2a8" castShadow />
    </group>
  );
}

function Scene() {
  return (
    <>
      <color attach="background" args={["#04050a"]} />
      <fog attach="fog" args={["#04050a", 4, 16]} />
      <Env />
      <Cam />
      <ambientLight intensity={0.1} />
      {/* moonlight from behind: rims him and shows the soil rows */}
      <directionalLight position={[-5, 6, -4]} intensity={0.9} color="#7f95d6" />
      {/* soft cool fill on his front so the mask and coat read */}
      <pointLight position={[0.6, 1.9, 2.6]} intensity={7} distance={7} color="#a9b8ff" />
      {/* warm rim from the points behind him */}
      <pointLight position={[-1.4, 1.2, -0.6]} intensity={4} distance={4} color="#ffb04a" />
      <Suspense fallback={null}>
        <Field />
        {/* he walks toward the camera's right, dragging the plough behind */}
        <group rotation-y={-0.68}>
          <Plough />
          <Points />
          <Operator />
          <Beam />
        </group>
      </Suspense>
      <EffectComposer>
        <Bloom intensity={0.8} luminanceThreshold={0.6} luminanceSmoothing={0.3} mipmapBlur />
        <Vignette darkness={0.65} offset={0.3} />
      </EffectComposer>
    </>
  );
}

createRoot(document.getElementById("r")!).render(
  <Canvas shadows dpr={1.5} camera={{ fov: 38, near: 0.05, far: 80 }} gl={{ antialias: true, preserveDrawingBuffer: true }}>
    <Scene />
  </Canvas>,
);
