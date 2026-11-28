## The level, built exactly like the web's (scene/Arena.tsx, scene/Meadow.tsx): the same wall boxes
## (exported from the web's wallBoxes), the same painted textures (rendered from the web's own
## canvas code into assets/tex), the same heights, roofs and outlines. Mobile-friendly: shared
## materials per look, lamps that only light near you, light pools drawn instead of lit.
extends Node3D

@export var map_id := 0
var lamp_lights: Array[OmniLight3D] = []
const LIT_LAMPS := 4
const LAMP_ENERGY := 4.0
const LANTERN_ENERGY := 1.6
const CONTAINER_ROOF := Color("#3a3f4a")
const BUILDING_ROOF := Color("#2b2e35")
const OTHER_ROOF := Color("#4a4f5a")

var data: Dictionary = {}
## every wall with its box, for fading the ones between the camera and you (like the web)
var walls: Array = [] # [MeshInstance3D, AABB, kind]
var _mats := {}
var _box: ArrayMesh

func _ready() -> void:
	pass

## like the web: a few real lights follow the lamps nearest the camera (every light costs on every
## lit pixel), every lamp still glows
var lamp_pos: Array[Vector3] = []
var near_lamps: Array = []
var dress: Node3D
var cones: Array = []      # ShaderMaterial per lamp
var moths: MultiMesh
var flies: ShaderMaterial
var blades: ShaderMaterial
var t := 0.0
const FLICKER := [2, 7]

func light_near(p: Vector3) -> void:
	if lamp_lights.is_empty():
		return
	var order := range(lamp_pos.size())
	order.sort_custom(func(a, b): return Vector2(lamp_pos[a].x - p.x, lamp_pos[a].z - p.z).length_squared() < Vector2(lamp_pos[b].x - p.x, lamp_pos[b].z - p.z).length_squared())
	near_lamps = order.slice(0, lamp_lights.size())
	for k in lamp_lights.size():
		if k < near_lamps.size():
			var lp: Vector3 = lamp_pos[near_lamps[k]]
			lamp_lights[k].position = Vector3(lp.x, 3.0 if map_id == 0 else 1.35, lp.z)

## the web's lampLevel: two lamps stutter and drop out now and then
func lamp_level(i: int) -> float:
	if map_id != 0 or not (i in FLICKER):
		return 1.0
	var s := sin(t * 2.1 + i * 4.7) * sin(t * 0.73 + i)
	if s > 0.55:
		return 0.15 if sin(t * 60.0 + i) > 0.0 else 0.9
	if s > 0.45:
		return 0.05
	return 0.85 + sin(t * 31.0 + i) * 0.08

func _process(dt: float) -> void:
	t += dt
	if blades:
		blades.set_shader_parameter("t", t)
	if flies:
		flies.set_shader_parameter("t", t)
	for k in lamp_lights.size():
		if k < near_lamps.size():
			var li: int = near_lamps[k]
			if map_id == 0:
				lamp_lights[k].light_energy = LAMP_ENERGY * lamp_level(li)
			else:
				lamp_lights[k].light_energy = LANTERN_ENERGY * (0.92 + sin(t * 9.0 + li * 3) * 0.05 + sin(t * 23.0 + li) * 0.03)
	if map_id == 0:
		var head := Color("#ffd89a")
		for i in lamp_pos.size():
			var lv := lamp_level(i)
			if i < cones.size():
				(cones[i] as ShaderMaterial).set_shader_parameter("level", lv)
			if dress and i < dress.lampheads.size():
				(dress.lampheads[i] as StandardMaterial3D).albedo_color = Color("#222222").lerp(head, lv)
		if moths:
			for i in lamp_pos.size():
				var lv := lamp_level(i)
				for m in 3:
					var a := t * (1.6 + m * 0.7) + i * 2 + m * 2.1
					var r := 0.22 + 0.12 * sin(t * 3.1 + m) if lv > 0.3 else 0.0
					var p := lamp_pos[i] + Vector3(cos(a) * r, 3.05 + sin(a * 1.7) * 0.12 if lv > 0.3 else -10.0, sin(a * 1.3) * r)
					moths.set_instance_transform(i * 3 + m, Transform3D(Basis(), p))

func build() -> void:
	lamp_lights.clear()
	walls.clear()
	for c in get_children():
		c.queue_free()
	var f := FileAccess.open("res://assets/maps/map%d.json" % map_id, FileAccess.READ)
	data = JSON.parse_string(f.get_as_text())
	_box = _unit_box()
	if map_id == 0:
		_floor()
	var edges := PackedVector3Array()
	for b in data["boxes"]:
		_wall(b, edges)
	if map_id == 0:
		_outline(edges)
	_lamps()
	dress = Node3D.new()
	dress.set_script(load("res://scripts/map_dress.gd"))
	add_child(dress)
	dress.build(map_id)
	if map_id == 0:
		_cones()
		_moths()
	else:
		_grass()
		_fireflies()

# ---------------------------------------------------------------- floor

func _floor() -> void:
	var m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(48, 48)
	m.mesh = pm
	m.position = Vector3(24, 0, 24)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/tex/%s.png" % ("floor_meadow" if map_id == 1 else "floor_yard"))
	mat.roughness = 0.88
	mat.metallic = 0.05
	m.material_override = mat
	add_child(m)
	var under := MeshInstance3D.new()
	var big := PlaneMesh.new()
	big.size = Vector2(200, 200)
	under.mesh = big
	under.position = Vector3(24, -0.01, 24)
	var um := StandardMaterial3D.new()
	um.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	um.albedo_color = Color("#020203")
	under.material_override = um
	add_child(under)

# ---------------------------------------------------------------- walls

## a unit box with two surfaces, like the web: 0 = the four walls (each face UV 0..1), 1 = the roof
func _unit_box() -> ArrayMesh:
	var st := SurfaceTool.new()
	var am := ArrayMesh.new()
	var faces := [
		[Vector3(0.5, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)],
		[Vector3(-0.5, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 0, 0.5), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -0.5), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
	]
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for fc in faces:
		var c: Vector3 = fc[0]
		var u: Vector3 = fc[1]
		var v: Vector3 = fc[2]
		var n := c.normalized()
		var p := [c - u * 0.5, c + u * 0.5, c + u * 0.5 + v, c - u * 0.5 + v]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n)
			st.set_uv(uv[k])
			st.add_vertex(p[k])
	st.commit(am)
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := [Vector3(-0.5, 1, -0.5), Vector3(0.5, 1, -0.5), Vector3(0.5, 1, 0.5), Vector3(-0.5, 1, 0.5)]
	var tuv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_normal(Vector3.UP)
		st.set_uv(tuv[k])
		st.add_vertex(top[k])
	st.commit(am)
	return am

func _tex_for(b: Dictionary) -> String:
	var tone := int(b["tone"])
	match b["kind"]:
		"container": return "container%d" % tone
		"border": return "border"
		"building": return ("wood" if map_id == 1 else "building%d" % tone)
		"fence": return "fence"
		"crates": return "crate"
		"hedge", "tree": return "leaf"
		"rock": return "concrete%d" % tone
	return "concrete%d" % tone

func _wall(b: Dictionary, edges: PackedVector3Array) -> void:
	var kind: String = b["kind"]
	var x := float(b["x"])
	var y := float(b["y"])
	var w := float(b["w"])
	var h := float(b["h"])
	var height := float(b["height"])
	if map_id == 1:
		return # the web's Meadow (cover and farm) comes in with the dressing
	if kind == "water":
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _box
	mi.position = Vector3(x + w / 2.0, 0, y + h / 2.0)
	mi.scale = Vector3(w, height, h)
	var per := 1.0 if kind == "fence" else (0.8 if kind == "crates" else 2.0)
	var rep := Vector2(maxf(1.0, maxf(w, h) / per), 1.4 if kind == "fence" else 1.0)
	mi.set_surface_override_material(0, _side_mat(_tex_for(b), kind, rep))
	mi.set_surface_override_material(1, _roof_mat(kind, _tex_for(b), rep))
	add_child(mi)
	if kind != "border":
		walls.append([mi, AABB(Vector3(x + 0.05, 0, y + 0.05), Vector3(w - 0.1, height, h - 0.1)), kind])
	if kind != "fence":
		var yy := height + 0.002
		var c := [Vector3(x, yy, y), Vector3(x + w, yy, y), Vector3(x + w, yy, y + h), Vector3(x, yy, y + h)]
		for i in 4:
			edges.append(c[i])
			edges.append(c[(i + 1) % 4])

func _side_mat(tex: String, kind: String, rep: Vector2) -> StandardMaterial3D:
	var key := "%s|%s|%.2f|%.2f" % [tex, kind, rep.x, rep.y]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/tex/%s.png" % tex)
	m.uv1_scale = Vector3(rep.x, rep.y, 1)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.55 if kind == "container" else 0.85
	m.metallic = 0.45 if kind == "container" else (0.6 if kind == "fence" else 0.1)
	if kind == "fence":
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.3
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m

func _roof_mat(kind: String, tex: String, rep: Vector2) -> Material:
	var key := "roof|" + kind + ("|" + tex + str(rep) if kind == "crates" else "")
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	if kind == "fence":
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0, 0, 0, 0)
	elif kind == "crates":
		m.albedo_texture = load("res://assets/tex/crate.png")
		m.uv1_scale = Vector3(rep.x, rep.y, 1)
	else:
		m.albedo_color = CONTAINER_ROOF if kind == "container" else (BUILDING_ROOF if kind == "building" else OTHER_ROOF)
	m.roughness = 0.9
	_mats[key] = m
	return m

## the thin blue outline along every roof edge (the web's lineSegments)
func _outline(pts: PackedVector3Array) -> void:
	if pts.is_empty():
		return
	var am := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	am.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.192, 0.251, 0.42, 0.5)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ---------------------------------------------------------------- lamps

func _lamps() -> void:
	lamp_pos.clear()
	for l in data["lamps"]:
		lamp_pos.append(Vector3(float(l[0]) + 0.5, 0, float(l[1]) + 0.5))
	for k in LIT_LAMPS:
		var light := OmniLight3D.new()
		if map_id == 0:
			light.light_color = Color("#ffc777")
			light.light_energy = LAMP_ENERGY
			light.omni_range = 7.0
			light.omni_attenuation = 1.0
		else:
			light.light_color = Color("#ffb366")
			light.light_energy = LANTERN_ENERGY
			light.omni_range = 6.5
			light.omni_attenuation = 1.6
		light.shadow_enabled = false
		add_child(light)
		lamp_lights.append(light)
	light_near(Vector3(24, 0, 24))

## light through damp air under every lamp (web: lampCones)
func _cones() -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 1.25
	cm.height = 3.1
	cm.radial_segments = 18
	cm.cap_top = false
	cm.cap_bottom = false
	for i in lamp_pos.size():
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/lampcone.gdshader")
		mi.material_override = m
		mi.position = lamp_pos[i] + Vector3(0, 1.58, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		cones.append(m)

## moths looping round the bulbs (web: Lamps)
func _moths() -> void:
	moths = MultiMesh.new()
	moths.transform_format = MultiMesh.TRANSFORM_3D
	var q := SphereMesh.new()
	q.radius = 0.012
	q.height = 0.024
	q.radial_segments = 4
	q.rings = 2
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("#fff1cf")
	q.material = m
	moths.mesh = q
	moths.instance_count = lamp_pos.size() * 3
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = moths
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

## the same random sequence as the web (Math.imul LCG), so grass and flies land where they do there
static func lcg(seed: int) -> Callable:
	var st := [seed & 0xffffffff]
	return func() -> float:
		st[0] = (st[0] * 1664525 + 1013904223) & 0xffffffff
		return float(st[0]) / 4294967296.0

func _at(x: int, y: int) -> String:
	var rows: Array = data["rows"]
	if y < 0 or y >= rows.size() or x < 0 or x >= String(rows[y]).length():
		return "#"
	return String(rows[y])[x]

## fireflies over the fields (web: Fireflies, the phone count)
func _fireflies() -> void:
	var r := lcg(3)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	flies = ShaderMaterial.new()
	flies.shader = load("res://scripts/firefly.gdshader")
	q.material = flies
	mm.mesh = q
	var spots := []
	while spots.size() < 60:
		var x: float = 1 + r.call() * 46
		var z: float = 1 + r.call() * 46
		var ch := _at(int(x), int(z))
		if ch != "," and ch != "." and ch != "W":
			continue
		spots.append([Vector3(x, 0.3 + r.call() * 1.2, z), r.call()])
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, Transform3D(Basis(), spots[i][0]))
		mm.set_instance_color(i, Color(spots[i][1], 0, 0))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-5, -5, -5), Vector3(60, 20, 60))
	add_child(mmi)

## the moonlight and haze the web's Meadow sets; the Yard keeps the night scene's
func apply_env(env: Environment) -> void:
	env.fog_mode = Environment.FOG_MODE_DEPTH
	if map_id == 1:
		env.fog_light_color = Color("#0a101b")
		env.fog_depth_begin = 18.0
		env.fog_depth_end = 80.0
		env.ambient_light_color = Color("#2c3a52")
		env.ambient_light_energy = 0.2
		var moon := DirectionalLight3D.new()
		moon.light_color = Color("#a9bfe8")
		moon.light_energy = 0.32
		moon.shadow_enabled = false
		add_child(moon)
		moon.look_at_from_position(Vector3(-20, 30, -10), Vector3.ZERO)
	else:
		env.fog_light_color = Color("#020203")
		env.fog_depth_begin = 14.0
		env.fog_depth_end = 34.0
	env.fog_density = 1.0
	env.fog_sky_affect = 0.0

var _pool: ShaderMaterial
func _pool_material() -> ShaderMaterial:
	if _pool == null:
		_pool = ShaderMaterial.new()
		_pool.shader = load("res://scripts/pool.gdshader")
	return _pool

# ---------------------------------------------------------------- the Meadow

## hedges, trees and rocks, shaped like the web's Meadow (lumpy foliage, trunks, boulders)
func _meadow_cover(b: Dictionary) -> void:
	var x := float(b["x"])
	var y := float(b["y"])
	var w := float(b["w"])
	var h := float(b["h"])
	var height := float(b["height"])
	var kind: String = b["kind"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(x * 73 + y * 151)
	if kind == "hedge":
		for i in int(w):
			for j in int(h):
				var s := MeshInstance3D.new()
				var sp := SphereMesh.new()
				sp.radius = 0.62
				sp.height = 1.25
				sp.radial_segments = 10
				sp.rings = 6
				s.mesh = sp
				s.position = Vector3(x + i + 0.5, 0.62, y + j + 0.5)
				s.scale = Vector3(1, height / 1.25, 1) * rng.randf_range(0.92, 1.08)
				s.material_override = _leaf_mat(Color("#2f4a24"))
				add_child(s)
	elif kind == "tree":
		for i in int(w):
			for j in int(h):
				var cx := x + i + 0.5
				var cz := y + j + 0.5
				var trunk := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.12
				cm.bottom_radius = 0.18
				cm.height = 1.6
				trunk.mesh = cm
				var wm := StandardMaterial3D.new()
				wm.albedo_texture = load("res://assets/tex/wood.png")
				trunk.material_override = wm
				trunk.position = Vector3(cx, 0.8, cz)
				add_child(trunk)
				for k in 3:
					var c := MeshInstance3D.new()
					var sp := SphereMesh.new()
					sp.radius = 0.75 - k * 0.12
					sp.height = 1.4 - k * 0.2
					sp.radial_segments = 10
					sp.rings = 6
					c.mesh = sp
					c.position = Vector3(cx + rng.randf_range(-0.15, 0.15), 1.9 + k * 0.55, cz + rng.randf_range(-0.15, 0.15))
					c.material_override = _leaf_mat(Color("#28401f"))
					add_child(c)
	elif kind == "rock":
		for i in int(w):
			for j in int(h):
				var r := MeshInstance3D.new()
				var sp := SphereMesh.new()
				sp.radius = 0.6
				sp.height = 1.0
				sp.radial_segments = 8
				sp.rings = 5
				r.mesh = sp
				r.position = Vector3(x + i + 0.5, height * 0.4, y + j + 0.5)
				r.scale = Vector3(rng.randf_range(0.9, 1.15), height, rng.randf_range(0.9, 1.15))
				r.rotation.y = rng.randf() * TAU
				var rm := StandardMaterial3D.new()
				rm.albedo_texture = load("res://assets/tex/concrete%d.png" % int(b["tone"]))
				rm.albedo_color = Color("#8a8f86")
				rm.roughness = 0.95
				r.material_override = rm
				add_child(r)

func _leaf_mat(tint: Color) -> StandardMaterial3D:
	var key := "leaf|" + tint.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/tex/leaf.png")
	m.albedo_color = tint.lightened(0.6)
	m.uv1_scale = Vector3(2, 2, 1)
	m.roughness = 0.95
	_mats[key] = m
	return m

func _meadow_extras() -> void:
	# the creek: water tiles as a dark, glossy surface
	var rows: Array = data["rows"]
	var water := PackedVector3Array()
	for yy in rows.size():
		var row: String = rows[yy]
		for xx in row.length():
			if row[xx] == "W":
				water.append(Vector3(xx + 0.5, 0.03, yy + 0.5))
	if not water.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var pm := PlaneMesh.new()
		pm.size = Vector2(1.02, 1.02)
		mm.mesh = pm
		mm.instance_count = water.size()
		for i in water.size():
			mm.set_instance_transform(i, Transform3D(Basis(), water[i]))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var wm := StandardMaterial3D.new()
		wm.albedo_color = Color("#0f1d22")
		wm.metallic = 0.7
		wm.roughness = 0.12
		mi.material_override = wm
		add_child(mi)
	_grass()

## the Meadow's grass (open ground only)
## the web's grass: real blades (5 segments, bending at the tip), the phone density, the same
## placement sequence, wind in the shader
func _grass() -> void:
	var pos := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in 6:
		var v := i / 5.0
		var w := 0.035 * (1.0 - v * 0.92)
		var bend := v * v * 0.18
		pos.append(Vector3(-w, v, bend))
		pos.append(Vector3(w, v, bend))
	for i in 5:
		var a := i * 2
		idx.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])
	var nor := PackedVector3Array()
	for i in pos.size():
		nor.append(Vector3(0, 0.3, -1).normalized())
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nor
	arr[Mesh.ARRAY_INDEX] = idx
	var blade := ArrayMesh.new()
	blade.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	blades = ShaderMaterial.new()
	blades.shader = load("res://scripts/blade.gdshader")
	blade.surface_set_material(0, blades)
	# the web's full (desktop) density, cut into 6x6-tile patches; only patches near the camera
	# draw, so a phone pays for the grass it can see. LOW quality uses the web's phone density.
	# low = the web's phone density, medium = about half the desktop's, high = the desktop's
	var per: Dictionary = [{".": 9, ",": 16, "S": 6, "L": 4, "l": 4}, {".": 16, ",": 28, "S": 10, "L": 7, "l": 7}, {".": 34, ",": 60, "S": 22, "L": 14, "l": 14}][clampi(Settings.quality, 0, 2)]
	var reach: float = [16.0, 20.0, 34.0][clampi(Settings.quality, 0, 2)]
	var spots := []
	for y in range(1, 47):
		for x in range(1, 47):
			var ch := _at(x, y)
			if per.has(ch):
				for k in per[ch]:
					spots.append([x, y, ch == ","])
	var r := lcg(42)
	var greens := [Color("#4f6b2a"), Color("#5c7a31"), Color("#456326"), Color("#6a7f35"), Color("#7d8a3c"), Color("#3d5a22")]
	var patches := {}
	for sp in spots:
		var p := Vector3(sp[0] + r.call(), 0, sp[1] + r.call())
		var ex: float = (r.call() - 0.5) * 0.35
		var ey: float = r.call() * TAU
		var ez: float = (r.call() - 0.5) * 0.35
		var tall: bool = sp[2]
		var h: float = 0.55 + r.call() * 0.45 if tall else 0.18 + r.call() * 0.22
		var w: float = 1.2 + r.call() * 0.5 if tall else 0.9 + r.call() * 0.5
		var bs := Basis.from_euler(Vector3(ex, -ey, ez)).scaled(Vector3(w, h, w))
		var col: Color = greens[int(r.call() * greens.size())]
		if tall:
			col = col.lerp(Color("#8a8a44"), r.call() * 0.35)
		var k: float = 0.8 + r.call() * 0.35
		var lin := col.srgb_to_linear()
		var key := Vector2i(int(sp[0]) / 6, int(sp[1]) / 6)
		if not patches.has(key):
			patches[key] = []
		patches[key].append([Transform3D(bs, p - Vector3(key.x * 6 + 3, 0, key.y * 6 + 3)), Color(lin.r * k, lin.g * k, lin.b * k)])
	for key in patches:
		var list: Array = patches[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = blade
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_color(i, list[i][1])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.position = Vector3(key.x * 6 + 3, 0, key.y * 6 + 3)
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = reach
		mmi.visibility_range_end_margin = 4.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mmi)
	print("GRASS blades ", spots.size())

## the web's occlusion: walls crossing the line from the camera to you fade to 18%
func fade_between(cam: Vector3, target: Vector3, dt: float) -> void:
	var k := 1.0 - pow(0.0001, dt)
	for w in walls:
		var mi: MeshInstance3D = w[0]
		var blocked: bool = (w[1] as AABB).intersects_segment(cam, target) != null
		var want := 0.82 if blocked else 0.0
		if absf(mi.transparency - want) > 0.01:
			mi.transparency += (want - mi.transparency) * k
		elif mi.transparency != want:
			mi.transparency = want
