## The map's props, exactly as the web builds them: loaded from assets/maps/dress<N>.json, which is
## exported from the web scene itself (tools/dress_convert.py). Lamp posts and heads, towers,
## beacons, cables, razor wire, puddles, wall art (Yard); hedges, trees, rocks, the creek, planks,
## lanterns and their glow (Meadow). Things with a role get animated here (lamp flicker, beacons).
extends Node3D

var lampheads: Array = []   # [MeshInstance3D material, lamp index]
var beacons: Array = []     # StandardMaterial3D
var lanterns: Array = []
var water: ShaderMaterial
var t := 0.0

func build(map_id: int) -> void:
	var f := FileAccess.open("res://assets/maps/dress%d.json" % map_id, FileAccess.READ)
	if f == null:
		return
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	for it in d["items"]:
		_item(it)

static func _xf(m: Array) -> Transform3D:
	# three.js matrixWorld is column-major: columns are the basis vectors, then the origin
	return Transform3D(Basis(Vector3(m[0], m[1], m[2]), Vector3(m[4], m[5], m[6]), Vector3(m[8], m[9], m[10])), Vector3(m[12], m[13], m[14]))

func _mesh(it: Dictionary, prim: int) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	var p: Array = it["pos"]
	var verts := PackedVector3Array()
	verts.resize(p.size() / 3)
	for i in verts.size():
		verts[i] = Vector3(p[i * 3], p[i * 3 + 1], p[i * 3 + 2])
	arr[Mesh.ARRAY_VERTEX] = verts
	if it["nor"] and prim != Mesh.PRIMITIVE_LINES:
		var n: Array = it["nor"]
		var nn := PackedVector3Array()
		nn.resize(verts.size())
		for i in nn.size():
			nn[i] = Vector3(n[i * 3], n[i * 3 + 1], n[i * 3 + 2])
		arr[Mesh.ARRAY_NORMAL] = nn
	if it["uv"]:
		var u: Array = it["uv"]
		var uu := PackedVector2Array()
		uu.resize(verts.size())
		for i in uu.size():
			uu[i] = Vector2(u[i * 2], 1.0 - u[i * 2 + 1]) # three.js v runs up
		arr[Mesh.ARRAY_TEX_UV] = uu
	if it["vcol"]:
		var c: Array = it["vcol"]
		var cc := PackedColorArray()
		cc.resize(verts.size())
		for i in cc.size():
			cc[i] = Color(c[i * 3], c[i * 3 + 1], c[i * 3 + 2])
		arr[Mesh.ARRAY_COLOR] = cc
	if it["idx"]:
		# three.js winds front faces counter-clockwise, Godot clockwise: flip each triangle
		var ix: Array = it["idx"]
		var ii := PackedInt32Array()
		ii.resize(ix.size())
		if prim == Mesh.PRIMITIVE_TRIANGLES:
			for k in range(0, ix.size(), 3):
				ii[k] = ix[k]
				ii[k + 1] = ix[k + 2]
				ii[k + 2] = ix[k + 1]
		else:
			for k in ix.size():
				ii[k] = ix[k]
		arr[Mesh.ARRAY_INDEX] = ii
	elif prim == Mesh.PRIMITIVE_TRIANGLES:
		var ii2 := PackedInt32Array()
		for k in range(0, verts.size(), 3):
			ii2.append_array([k, k + 2, k + 1])
		arr[Mesh.ARRAY_INDEX] = ii2
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(prim, arr)
	return am

func _material(it: Dictionary) -> Material:
	var role = it["role"]
	if role == "water":
		water = ShaderMaterial.new()
		water.shader = load("res://scripts/creek.gdshader")
		return water
	var m := StandardMaterial3D.new()
	var col := Color(it["color"]) if it["color"] else Color.WHITE
	m.albedo_color = col
	if it["mat"] == "MeshBasicMaterial" or it["mat"] == "LineBasicMaterial" or it["mat"] == "PointsMaterial":
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		m.roughness = float(it["rough"]) if it["rough"] != null else 0.8
		m.metallic = float(it["metal"]) if it["metal"] != null else 0.0
	if it["map"]:
		m.albedo_texture = load("res://assets/maps/tex/" + it["map"])
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if it["rep"]:
			m.uv1_scale = Vector3(it["rep"][0], it["rep"][1], 1)
	var op := float(it["opacity"]) if it["opacity"] != null else 1.0
	if it["alpha"]:
		# an alpha map (puddles): white = there; Godot reads it as the detail mask
		m.albedo_texture = load("res://assets/maps/tex/" + it["alpha"])
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(col, op)
		m.set_meta("alpha_from_red", true)
	elif it["transparent"]:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(col, op)
	if it["emissive"] and it["emissive"] != "#000000":
		m.emission_enabled = true
		m.emission = Color(it["emissive"])
		m.emission_energy_multiplier = 2.4
	if role == "glow":
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(0.45, 0.45, 0.45)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.no_depth_test = false
	if it["side"] == 2 or it["kind"] == "lines":
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _item(it: Dictionary) -> void:
	if it["pos"] == null:
		return
	var prim := Mesh.PRIMITIVE_LINES if it["kind"] == "lines" else Mesh.PRIMITIVE_TRIANGLES
	var mesh := _mesh(it, prim)
	var mat := _material(it)
	if it["alpha"]:
		mat = _alpha_mat(it)
	if it["kind"] == "instanced" and it["inst"]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = it["icol"] != null
		mm.mesh = mesh
		var a: Array = it["inst"]
		mm.instance_count = a.size() / 16
		for i in mm.instance_count:
			mm.set_instance_transform(i, _xf(a.slice(i * 16, i * 16 + 16)))
			if it["icol"]:
				mm.set_instance_color(i, Color(it["icol"][i * 3], it["icol"][i * 3 + 1], it["icol"][i * 3 + 2]))
		if it["icol"] and mat is StandardMaterial3D:
			(mat as StandardMaterial3D).vertex_color_use_as_albedo = true
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.transform = _xf(it["m"])
		add_child(mmi)
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = _xf(it["m"])
	if it["kind"] == "lines" or it["role"] == "glow" or it["alpha"]:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	match it["role"]:
		"lamphead": lampheads.append(mat)
		"beacon": beacons.append(mat)
		"lantern": lanterns.append(mat)

## puddles: colour and sheen from the material, shape from the alpha map's red channel
func _alpha_mat(it: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/puddle.gdshader")
	m.set_shader_parameter("mask", load("res://assets/maps/tex/" + it["alpha"]))
	m.set_shader_parameter("tint", Color(it["color"]))
	m.set_shader_parameter("opacity", float(it["opacity"]))
	return m

func _process(dt: float) -> void:
	t += dt
	# beacons: a slow red pulse on the containers (web: Beacons)
	for i in beacons.size():
		var b: StandardMaterial3D = beacons[i]
		b.albedo_color.a = 0.25 + 0.75 * maxf(0.0, sin(t * 2.2 + i * 1.7))
	if water:
		water.set_shader_parameter("t", t)
