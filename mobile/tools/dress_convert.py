"""Turn a web scene dump (mapqa __dumpScene) into the native map dressing: one JSON per map with
every prop's geometry, transform and material, plus its textures as PNGs. Skips what the native
builder already makes (walls, the Yard floor) and what it animates itself (grass, cones, moths,
fireflies)."""
import json, sys, base64, hashlib, os
src, map_id, out_dir = sys.argv[1], int(sys.argv[2]), sys.argv[3]
d = json.load(open(src))
os.makedirs(out_dir + "/tex", exist_ok=True)
items, tex_names = [], {}

def tex(url):
    if not url: return None
    h = hashlib.sha1(url.encode()).hexdigest()[:10]
    if h not in tex_names:
        name = f"dress{map_id}_{h}.png"
        open(f"{out_dir}/tex/{name}", "wb").write(base64.b64decode(url.split(",", 1)[1]))
        tex_names[h] = name
    return tex_names[h]

def r(a, n=4):
    return [round(v, n) for v in a] if a else None

def flat(o):
    # unindexed, one normal per face (the web's flatShading)
    p, idx = o["pos"], o["index"] or list(range(len(o["pos"]) // 3))
    P, N, U = [], [], []
    uv = o["uv"]
    for t in range(0, len(idx), 3):
        a, b, c = idx[t:t + 3]
        A, B, C = [p[k * 3:k * 3 + 3] for k in (a, b, c)]
        e1 = [B[i] - A[i] for i in range(3)]; e2 = [C[i] - A[i] for i in range(3)]
        n = [e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0]]
        l = (sum(x * x for x in n) ** 0.5) or 1
        n = [x / l for x in n]
        for k in (a, b, c):
            P += p[k * 3:k * 3 + 3]; N += n
            if uv: U += uv[k * 2:k * 2 + 2]
    return P, N, U or None, None

skipped = []
for o in d:
    g, m, prm, col = o["geoType"], o["mat"], o["params"] or {}, o["color"]
    role = None
    if o["kind"] == "points" or m == "ShaderMaterial":
        skipped.append(("native", g, m)); continue
    if o["kind"] == "instanced" and o["instances"] and o["instances"] > 5000:
        skipped.append(("grass", g)); continue
    if map_id == 0:
        if g == "BoxGeometry" and prm.get("width") == 1 and prm.get("height") == 1 and prm.get("depth") == 1:
            skipped.append(("wall",)); continue
        if g == "PlaneGeometry" and prm.get("width") in (48, 200):
            skipped.append(("floor",)); continue
        if o["kind"] == "lines" and col in ("#31406b", "#8fb4ff"):
            skipped.append(("edges",)); continue
        if m == "MeshBasicMaterial" and col == "#ffd89a": role = "lamphead"
        if m == "MeshBasicMaterial" and col == "#ff3b3b": role = "beacon"
    else:
        if col == "#13303a": role = "water"
        if col == "#ffcf8a": role = "lantern"
        if g == "PlaneGeometry" and m == "MeshBasicMaterial" and o["map"] and prm.get("width") == 4.5: role = "glow"
    pos, nor, uv, idx = o["pos"], o["normal"], o["uv"], o["index"]
    if o.get("flat") and o["kind"] != "lines":
        pos, nor, uv, idx = flat(o)
    it = {
        "kind": o["kind"], "role": role, "m": r(o["matrix"], 5),
        "pos": r(pos), "nor": r(nor, 3), "uv": r(uv, 4), "idx": idx,
        "mat": m, "color": col, "opacity": o.get("opacity"), "transparent": o.get("transparent"),
        "rough": o.get("rough"), "metal": o.get("metal"), "emissive": o.get("emissive"),
        "map": tex(o["map"]), "alpha": tex(o["alphaMap"]), "rep": o["mapRepeat"], "side": o.get("side"),
        "inst": r(o.get("inst"), 4), "icol": r(o.get("instColor"), 3), "vcol": r(o.get("vcolor"), 3),
    }
    items.append(it)
json.dump({"items": items}, open(f"{out_dir}/dress{map_id}.json", "w"), separators=(",", ":"))
from collections import Counter
print(map_id, len(items), "items", Counter(i["role"] for i in items), "skipped", Counter(s[0] for s in skipped), len(tex_names), "textures")
