## Native twin of the web's mapqa page: a map from a camera, as in a match or lit.
##   godot --path . res://tools/map_qa.tscn -- --map=0 --c=24,40,58 --t=24,0,24 [--lit] --out=name
extends Node3D
func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--") and "=" in s:
			a[s.substr(2, s.find("=") - 2)] = s.substr(s.find("=") + 1)
		elif s.begins_with("--"):
			a[s.substr(2)] = "1"
	var v := func(k: String, d: Vector3) -> Vector3:
		if not a.has(k): return d
		var p: PackedStringArray = String(a[k]).split(",")
		return Vector3(float(p[0]), float(p[1]), float(p[2]))
	var lit := a.has("lit")
	var env := WorldEnvironment.new()
	var e: Environment = (load("res://scenes/night.tscn") as PackedScene).instantiate().get_node("WorldEnvironment").environment.duplicate()
	if lit:
		e.fog_enabled = false
		e.ambient_light_energy = 2.5
	env.environment = e
	add_child(env)
	var y := Node3D.new()
	y.set_script(load("res://scripts/yard.gd"))
	y.map_id = int(a.get("map", "0"))
	add_child(y)
	y.build()
	y.apply_env(e)
	if lit:
		e.fog_enabled = false
	var cam := Camera3D.new()
	cam.fov = 60 * 0.75 # three.js fov is vertical; match at 16:9
	cam.fov = 60
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.far = 300
	add_child(cam)
	var c: Vector3 = v.call("c", Vector3(20, 2, 20))
	var t: Vector3 = v.call("t", Vector3(22, 1, 22))
	if a.has("p"):
		# as the match camera sees it (night.gd chase camera), with the night's flashlight and fill
		var pp: PackedStringArray = String(a["p"]).split(",")
		var px := float(pp[0])
		var pz := float(pp[1])
		var yaw := float(a.get("yaw", "0"))
		var pitch := float(a.get("pitch", "0.14"))
		var fx := cos(yaw)
		var fz := sin(yaw)
		var tgt := Vector3(px - fz * 0.42, 1.39, pz + fx * 0.42)
		var dir := Vector3(fx * cos(pitch), -sin(pitch), fz * cos(pitch))
		c = tgt - dir * 3.1
		t = tgt + dir * 12.0
		var night: Node = (load("res://scenes/night.tscn") as PackedScene).instantiate()
		var fl: SpotLight3D = night.get_node("Me/Flashlight").duplicate()
		var fill: OmniLight3D = night.get_node("Me/Fill").duplicate()
		var me := Node3D.new()
		me.position = Vector3(px, 0, pz)
		me.rotation.y = -yaw - PI / 2
		add_child(me)
		me.add_child(fl)
		me.add_child(fill)
		var body := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.25
		cap.height = 1.6
		body.mesh = cap
		body.position = Vector3(0, 0.9, 0)
		me.add_child(body)
		a["notorch"] = "1"
	cam.position = c
	cam.look_at(t)
	var torch := SpotLight3D.new()
	torch.visible = not a.has("notorch")
	torch.position = c
	torch.light_color = Color("#fff1d0")
	torch.light_energy = 6.0
	torch.spot_angle = 34
	torch.spot_range = 18
	add_child(torch)
	torch.look_at(t)
	y.light_near(c)
	await get_tree().create_timer(2.0).timeout
	get_viewport().get_texture().get_image().save_png("user://mapqa_%s.png" % a.get("out", "x"))
	get_tree().quit()
