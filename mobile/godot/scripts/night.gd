## A practice night: you against bots, run on the phone by the program's own rules (LocalNight,
## Rust). Rendering only ever uses your View, so the fog of war is the chain's. 20 ticks a second,
## drawn smoothly between ticks.
extends Node3D

const TICK := 0.05
const OPERATORS := ["heraklios", "arissa", "ganfaul", "maria", "medea", "vampire"]
const SEAT_COLORS := [Color("#ffd166"), Color("#ff5d73"), Color("#4dff9a"), Color("#38e1ff"), Color("#c77dff"), Color("#ff9f43"), Color("#f8f8f8"), Color("#7aa2ff")]

var night := LocalNight.new()
var acc := 0.0
var prev: Dictionary = {}
var cur: Dictionary = {}
var over := false
var online := false
var room: Dictionary = {}
var my_seat := 0
var seq := 0
var sent := [999, 999, -1, -1]
var sent_at := 0.0
var status_since := 0.0
var last_status := -1
var duty_at := 0.0
var last_room_tick := -1
var room_tick_at := 0.0
var tick_sent_at := 0.0

## camera yaw (radians, map plane) and pitch: the right thumb (or mouse) turns them
var cam_yaw := 0.0
var cam_pitch := 0.14
var cam_dist := -1.0
var input_dx := 0.0
var input_dy := 0.0
var buttons := 0
var emote_at := 0.0      # when you asked for your signature emote (web: EMOTE_MS 4.5 s)
var seen_emote := {}
var emote_pick := 0
var ads_k := 0.0
var base_fov := 58.0
var wheel_open := false     # seat -> the emote others were last seen doing

@onready var yard: Node3D = $Yard
@onready var cam: Camera3D = $Camera3D
@onready var me: Node3D = $Me
@onready var hud = $Hud
@onready var touch = $Hud/Touch

var others := {}      # seat -> soldier
var me_body: Node3D
var minimap: Control
var loot_nodes := {}  # id -> Node3D
var tracers: MultiMeshInstance3D
var zone_ring: MeshInstance3D

func _ready() -> void:
	call_deferred("_touch_through", hud)
	if "--shot" in OS.get_cmdline_user_args() or "--online-test" in OS.get_cmdline_user_args():
		_shots()
	if "--e2e" in OS.get_cmdline_user_args():
		_e2e()
	if "--results-shot" in OS.get_cmdline_user_args():
		_results_shot()
	if "--lit" in OS.get_cmdline_user_args():
		$WorldEnvironment.environment.ambient_light_energy = 4.0
		$WorldEnvironment.environment.fog_enabled = false
	online = not Game.practice and Game.room_id >= 0
	var map_id: int = Game.map_choice
	if "--meadow" in OS.get_cmdline_user_args():
		map_id = 1
	if online:
		var r: Array = await Net.req("rooms", [Game.room_id])
		if r[0] and r[1].size() > 0:
			room = r[1][0]
			map_id = (int(room["cfg"]) >> 18) & 1
			my_seat = Rooms.my_seat(room)
		Net.room_changed.connect(_on_room)
		Net.view_changed.connect(_on_view)
		Net.watch_room_for(Game.room_id)
		Net.core.watch_view(Game.room_id, maxi(my_seat, 0))
		while cur.is_empty():
			await get_tree().process_frame
	else:
		night.start(randi(), 6, Game.bots, map_id)
		night.step()
		cur = night.view()
		prev = cur
	yard.map_id = map_id
	yard.build()
	yard.apply_env($WorldEnvironment.environment)
	me_body = _soldier(maxi(my_seat, 0))
	me.add_child(me_body)
	# a faint fill from over your shoulder, so your own operator isn't a black cut-out against
	# their own flashlight (nobody else sees it: it only lights you)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0.6, 2.0, 1.6)
	fill.light_color = Color("#9fb0d8")
	fill.light_energy = 0.9
	fill.omni_range = 3.2
	fill.omni_attenuation = 1.6
	fill.shadow_enabled = false
	me.add_child(fill)
	ring_for(me, maxi(my_seat, 0))
	_make_beam()
	var p: Vector2 = cur["me"]["pos"]
	cam_yaw = atan2(24.0 - p.y, 24.0 - p.x)
	_make_tracers()
	_make_zone()
	Sfx.ambience(true)
	# graphics quality (Settings): render scale everywhere; shadows and glow only on HIGH on phones
	get_viewport().scaling_3d_scale = Settings.render_scale()
	var env: Environment = $WorldEnvironment.environment
	if OS.has_feature("mobile") and Settings.quality < 2:
		$Me/Flashlight.shadow_enabled = false
	# the web's look: bloom on lamps, flashes and the torch, and a little contrast and colour
	# (only LOW skips the bloom; without it the night looks flat and grey on phones)
	env.glow_enabled = Settings.quality >= 1 or not OS.has_feature("mobile")
	env.glow_intensity = 0.9
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.9
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.22
	env.adjustment_brightness = 1.06
	if Settings.show_fps:
		fps_l = UI.label("", 11, Color("#4dff9a"), UI.mono)
		fps_l.position = Vector2(14, 120)
		hud.add_child(fps_l)
	tree_exiting.connect(func(): Sfx.ambience(false))

const Soldier := preload("res://scripts/soldier.gd")

## a soldier dressed in that seat's look: yours from this phone, others' from their seat bytes
func _soldier(seat: int) -> Node3D:
	var n := Node3D.new()
	n.set_script(Soldier)
	var mine := seat == maxi(my_seat, 0)
	if mine:
		n.setup(Game.operator, Game.outfit)
		n.set_look(Game.finish, Game.skins)
	else:
		var b := PackedByteArray()
		if not room.is_empty() and seat < room.get("seats", []).size():
			b = room["seats"][seat].get("look", PackedByteArray())
		var lk: Dictionary = Game.decode_look(b, seat)
		n.setup(int(lk["op"]), int(lk["outfit"]))
		n.set_look(int(lk["finish"]), [lk["pistol"], lk["long"], lk["long"], lk["long"], lk["long"], lk["long"], lk["long"], lk["long"]])
	return n

func _make_tracers() -> void:
	tracers = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var box := BoxMesh.new()
	box.size = Vector3(0.6, 0.04, 0.04)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#ffe2a0")
	box.material = mat
	mm.mesh = box
	mm.instance_count = 16
	mm.visible_instance_count = 0
	tracers.multimesh = mm
	add_child(tracers)

func _make_zone() -> void:
	zone_ring = MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.98
	t.outer_radius = 1.0
	t.rings = 96
	zone_ring.mesh = t
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.85, 0.25, 0.3, 0.9)
	zone_ring.material_override = mat
	add_child(zone_ring)

func _physics_process(dt: float) -> void:
	if cur.is_empty():
		return
	_read_input()
	if online:
		acc += dt
		_online_tick()
		return
	acc += dt
	while acc >= TICK and not over:
		acc -= TICK
		night.set_input(roundi(input_dx * 127), roundi(input_dy * 127), _aim(), buttons)
		over = night.step()
		prev = cur
		cur = night.view()
		_events()
		touch.after_tick()
		if over:
			hud.show_results(night.results())

func _aim() -> int:
	var a := fposmod(cam_yaw, TAU) / TAU * 65536.0
	return int(a) & 0xffff

func _read_input() -> void:
	var stick: Vector2 = touch.stick
	# phones: only the on-screen stick moves you (a phone can expose a virtual gamepad, e.g. a game
	# mode, whose resting axes would otherwise walk you around on their own)
	var mobile := OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	var kb := Vector2.ZERO if mobile else Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	if Input.is_key_pressed(KEY_W): kb.y -= 1
	if Input.is_key_pressed(KEY_S): kb.y += 1
	if Input.is_key_pressed(KEY_A): kb.x -= 1
	if Input.is_key_pressed(KEY_D): kb.x += 1
	if mobile: kb = Vector2.ZERO
	var s := stick if stick.length() > 0.14 else kb.limit_length(1.0)
	# camera-relative like the web: up on the stick walks where you look
	var fx := cos(cam_yaw)
	var fy := sin(cam_yaw)
	input_dx = fx * -s.y - fy * s.x
	input_dy = fy * -s.y + fx * s.x
	buttons = touch.buttons()
	if has_meta("autoplay"):
		var tk := float(cur.get("tick", 0))
		s = Vector2(sin(tk * 0.05), -0.8)
		cam_yaw += 0.01
		input_dx = cos(cam_yaw) * -s.y - sin(cam_yaw) * s.x
		input_dy = sin(cam_yaw) * -s.y + cos(cam_yaw) * s.x
		buttons |= 1 if int(tk) % 40 < 10 else 0
	if not OS.has_feature("mobile") and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: buttons |= 1
	if Input.is_key_pressed(KEY_R): buttons |= 2
	if Input.is_key_pressed(KEY_SHIFT) or touch.sprinting(): buttons |= 4
	if Input.is_key_pressed(KEY_SPACE): buttons |= 64
	if Input.is_key_pressed(KEY_X): buttons |= 16
	# your signature emote: everyone who can see you sees it (bits 8-11, like the web), until you
	# move, fire or throw
	var tnow := Time.get_ticks_msec() / 1000.0
	if touch.emote_req or (Input.is_key_pressed(KEY_B) and not wheel_open):
		touch.emote_req = false
		if not wheel_open and me_body:
			wheel_open = true
			touch.release_all()
			var w := EmoteWheel.open(hud, Game.operator, func(i):
				emote_pick = i
				emote_at = Time.get_ticks_msec() / 1000.0
				me_body.emote(i))
			w.tree_exited.connect(func(): wheel_open = false)
	var moving := absf(input_dx) > 0.1 or absf(input_dy) > 0.1
	if emote_at > 0.0 and (moving or buttons & 1 or buttons & 8 or tnow - emote_at > 4.5):
		emote_at = 0.0
	if emote_at > 0.0:
		buttons |= (emote_pick + 1) << 8

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look(e.relative)
	if e is InputEventMouseButton and e.pressed and not DisplayServer.is_touchscreen_available() and not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if e is InputEventKey and e.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## the HUD is drawn above the touch controls: every HUD control except real buttons must let
## touches fall through, or a panel over FIRE (or the minimap over SWAP) eats the tap
func _touch_through(n: Node) -> void:
	for c in n.get_children():
		if c == touch:
			continue
		if c is Control and not (c is BaseButton):
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_touch_through(c)

func look(rel: Vector2) -> void:
	# steadier aim while scoped, like the web
	var k := 0.0042 * float(Settings.sens) / 36.0 * (1.0 - ads_k * (0.6 if int(cur.get("me", {}).get("weapon", 0)) == 4 else 0.3))
	cam_yaw += rel.x * k
	cam_pitch = clampf(cam_pitch + rel.y * k * 0.7 * (-1.0 if Settings.invert_y else 1.0), 0.02, 1.15)

func _process(_dt: float) -> void:
	_perf(_dt)
	if cur.is_empty() or me_body == null:
		return
	var t := clampf(acc / TICK, 0.0, 1.0)
	# me
	var a: Vector2 = prev["me"]["pos"]
	var b: Vector2 = cur["me"]["pos"]
	var p := a.lerp(b, t)
	me.position = Vector3(p.x, 0, p.y)
	# a node looks down -Z: map angle a faces (cos a, sin a) when rotation.y = -a - PI/2
	me.rotation.y = -cam_yaw - PI / 2.0
	var mine: Dictionary = cur["me"]
	me_body.set_gun(int(mine["weapon"]))
	var stance := 2 if buttons & 128 else (1 if buttons & 32 else 0)
	me_body.animate(_dt, stance, int(mine["reload"]) > 0, bool(mine["alive"]))
	$Me/Flashlight.visible = bool(mine["alive"])
	beam.visible = bool(mine["alive"])
	# chase camera
	# the web's PUBG-style chase camera (GameScene.tsx): orbit a point just above and right of your
	# shoulder, chaseDist 5 × 0.62 back, pulled in before a wall, the crosshair dead centre
	var fx := cos(cam_yaw)
	var fz := sin(cam_yaw)
	# aim down sights (SCOPE): the web's adsK: closer, further over the shoulder, zoomed in
	var my_weapon := int(cur.get("me", {}).get("weapon", 0))
	var sniper := my_weapon == 4
	ads_k += ((1.0 if touch.scope_on() or Input.is_key_pressed(KEY_Z) else 0.0) - ads_k) * (1.0 - pow(0.00005, _dt))
	cam.fov = base_fov * (1.0 - ads_k * (0.55 if sniper else 0.2))
	var shoulder := 0.42 + 0.3 * ads_k
	var tgt := Vector3(me.position.x - fz * shoulder, 1.15 + 4.0 * 0.06, me.position.z + fx * shoulder)
	var dir := Vector3(fx * cos(cam_pitch), -sin(cam_pitch), fz * cos(cam_pitch))
	var d := 5.0 * 0.62 + ((1.8 if sniper else 2.3) - 5.0 * 0.62) * ads_k
	var steps := int(ceil(d / 0.12))
	for i in range(1, steps + 1):
		var tt := float(i) / steps * d
		var sp := tgt - dir * tt
		if sp.y < 2.0 and BlackoutMap.is_wall(yard.map_id, int(floor(sp.x)), int(floor(sp.z))):
			d = maxf(0.3, tt - 0.25)
			break
	if cam_dist < 0.0 or d < cam_dist:
		cam_dist = d
	else:
		cam_dist += (d - cam_dist) * (1.0 - pow(0.002, _dt))
	var squeeze := maxf(0.0, 1.0 - cam_dist / 3.1)
	var cp := tgt - dir * cam_dist
	cam.position = Vector3(cp.x, maxf(0.45, cp.y) + squeeze * 0.55, cp.z)
	cam.look_at(tgt + dir * 12.0)
	yard.fade_between(cam.position, me.position + Vector3(0, 1.0, 0), _dt)
	if has_meta("overview"):
		cam.position = Vector3(24, 46, 40)
		cam.look_at(Vector3(24, 0, 22))
	_draw_others(t)
	_draw_bullets()
	_draw_loot()
	var z: Vector3 = cur["zone"]
	zone_ring.position = Vector3(z.x, 0.05, z.y)
	zone_ring.scale = Vector3(z.z, 1, z.z)
	hud.update(cur)
	yard.light_near(me.position)
	if minimap == null:
		minimap = Control.new()
		minimap.set_script(load("res://scripts/minimap.gd"))
		hud.add_child(minimap)
		_touch_through(hud)
	minimap.show_view(cur, yard.map_id, cam_yaw)

func _draw_others(t: float) -> void:
	var seen := {}
	var before := {}
	for e in prev.get("players", []):
		before[e["seat"]] = e["pos"]
	for e in cur["players"]:
		var s: int = e["seat"]
		seen[s] = true
		if not others.has(s):
			others[s] = _soldier(s)
			add_child(others[s])
			ring_for(others[s], s)
		var n: Node3D = others[s]
		var q: Vector2 = e["pos"]
		if before.has(s):
			q = (before[s] as Vector2).lerp(q, t)
		n.position = Vector3(q.x, 0, q.y)
		n.rotation.y = -(float(e["aim"]) / 65536.0 * TAU) - PI / 2.0
		n.visible = true
		n.set_gun(int(e["weapon"]))
		n.animate(get_process_delta_time(), 2 if int(e["flags"]) & 65536 else 0, false, int(e["hp"]) > 0)
		var em := (int(e["flags"]) >> 12) & 0xf
		if em != int(seen_emote.get(s, 0)):
			seen_emote[s] = em
			if em > 0:
				n.emote(em - 1)
	for s in others:
		if not seen.has(s):
			others[s].visible = false

func _draw_bullets() -> void:
	var bs: Array = cur["bullets"]
	var mm := tracers.multimesh
	var n := 0
	for v in bs:
		if n >= mm.instance_count: break
		var vel := Vector2(v.z, v.w)
		if vel.length() > 1000.0 or vel.length() < 0.01: continue # gadgets in flight are tagged, skip
		var ang := atan2(vel.y, vel.x)
		mm.set_instance_transform(n, Transform3D(Basis(Vector3.UP, -ang), Vector3(v.x, 1.2, v.y)))
		n += 1
	mm.visible_instance_count = n

## loot: a gun floats and turns over a glowing ring; everything else is a colour-coded crate
const LOOT_GUN := {3: "smg", 4: "shotgun", 6: "rifle", 7: "sniper", 15: "sniper", 16: "lmg", 17: "crossbow"}
const LOOT_TINT := {1: Color("#ff5d73"), 2: Color("#7fb2ff"), 5: Color("#ff9a3d"), 8: Color("#ffd166"), 18: Color("#7ac36a")}
var loot_ring_mat: StandardMaterial3D
func _loot_node(kind: int) -> Node3D:
	var root := Node3D.new()
	var tint: Color = LOOT_TINT.get(kind, Color("#c77dff")) # gadgets: violet
	if loot_ring_mat == null:
		loot_ring_mat = StandardMaterial3D.new()
		loot_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		loot_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		loot_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var ring := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.3
	rm.outer_radius = 0.36
	ring.mesh = rm
	var rmat: StandardMaterial3D = loot_ring_mat.duplicate()
	rmat.albedo_color = Color(tint if not LOOT_GUN.has(kind) else Color("#ffd166"), 0.7)
	ring.material_override = rmat
	ring.position.y = 0.03
	root.add_child(ring)
	if LOOT_GUN.has(kind):
		var g: Node3D = load("res://assets/models/guns/%s.glb" % LOOT_GUN[kind]).instantiate()
		var holder := Node3D.new()
		holder.name = "Spin"
		holder.add_child(g)
		var bb: AABB = Soldier._bounds(g, Transform3D.IDENTITY)
		var k := 0.62 / maxf(0.01, bb.size[bb.get_longest_axis_index()])
		g.scale = Vector3.ONE * k
		g.position = -bb.get_center() * k
		holder.position.y = 0.45
		root.add_child(holder)
	else:
		var box := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(0.46, 0.32, 0.32)
		box.mesh = m
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("#2d3326")
		mat.roughness = 0.6
		box.material_override = mat
		box.position.y = 0.16
		root.add_child(box)
		var band := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.48, 0.07, 0.34)
		band.mesh = bm
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = tint
		bmat.emission_enabled = true
		bmat.emission = tint
		bmat.emission_energy_multiplier = 1.6
		band.material_override = bmat
		band.position.y = 0.2
		root.add_child(band)
	return root

func _draw_loot() -> void:
	var seen := {}
	var spin := Time.get_ticks_msec() / 1000.0
	for l in cur["loot"]:
		var id: int = l["id"]
		seen[id] = true
		if not loot_nodes.has(id):
			var n := _loot_node(int(l.get("kind", 0)))
			add_child(n)
			loot_nodes[id] = n
		var p: Vector2 = l["pos"]
		var node: Node3D = loot_nodes[id]
		node.position = Vector3(p.x, 0.0, p.y)
		node.visible = true
		var sp := node.get_node_or_null("Spin")
		if sp:
			sp.rotation.y = spin * 1.6 + id
			sp.position.y = 0.45 + sin(spin * 2.4 + id) * 0.05
	for id in loot_nodes:
		if not seen.has(id):
			loot_nodes[id].visible = false

## --autoplay (testing on the Mac): walk in circles and shoot; --shot saves a screenshot
func _enter_tree() -> void:
	var args := OS.get_cmdline_user_args() + OS.get_cmdline_args()
	if "--autoplay" in args or "--online-test" in args or "--practice-test" in args:
		set_meta("autoplay", true)
	if "--overview" in OS.get_cmdline_user_args():
		set_meta("overview", true)
		$WorldEnvironment.environment.fog_enabled = false

func _e2e() -> void:
	await get_tree().create_timer(18.0).timeout
	get_viewport().get_texture().get_image().save_png("user://e2e_night.png")
	print("E2E night tick ", cur.get("tick"), " status ", room.get("status"), " seat ", my_seat)
	Net.fire([["end_now", Game.room_id]])
	for i in 40:
		await get_tree().create_timer(1.0).timeout
		if hud.get_child_count() > 0 and int(room.get("status", 0)) >= 4:
			break
	await get_tree().create_timer(4.0).timeout
	get_viewport().get_texture().get_image().save_png("user://e2e_results.png")
	print("E2E results status ", room.get("status"))
	Engine.set_meta("e2e_back", true)
	hud._on_again_pressed()

func _results_shot() -> void:
	await get_tree().create_timer(3.0).timeout
	var rows := [{"seat": 3, "bot": true, "place": 1, "kills": 3, "name": "BOT 4"}, {"seat": 0, "bot": false, "place": 2, "kills": 1, "name": "YOU"}, {"seat": 4, "bot": true, "place": 3, "kills": 0, "name": "BOT 5"}, {"seat": 1, "bot": true, "place": 4, "kills": 1, "name": "BOT 2"}, {"seat": 2, "bot": true, "place": 5, "kills": 0, "name": "BOT 3"}, {"seat": 5, "bot": true, "place": 6, "kills": 0, "name": "BOT 6"}]
	if "--win" in OS.get_cmdline_user_args():
		rows[0]["place"] = 2
		rows[1]["place"] = 1
	hud.show_results(rows)
	await get_tree().create_timer(1.5).timeout
	get_viewport().get_texture().get_image().save_png("user://results.png")
	get_tree().quit()

func _shots() -> void:
	var waits := [14, 16] if online else [4, 6]
	var k := 0
	for wt in waits:
		k += 1
		await get_tree().create_timer(wt).timeout
		get_viewport().get_texture().get_image().save_png("user://night_%d.png" % k)
		print("SHOT night_%d tick " % k, cur.get("tick"), " alive ", cur.get("alive_count"), " status ", room.get("status", "-"), " seat ", my_seat, " hp ", cur.get("me", {}).get("hp"))
	if online:
		var seat := Rooms.my_seat(room)
		if seat >= 0:
			Net.fire([["end_now", Game.room_id]])
			await get_tree().create_timer(6).timeout
			print("after end_now status ", room.get("status"))
	get_tree().quit()

## the flashlight's beam: a soft additive cone (no volumetric fog on phones, so it's faked)
var beam: MeshInstance3D
func _make_beam() -> void:
	beam = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.06
	c.bottom_radius = 2.4
	c.height = 9.0
	c.cap_top = false
	c.cap_bottom = false
	c.radial_segments = 24
	beam.mesh = c
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/beam.gdshader")
	beam.material_override = mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# lie the cone along -Z from the lamp
	beam.rotation_degrees = Vector3(90, 0, 0)
	beam.position = Vector3(0.15, 1.35, -4.6)
	me.add_child(beam)

# ---------------------------------------------------------------- online

func _on_view(v: Dictionary) -> void:
	if not room.is_empty():
		v["alive_count"] = room.get("alive_count", 0)
		if not v.has("zone"):
			v["zone"] = cur.get("zone", Vector3(24, 24, 40))
	if not v.has("feed"): v["feed"] = cur.get("feed", [])
	if not v.has("alive_count"): v["alive_count"] = 0
	if not v.has("zone"): v["zone"] = Vector3(24, 24, 40)
	prev = cur if not cur.is_empty() else v
	cur = v
	acc = 0.0
	_events()

func _on_room(r: Dictionary) -> void:
	if int(r["id"]) != Game.room_id:
		return
	room = r
	var t := int(r["tick"])
	if t != last_room_tick:
		last_room_tick = t
		room_tick_at = _now()
	var st := int(r["status"])
	if st != last_status:
		last_status = st
		status_since = _now()
		if st == 5 and not over:
			over = true
			hud.show_results(_room_results())
		if st == 0 and over:
			# the room reopened: back to the lobby
			Curtain.go("res://scenes/room.tscn")

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

func _room_results() -> Array:
	var out := []
	for i in room["seats"].size():
		var s: Dictionary = room["seats"][i]
		if s["empty"]:
			continue
		out.append({"seat": i, "bot": s["bot"], "place": s["place"], "kills": s["kills"], "op": Game.operator if i == my_seat else int(Game.decode_look(s["look"], i)["op"]), "name": "YOU" if i == my_seat else (s["name"] if s["name"] != "" else "BOT %d" % (i + 1))})
	return out

func _online_tick() -> void:
	var now := _now()
	var st := int(room.get("status", 0))
	# inputs: on change, and a keep-alive every 250 ms (the chain ends a night when no living human
	# has sent input for 10 s)
	if st == 2 or st == 3:
		var a := _aim()
		var mine := [roundi(input_dx * 127), roundi(input_dy * 127), a, buttons]
		var changed: bool = mine[0] != sent[0] or mine[1] != sent[1] or mine[3] != sent[3] or absi(mine[2] - sent[2]) > 300
		if (changed and now - sent_at > 0.045) or now - sent_at > 0.25:
			seq += 1
			Net.core.send_input(Game.room_id, mine[0], mine[1], mine[2], mine[3], seq)
			sent = mine
			sent_at = now
		# the crank stalled: the lowest seated human steps in (one tick at a time)
		if _driver() == my_seat and now - room_tick_at > 0.5 and now - tick_sent_at > 0.06:
			tick_sent_at = now
			Net.fire([["tick", Game.room_id]])
	if now - duty_at < 1.0:
		return
	duty_at = now
	var stagger := my_seat * 0.7
	if st == 1 and now - status_since > 6.5 + stagger:
		Net.fire([["fallback_seed", Game.room_id]])
	elif st == 4 and now - status_since > 0.6 + stagger:
		var w := int(room["winner"])
		var payout := ""
		if w >= 0 and w < 8 and not room["seats"][w]["bot"]:
			payout = room["seats"][w]["payout"]
		Net.fire([["finish", Game.room_id, payout, 0]])
	elif st == 5 and now - status_since > 45.0 + my_seat * 1.5:
		Net.fire([["reset", Game.room_id]])
	elif st == 0 or st == 5:
		Net.fire([["heartbeat", Game.room_id]])

func _driver() -> int:
	for i in room.get("seats", []).size():
		var s: Dictionary = room["seats"][i]
		if not s["empty"] and not s["bot"]:
			return i
	return my_seat

## pull the camera in front of any wall between it and you (walls are tiles from the map table)
func _clear_view(from: Vector3, to: Vector3) -> Vector3:
	var d := to - from
	var steps := int(d.length() / 0.12) + 1
	for i in range(1, steps + 1):
		var p := from + d * (float(i) / steps)
		if p.y < 2.8 and BlackoutMap.is_wall(yard.map_id, int(floor(p.x)), int(floor(p.z))):
			var k := maxf(0.0, float(i - 2) / steps)
			return from + d * k
	return to

## a seat's name for the kill feed: callsigns online, YOU / BOT n in practice
func seat_name(s: int) -> String:
	if s == my_seat and (online or s == 0):
		return "YOU"
	if online and room.has("seats") and s < room["seats"].size():
		var n: String = room["seats"][s]["name"]
		if n != "":
			return n
	return "BOT %d" % (s + 1)

# ---------------------------------------------------------------- feedback (sound, flashes, hits)

var heard_pings := {}
func _events() -> void:
	if prev.is_empty() or cur.is_empty():
		return
	var a: Dictionary = prev["me"]
	var b: Dictionary = cur["me"]
	if int(b["last_shot"]) != int(a["last_shot"]) and int(b["last_shot"]) > 0:
		Sfx.shot(int(b["weapon"]))
		_flash(me, 1.0)
	if int(b["reload"]) > 0 and int(a["reload"]) == 0:
		Sfx.reload(int(b["weapon"]))
	if int(b["hit_tick"]) != int(a["hit_tick"]) and int(b["hit_tick"]) > 0:
		Sfx.hit()
		hud.hurt()
		if Settings.haptics:
			Input.vibrate_handheld(35)
	# others you can see firing
	for e in cur["players"]:
		if int(e["flags"]) & 4 and others.has(int(e["seat"])):
			var o: Node3D = others[int(e["seat"])]
			_flash(o, 0.8)
			Sfx.shot(int(e["weapon"]), me.position.distance_to(o.position))
	# shots you only hear
	for p in cur["pings"]:
		var key := "%d:%d" % [int(p.x), int(p.y)]
		if int(p.z) == 2 and not heard_pings.has(key):
			heard_pings[key] = true
			Sfx.shot(3, float(p.w))
	if heard_pings.size() > 200:
		heard_pings.clear()

## a muzzle flash at the barrel's tip: a bright billboard you can see, and a short burst of light
var flash_mat: StandardMaterial3D
func _find_soldier(n: Node) -> Node:
	if n.has_method("muzzle_point"):
		return n
	for c in n.get_children():
		var f := _find_soldier(c)
		if f: return f
	return null

func _flash(who: Node3D, k: float) -> void:
	var sol := _find_soldier(who)
	var at: Vector3 = sol.muzzle_point() if sol else who.global_position + Vector3(0, 1.3, 0)
	if flash_mat == null:
		flash_mat = StandardMaterial3D.new()
		flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		flash_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		flash_mat.albedo_color = Color(1.0, 0.82, 0.45, 1.0)
		var g := GradientTexture2D.new()
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(0.5, 0.0)
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 0.9, 1))
		gr.set_color(1, Color(1, 0.6, 0.15, 0))
		g.gradient = gr
		flash_mat.albedo_texture = g
	var q := MeshInstance3D.new()
	var m := QuadMesh.new()
	m.size = Vector2(0.42, 0.42) * k
	q.mesh = m
	q.material_override = flash_mat
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(q)
	q.global_position = at
	q.rotation.z = randf() * TAU
	var l := OmniLight3D.new()
	l.light_color = Color("#ffd27a")
	l.omni_range = 5.0
	l.light_energy = 6.0 * k
	add_child(l)
	l.global_position = at
	var t := create_tween().set_parallel(true)
	t.tween_property(l, "light_energy", 0.0, 0.08)
	t.tween_property(q, "scale", Vector3.ONE * 0.2, 0.07)
	t.chain().tween_callback(func():
		q.queue_free()
		l.queue_free())

## performance log (logcat on Android): frame rate and frame time every 3 s
var perf_t := 0.0
var perf_frames := 0
var perf_worst := 0.0
var fps_l: Label
func _perf(dt: float) -> void:
	if fps_l and Engine.get_frames_drawn() % 20 == 0:
		fps_l.text = "%d FPS" % Engine.get_frames_per_second()
	perf_t += dt
	perf_frames += 1
	perf_worst = maxf(perf_worst, dt)
	if perf_t >= 3.0:
		print("PERF fps %.1f worst_ms %.1f draw_calls %d objects %d" % [perf_frames / perf_t, perf_worst * 1000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])
		perf_t = 0.0
		perf_frames = 0
		perf_worst = 0.0

# ---------------------------------------------------------------- HUD actions

var map_open := false
func toggle_map() -> void:
	touch.release_all()
	map_open = not map_open
	if minimap:
		minimap.set_big(map_open)

var settings_panel: PanelContainer
func open_settings() -> void:
	touch.release_all()
	if settings_panel:
		settings_panel.queue_free()
		settings_panel = null
		return
	settings_panel = PanelContainer.new()
	settings_panel.add_theme_stylebox_override("panel", UI.glass(16, 18, UI.LINE, Color(0.03, 0.035, 0.055, 0.95)))
	settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.offset_left = -220
	settings_panel.offset_right = 220
	settings_panel.offset_top = -120
	settings_panel.offset_bottom = 120
	hud.add_child(settings_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	settings_panel.add_child(v)
	v.add_child(UI.label("SETTINGS · the night keeps going", 12, UI.DIM, UI.mono))
	var row := HBoxContainer.new()
	row.add_child(UI.label("Look sensitivity", 14))
	var sl := HSlider.new()
	sl.min_value = 8
	sl.max_value = 120
	sl.value = Settings.sens
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.custom_minimum_size = Vector2(160, 36)
	sl.value_changed.connect(func(x): Settings.sens = x; Settings.save())
	row.add_child(sl)
	v.add_child(row)
	var inv := CheckButton.new()
	inv.text = "Invert vertical look"
	inv.button_pressed = Settings.invert_y
	inv.toggled.connect(func(on): Settings.invert_y = on; Settings.save())
	v.add_child(inv)
	var vib := CheckButton.new()
	vib.text = "Vibration"
	vib.button_pressed = Settings.haptics
	vib.toggled.connect(func(on): Settings.haptics = on; Settings.save())
	v.add_child(vib)
	v.add_child(UI.play_button("RESUME", "back to the night", open_settings))

func exit_night() -> void:
	if online and Game.room_id >= 0:
		var seat := Rooms.my_seat(room)
		if seat >= 0 and int(room.get("status", 0)) != 3:
			Net.fire([["leave", Game.room_id, seat]])
		Net.core.unwatch()
		Net.watching = -1
		Game.room_id = -1
	Sfx.ambience(false)
	Curtain.go("res://scenes/home.tscn")

## the coloured ring at each soldier's feet (seat colour, like the web)
func ring_for(who: Node3D, seat: int) -> void:
	if who.has_node("Ring"):
		return
	var r := MeshInstance3D.new()
	r.name = "Ring"
	var t := TorusMesh.new()
	t.inner_radius = 0.42
	t.outer_radius = 0.48
	t.rings = 24
	t.ring_segments = 6
	r.mesh = t
	r.scale = Vector3(1, 0.15, 1)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(SEAT_COLORS[seat % 8], 0.9)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	r.material_override = m
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.position.y = 0.03
	who.add_child(r)
