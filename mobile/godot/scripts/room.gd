## The room lobby, laid out like a mobile shooter's squad screen:
##   the Yard backdrop, every seat a lit stand in an arc with that player's operator in their look,
##   a seat card under each stand (you, the host, bots, open seats to invite into),
##   the room and invite top, the night's settings bottom-left (host taps to change), a big
##   START / ASK TO START bottom-right, and an emote button.
## Keeps your seat alive with a heartbeat; when the night starts it hands over to the night scene.
## Everything a player can do here matches the web's RoomPage: start, ask to start, settings,
## kick (host), lobby emotes, leave, the staked countdown and the free-lobby clock.
extends Node3D

const Soldier := preload("res://scripts/soldier.gd")
const STATUS := ["LOBBY", "SEEDING", "COUNTDOWN", "LIVE", "ENDED", "LIGHTS ON"]
const SEAT_COLORS := [Color("#ffd166"), Color("#ff5d73"), Color("#4dff9a"), Color("#38e1ff"), Color("#c77dff"), Color("#ff9f43"), Color("#f8f8f8"), Color("#7aa2ff")]
const PUBLIC_LOBBY_MAX := 300
const PRIVATE_LOBBY_MAX := 600
const M := 28

var room: Dictionary = {}
var ui: Control
var pads := []        # per seat: {root, soldier, op, look, spot, ring, card}
var cam: Camera3D
var cam_dist := 9.0
var last_beat := 0.0
var leaving := false
var was_seated := false
var seen_kills := []  # others' lobby-emote counters (web: set_look 128-255 in kills[s])
var asked := false
var emote_seq := 128 + randi() % 64

var title_l: Label
var kicker_l: Label
var invite_box: VBoxContainer
var set_box: VBoxContainer
var main_box: VBoxContainer
var clock_l: Label
var cards_layer: Control
var t := 0.0
var focus := -1          # the seat being inspected (camera zooms onto it)
var cam_pos := Vector3.ZERO
var cam_at := Vector3.ZERO
var inspect_panel: Control
var map_btn: Button

func _ready() -> void:
	_stage()
	_ui()
	Net.room_changed.connect(_on_room)
	Net.watch_room_for(Game.room_id)
	var r: Array = await Net.req("rooms", [Game.room_id])
	if r[0] and r[1].size() > 0:
		_on_room(r[1][0])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--room-test="):
			await get_tree().create_timer(3.0).timeout
			var what := a.substr(12)
			if what == "eight":
				Net.room_changed.disconnect(_on_room)
				var r2: Dictionary = room.duplicate(true)
				r2["max_players"] = 8
				for i in [2, 5]:
					r2["seats"][i]["empty"] = false
					r2["seats"][i]["bot"] = true
				_on_room(r2)
			elif what == "wheel":
				_emote()
			elif what == "map":
				_map_sheet()
			elif what == "leave":
				_ask_leave()
			await get_tree().create_timer(2.5).timeout
			get_viewport().get_texture().get_image().save_png("user://room_%s.png" % what)
			get_tree().quit()
			return
	if "--e2e" in OS.get_cmdline_user_args():
		await get_tree().create_timer(3.0).timeout
		print("E2E room ", Game.room_id, " status ", room.get("status"), " host ", _is_host(room))
		if Engine.has_meta("e2e_back"):
			get_viewport().get_texture().get_image().save_png("user://e2e_room_after.png")
			print("E2E back in the room: done")
			get_tree().quit()
			return
		get_viewport().get_texture().get_image().save_png("user://e2e_room.png")
		if _is_host(room) or _lobby_left(room) == 0:
			_send(["start", Game.room_id, int(room["max_players"])])
		else:
			_send(["ask_start", Game.room_id])
		return
	if "--lobby-shot" in OS.get_cmdline_user_args() or "--online-test" in OS.get_cmdline_user_args():
		await get_tree().create_timer(5.0).timeout
		get_viewport().get_texture().get_image().save_png("user://lobby.png")
		print("LOBBYSHOT status ", room.get("status"))
		get_tree().quit()

# ------------------------------------------------------------------ the stage

func _stage() -> void:
	var bgl := CanvasLayer.new()
	bgl.layer = -1
	add_child(bgl)
	var v := VideoStreamPlayer.new()
	v.stream = load("res://assets/video/lobby_loop.ogv")
	v.autoplay = true
	v.loop = true
	v.expand = true
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.modulate = Color(0.55, 0.55, 0.62)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bgl.add_child(v)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CANVAS
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#2a3150")
	e.ambient_light_energy = 0.8
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment = e
	add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 20, 0)
	key.light_color = Color("#ffe2b8")
	key.light_energy = 0.7
	add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_color = Color("#8a7dff")
	rim.light_energy = 0.9
	add_child(rim)
	cam = Camera3D.new()
	cam.fov = 34
	add_child(cam)
	for i in 8:
		var root := Node3D.new()
		add_child(root)
		var ped := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.55
		cyl.bottom_radius = 0.62
		cyl.height = 0.12
		ped.mesh = cyl
		var mm := StandardMaterial3D.new()
		mm.albedo_color = Color("#11141c")
		mm.metallic = 0.7
		mm.roughness = 0.3
		ped.material_override = mm
		ped.position.y = 0.06
		root.add_child(ped)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.56
		tm.outer_radius = 0.61
		tm.rings = 40
		ring.mesh = tm
		ring.scale = Vector3(1, 0.25, 1)
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.albedo_color = SEAT_COLORS[i]
		ring.material_override = rm
		ring.position.y = 0.13
		root.add_child(ring)
		var spot := SpotLight3D.new()
		spot.position = Vector3(0, 3.8, 1.0)
		spot.light_color = Color(SEAT_COLORS[i]).lerp(Color.WHITE, 0.65)
		spot.light_energy = 0.0
		spot.spot_angle = 24
		spot.spot_range = 7
		root.add_child(spot)
		spot.rotation_degrees = Vector3(-75, 0, 0)
		pads.append({"root": root, "soldier": null, "op": -1, "look": PackedByteArray(), "spot": spot, "ring": ring, "card": null})

## stands in a shallow arc; the camera pulls back as the table grows, so 2 players are big
func _layout(n: int) -> void:
	var gap := 1.55 if n > 4 else 1.85
	for i in 8:
		var p: Node3D = pads[i]["root"]
		p.visible = i < n
		var x := (i - (n - 1) / 2.0) * gap
		p.position = Vector3(x, 0, -absf(x) * 0.22)
		p.rotation.y = -x * 0.05
	cam_dist = 5.0 + n * 0.85

# ------------------------------------------------------------------ the ui frame

static func _slant(bg: Color, edge: Color, pad := 12, skew := 0.18) -> StyleBoxFlat:
	var sb := UI.box(bg, edge, 6, pad)
	sb.skew = Vector2(skew, 0)
	sb.set_border_width_all(2 if edge.a > 0.5 else (1 if edge.a > 0 else 0))
	return sb

func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	# shade top and bottom so the panels read over the video
	for side in [[Vector2(0.5, 0), Vector2(0.5, 1), 0.3], [Vector2(0.5, 1), Vector2(0.5, 0), 0.42]]:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(0.01, 0.01, 0.02, 0.88), Color(0.01, 0.01, 0.02, 0)])
		g.offsets = PackedFloat32Array([0.0, side[2]])
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = side[0]
		gt.fill_to = side[1]
		var r := TextureRect.new()
		r.texture = gt
		r.stretch_mode = TextureRect.STRETCH_SCALE
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(r)
	cards_layer = Control.new()
	cards_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	cards_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(cards_layer)
	# top-left: leave
	var back := Button.new()
	back.focus_mode = Control.FOCUS_NONE
	back.text = "‹  LEAVE"
	back.position = Vector2(M, 16)
	back.custom_minimum_size = Vector2(124, 50)
	back.add_theme_font_override("font", UI.display)
	back.add_theme_font_size_override("font_size", 16)
	for k in ["normal", "hover", "focus"]:
		back.add_theme_stylebox_override(k, _slant(Color(0.03, 0.035, 0.055, 0.85), Color(1, 1, 1, 0.12)))
	back.add_theme_stylebox_override("pressed", _slant(Color(1, 0.36, 0.45, 0.25), Color("#ff5d73")))
	back.pressed.connect(_ask_leave)
	UI.pressable(back)
	ui.add_child(back)
	# top-centre: the room
	var head := VBoxContainer.new()
	head.anchor_left = 0.5
	head.anchor_right = 0.5
	head.offset_left = -380
	head.offset_right = 380
	head.offset_top = 14
	head.add_theme_constant_override("separation", 0)
	ui.add_child(head)
	kicker_l = UI.label("ROOM %d" % Game.room_id, 12, UI.GOLD, UI.mono)
	kicker_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(kicker_l)
	title_l = UI.label("", 1, UI.FG, UI.display)
	title_l.visible = false
	head.add_child(title_l)
	map_btn = Button.new()
	map_btn.focus_mode = Control.FOCUS_NONE
	map_btn.custom_minimum_size = Vector2(300, 92)
	map_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	map_btn.clip_contents = true
	map_btn.pressed.connect(_map_sheet)
	UI.pressable(map_btn)
	head.add_child(map_btn)
	clock_l = UI.label("", 12, UI.DIM, UI.mono)
	clock_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(clock_l)
	# top-right: invite
	var inv := PanelContainer.new()
	inv.add_theme_stylebox_override("panel", UI.glass(14, 12, UI.LINE, Color(0.03, 0.035, 0.055, 0.86)))
	inv.anchor_left = 1.0
	inv.anchor_right = 1.0
	inv.offset_left = -300
	inv.offset_right = -M
	inv.offset_top = 14
	ui.add_child(inv)
	invite_box = VBoxContainer.new()
	invite_box.add_theme_constant_override("separation", 6)
	inv.add_child(invite_box)
	# bottom-left: the night's settings
	var sp := PanelContainer.new()
	sp.add_theme_stylebox_override("panel", UI.glass(14, 12, UI.LINE, Color(0.03, 0.035, 0.055, 0.88)))
	sp.anchor_top = 1.0
	sp.anchor_bottom = 1.0
	sp.offset_left = M
	sp.offset_right = M + 640
	sp.offset_top = -104
	sp.offset_bottom = -14
	ui.add_child(sp)
	set_box = VBoxContainer.new()
	set_box.add_theme_constant_override("separation", 8)
	sp.add_child(set_box)
	# bottom-right: start / ask / staked countdown
	main_box = VBoxContainer.new()
	main_box.anchor_left = 1.0
	main_box.anchor_right = 1.0
	main_box.anchor_top = 1.0
	main_box.anchor_bottom = 1.0
	main_box.offset_left = -470
	main_box.offset_right = -M
	main_box.offset_top = -130
	main_box.offset_bottom = -14
	main_box.alignment = BoxContainer.ALIGNMENT_END
	main_box.add_theme_constant_override("separation", 8)
	ui.add_child(main_box)


# ------------------------------------------------------------------ room updates

func _clear(c: Node) -> void:
	for k in c.get_children():
		c.remove_child(k)
		k.queue_free()

func _on_room(r: Dictionary) -> void:
	if int(r["id"]) != Game.room_id or leaving:
		return
	room = r
	var st := int(r["status"])
	var me := Rooms.my_seat(r)
	if st >= 1 and st <= 3 and me >= 0:
		Game.practice = false
		Curtain.go("res://scenes/night.tscn")
		return
	# removed by the host
	if was_seated and me < 0 and st == 0:
		_removed()
		return
	if me >= 0 and not was_seated:
		# arriving (or back from CHANGE LOOK): the table sees your current operator, outfit and skins
		Net.fire([["set_look", Game.room_id, Game.look_bytes(), 0]])
	was_seated = me >= 0
	var n := int(r["max_players"])
	_layout(n)
	var seated := 0
	for i in 8:
		var s: Dictionary = r["seats"][i]
		var pad: Dictionary = pads[i]
		if not s["empty"]:
			seated += 1
		var lk: PackedByteArray = s["look"]
		var op := -1 if s["empty"] or i >= n else int(Game.decode_look(lk, i)["op"])
		if op != pad["op"] or (op >= 0 and lk != pad["look"]):
			if pad["soldier"]:
				pad["soldier"].queue_free()
				pad["soldier"] = null
			if op >= 0:
				var d: Dictionary = Game.decode_look(lk, i)
				var so := Node3D.new()
				so.set_script(Soldier)
				pad["root"].add_child(so)
				so.setup(op, int(d["outfit"]))
				so.glow = 1.0
				so.set_look(int(d["finish"]), [d["pistol"], d["long"], d["long"], d["long"], d["long"], d["long"], d["long"], d["long"]])
				so.set_gun(3)
				so.position.y = 0.12
				so.rotation.y = PI
				pad["soldier"] = so
			pad["op"] = op
			pad["look"] = lk
		pad["spot"].light_energy = 10.0 if op >= 0 else 0.0
		(pad["ring"] as MeshInstance3D).transparency = 0.0 if op >= 0 else 0.6
	# others' lobby emotes: a counter of 128-255 that changes means "play it now"
	var kills := []
	for i in 8:
		kills.append(int(r["seats"][i]["kills"]))
	if seen_kills.size() == 8 and st == 0:
		for i in 8:
			if i != me and kills[i] >= 128 and kills[i] != seen_kills[i] and pads[i]["soldier"]:
				pads[i]["soldier"].emote(int(Game.decode_look(r["seats"][i]["look"], i)["emote"]))
	seen_kills = kills
	_cards(r, me, n)
	_head(r, st, n, seated)
	_invite(r, me)
	_settings(r, st)
	_main(r, st, me, seated, n)

func _is_host(r: Dictionary) -> bool:
	return r["host"] == Net.pubkey()

func _head(r: Dictionary, st: int, n: int, seated: int) -> void:
	var code := int(r["private_code"])
	var stake := int(r["stake"])
	var meadow := (int(r["cfg"]) >> 18) & 1
	var kind := ("STAKED %.2f SOL" % (float(stake) / 1e9)) if stake > 0 else ("PRIVATE" if code > 0 else "PUBLIC")
	kicker_l.text = "ROOM %d · %s · NIGHT %d" % [Game.room_id, kind, int(r["match_no"]) + 1]
	_map_card(meadow, stake > 0, _is_host(r) and st == 0 and stake == 0)

# --- the map: a picture card; the host taps it to choose

const MAPS := [["THE YARD", "res://assets/maps/yard.jpg", "Concrete, fences and floodlights. Corners everywhere."], ["THE MEADOW", "res://assets/maps/meadow.jpg", "Long grass and hedges. Go prone and vanish."]]

func _map_card(meadow: int, staked: bool, can: bool) -> void:
	for c in map_btn.get_children():
		c.queue_free()
	var sb := UI.box(Color(0.03, 0.035, 0.055, 0.9), Color(UI.GOLD, 0.6) if can else Color(1, 1, 1, 0.15), 12, 0)
	sb.set_border_width_all(2 if can else 1)
	for k in ["normal", "hover", "focus", "pressed", "disabled"]:
		map_btn.add_theme_stylebox_override(k, sb)
	map_btn.disabled = not can
	var m: Array = MAPS[meadow]
	var pic := TextureRect.new()
	pic.texture = load(m[1])
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.modulate = Color(0.75, 0.75, 0.8) if not staked else Color(0.35, 0.35, 0.4)
	map_btn.add_child(pic)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.35)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_btn.add_child(shade)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_btn.add_child(v)
	var n := UI.label("MAP DRAWN AT THE START" if staked else m[0], 24 if not staked else 16, UI.FG, UI.display)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.add_theme_color_override("font_shadow_color", Color.BLACK)
	n.add_theme_constant_override("shadow_outline_size", 6)
	v.add_child(n)
	var sub := UI.label("TAP TO CHANGE MAP" if can else ("VRF PICKS YARD OR MEADOW" if staked else "HOST PICKS THE MAP"), 10, UI.GOLD if can else UI.DIM, UI.mono)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)

func _map_sheet() -> void:
	var meadow := (int(room["cfg"]) >> 18) & 1
	var duos := (int(room["cfg"]) >> 16) & 1
	var dim := ColorRect.new()
	dim.color = Color(0.008, 0.01, 0.016, 0.85)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(dim)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.offset_left = -560
	v.offset_right = 560
	v.offset_top = -230
	v.offset_bottom = 230
	v.add_theme_constant_override("separation", 16)
	dim.add_child(v)
	var t := UI.label("CHOOSE THE MAP", 30, UI.FG, UI.display)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 18)
	v.add_child(row)
	for i in 2:
		var m: Array = MAPS[i]
		var on := i == meadow
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_contents = true
		var sb := UI.box(Color(0.03, 0.035, 0.055, 1), UI.GOLD if on else Color(1, 1, 1, 0.15), 16, 0)
		sb.set_border_width_all(3 if on else 1)
		for k in ["normal", "hover", "focus", "pressed"]:
			b.add_theme_stylebox_override(k, sb)
		var pic := TextureRect.new()
		pic.texture = load(m[1])
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		pic.offset_bottom = -86
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pic)
		var info := VBoxContainer.new()
		info.anchor_top = 1.0
		info.anchor_bottom = 1.0
		info.anchor_right = 1.0
		info.offset_top = -80
		info.offset_left = 18
		info.offset_right = -18
		info.add_theme_constant_override("separation", 2)
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(info)
		info.add_child(UI.label(m[0] + ("  ✓" if on else ""), 22, UI.GOLD if on else UI.FG, UI.display))
		var d := UI.label(m[2], 13, UI.DIM, UI.body)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(d)
		var ii := i
		b.pressed.connect(func():
			dim.queue_free()
			if ii != meadow:
				_send(["set_mode", Game.room_id, duos, ii]))
		UI.pressable(b)
		row.add_child(b)
	var close := UI.button("CANCEL", "ghost", 14, func(): dim.queue_free())
	close.custom_minimum_size = Vector2(220, 50)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(close)

# --- seat cards under every stand

func _cards(r: Dictionary, me: int, n: int) -> void:
	var host_key: String = r["host"]
	for i in 8:
		var pad: Dictionary = pads[i]
		if pad["card"]:
			pad["card"].queue_free()
			pad["card"] = null
		if i >= n:
			continue
		var s: Dictionary = r["seats"][i]
		var col: Color = SEAT_COLORS[i]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(92, 64 if n > 5 else 72)
		var mine := i == me
		var sb := UI.box(Color(1, 0.82, 0.4, 0.16) if mine else Color(0.03, 0.035, 0.055, 0.88), UI.GOLD if mine else Color(col, 0.55 if not s["empty"] else 0.25), 12, 6)
		sb.set_border_width_all(2 if mine else 1)
		if s["empty"]:
			sb.draw_center = false
		for k in ["normal", "hover", "focus", "pressed"]:
			b.add_theme_stylebox_override(k, sb)
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 0)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var nm := ""
		var tag := ""
		if s["empty"]:
			nm = "+  OPEN"
			tag = "INVITE"
		else:
			nm = s["name"] if String(s["name"]) != "" else ("BOT" if s["bot"] else "PLAYER")
			var tags := []
			if mine:
				tags.append("YOU")
			if s["key"] == host_key:
				tags.append("HOST")
			if s["bot"]:
				tags.append("BOT")
			tag = " · ".join(tags) if tags.size() > 0 else "READY"
		var nl := UI.label(nm, 15 if n <= 4 else 12, UI.GOLD if mine else (Color(col, 0.75) if s["empty"] else UI.FG), UI.display)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.clip_text = true
		v.add_child(nl)
		var tl := UI.label(tag, 10, Color(col, 0.9) if not mine else UI.GOLD, UI.mono)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(tl)
		if not s["empty"] and n <= 5:
			var hint := UI.label("CHANGE LOOK ›" if mine else "TAP TO INSPECT", 9, Color(1, 1, 1, 0.4), UI.mono)
			hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(hint)
		var ii := i
		if s["empty"]:
			b.pressed.connect(func(): _share())
		elif mine:
			b.pressed.connect(func(): Curtain.go("res://scenes/operators.tscn"))
		else:
			b.pressed.connect(func(): _inspect(ii))
		UI.pressable(b)
		cards_layer.add_child(b)
		pad["card"] = b

## keep each seat card under its stand
func _place_cards() -> void:
	for pad in pads:
		var c: Control = pad["card"]
		if c == null:
			continue
		var p: Vector3 = (pad["root"] as Node3D).global_position
		if cam.is_position_behind(p):
			continue
		var sp := cam.unproject_position(p + Vector3(0, -0.05, 0.5))
		# as wide as the gap to the next stand allows (8 seats fit without overlapping)
		var n := int(room.get("max_players", 4)) if not room.is_empty() else 4
		var gap_px := absf(cam.unproject_position(p + Vector3(1.55 if n > 4 else 1.85, 0, 0)).x - sp.x)
		c.size.x = clampf(gap_px - 10, 92, 176)
		c.position = sp - Vector2(c.size.x / 2, -6)

# --- invite (top-right)

func _invite(r: Dictionary, me: int) -> void:
	_clear(invite_box)
	var code := int(r["private_code"])
	if code > 0:
		invite_box.add_child(UI.label("ROOM CODE", 10, UI.DIM, UI.mono))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var cl := UI.label("%03d-%03d" % [code / 1000, code % 1000], 30, UI.GOLD, UI.display)
		cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(cl)
		var cp := UI.button("COPY", "ghost", 12, func():
			DisplayServer.clipboard_set("%06d" % code)
			UI.toast(ui, "Code copied"))
		cp.custom_minimum_size = Vector2(72, 40)
		row.add_child(cp)
		invite_box.add_child(row)
		invite_box.add_child(UI.label("friends join with this code", 11, UI.DIM))
	else:
		invite_box.add_child(UI.label("PUBLIC ROOM", 10, UI.DIM, UI.mono))
		invite_box.add_child(UI.label("Anyone can join from PLAY", 14, UI.FG, UI.semi))
		var sh := UI.button("SHARE", "ghost", 12, _share)
		sh.custom_minimum_size = Vector2(0, 40)
		invite_box.add_child(sh)

func _share() -> void:
	var code := int(room.get("private_code", 0))
	DisplayServer.clipboard_set("Join my BLACKOUT room%s" % ((" with code %06d" % code) if code > 0 else ""))
	UI.toast(ui, "Invite copied. Paste it to your friends")

# --- settings (bottom-left)

func _settings(r: Dictionary, st: int) -> void:
	_clear(set_box)
	var host := _is_host(r)
	var stake := int(r["stake"]) > 0
	var can := host and st == 0 and not stake
	var head := HBoxContainer.new()
	var hl := UI.label("NIGHT SETTINGS", 11, UI.DIM, UI.mono)
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hl)
	if not can:
		head.add_child(UI.label("STAKED TABLES ARE FIXED" if stake else "HOST DECIDES", 10, UI.GOLD, UI.mono))
	set_box.add_child(head)
	var n := int(r["max_players"])
	var lvl := (int(r["cfg"]) >> 9) & 3
	var meadow := (int(r["cfg"]) >> 18) & 1
	var duos := (int(r["cfg"]) >> 16) & 1
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 16)
	set_box.add_child(g)
	var srow := _cellrow(g, "SEATS")
	srow.add_child(_seg_btn("−", false, can and n > 2, func(): _send(["set_size", Game.room_id, n - 1])))
	var nl := UI.label(str(n), 18, UI.FG, UI.display)
	nl.custom_minimum_size = Vector2(30, 0)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	srow.add_child(nl)
	srow.add_child(_seg_btn("+", false, can and n < 8, func(): _send(["set_size", Game.room_id, n + 1])))
	var brow := _cellrow(g, "BOTS")
	for it in [["EASY", 1], ["MID", 0], ["HARD", 2]]:
		var lv: int = it[1]
		brow.add_child(_seg_btn(it[0], lvl == lv, can, func(): _send(["set_bots", Game.room_id, lv])))
	var mrow := _cellrow(g, "MODE")
	mrow.add_child(_seg_btn("SOLO", duos == 0, can, func(): _send(["set_mode", Game.room_id, 0, meadow])))
	mrow.add_child(_seg_btn("DUOS", duos == 1, can, func(): _send(["set_mode", Game.room_id, 1, meadow])))

func _cellrow(g: GridContainer, name: String) -> HBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	v.add_child(UI.label(name, 10, UI.DIM, UI.mono))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	v.add_child(h)
	g.add_child(v)
	return h

func _seg_btn(text: String, on: bool, enabled: bool, pressed: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 36)
	b.disabled = not enabled
	b.add_theme_font_override("font", UI.display)
	b.add_theme_font_size_override("font_size", 13)
	var sb := UI.box(Color(1, 0.82, 0.4, 0.92) if on else Color(1, 1, 1, 0.04), UI.GOLD if on else Color(1, 1, 1, 0.1), 8, 4)
	sb.set_border_width_all(1)
	for k in ["normal", "hover", "focus", "pressed", "disabled"]:
		b.add_theme_stylebox_override(k, sb)
	var ink := Color("#141006") if on else (UI.FG if enabled else UI.DIM)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		b.add_theme_color_override(c, ink)
	b.pressed.connect(func():
		if Settings.haptics: Input.vibrate_handheld(8)
		pressed.call())
	UI.pressable(b)
	return b

# --- the main action (bottom-right)

func _main(r: Dictionary, st: int, me: int, seated: int, n: int) -> void:
	_clear(main_box)
	var stake := int(r["stake"])
	# who's here
	var dots := HBoxContainer.new()
	dots.alignment = BoxContainer.ALIGNMENT_END
	dots.add_theme_constant_override("separation", 6)
	for i in n:
		var d := Panel.new()
		d.custom_minimum_size = Vector2(14, 14)
		d.add_theme_stylebox_override("panel", UI.box(SEAT_COLORS[i] if not r["seats"][i]["empty"] else Color(1, 1, 1, 0.12), Color(0, 0, 0, 0), 7, 0))
		dots.add_child(d)
	var dl := UI.label("   %d / %d SEATED%s" % [seated, n, "" if stake > 0 else " · BOTS FILL THE REST"], 11, UI.DIM, UI.mono)
	dots.add_child(dl)
	main_box.add_child(dots)
	if st != 0:
		main_box.add_child(_big("LIGHTS ON", "this room reopens in a moment", false, Callable()))
		return
	if stake > 0:
		var due := int(r["start_slot"])
		var pot := UI.label("POT %.3f SOL" % (float(r["pot"]) / 1e9), 26, UI.GOLD, UI.display)
		pot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		main_box.add_child(pot)
		main_box.add_child(_big("STARTING SOON" if due > 0 else "WAITING", "the night starts when the timer runs out" if due > 0 else "needs a second staker", false, Callable()))
		return
	var overdue := _lobby_left(r) == 0 and int(r["private_code"]) == 0
	if _is_host(r) or overdue:
		main_box.add_child(_big("START THE NIGHT", "you're the host · bots fill empty seats" if _is_host(r) else "the host is away: anyone can start", true, func(): _send(["start", Game.room_id, int(room["max_players"])])))
	elif me >= 0:
		main_box.add_child(_big("ASKED ✓" if asked else "ASK TO START", "the host starts the night", not asked, func():
			asked = true
			_send(["ask_start", Game.room_id])
			_main(room, 0, Rooms.my_seat(room), seated, n)))

func _big(title: String, sub: String, live: bool, pressed: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 80)
	var st := StyleBoxFlat.new()
	st.bg_color = Color("#ffcf52") if live else Color(0.03, 0.035, 0.055, 0.88)
	st.skew = Vector2(0.16, 0)
	st.set_corner_radius_all(8)
	st.anti_aliasing = true
	if live:
		st.border_width_bottom = 5
		st.border_color = Color("#b8861f")
	else:
		st.set_border_width_all(1)
		st.border_color = Color(UI.GOLD, 0.5)
	for k in ["normal", "hover", "focus", "disabled"]:
		b.add_theme_stylebox_override(k, st)
	var pr := st.duplicate()
	pr.bg_color = Color("#ffe08a") if live else Color(0.06, 0.07, 0.1, 0.95)
	b.add_theme_stylebox_override("pressed", pr)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var tl := UI.label(title, 32, Color("#141006") if live else UI.GOLD, UI.display)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tl)
	var sl := UI.label(sub.to_upper(), 11, Color(0.08, 0.06, 0.02, 0.75) if live else UI.DIM, UI.mono)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sl)
	if live:
		b.pressed.connect(func():
			if Settings.haptics: Input.vibrate_handheld(16)
			pressed.call())
		var pulse := create_tween().set_loops()
		pulse.tween_property(b, "modulate", Color(1.08, 1.06, 1.0), 0.9).set_trans(Tween.TRANS_SINE)
		pulse.tween_property(b, "modulate", Color(1, 1, 1), 0.9).set_trans(Tween.TRANS_SINE)
		b.tree_exiting.connect(func(): pulse.kill())
	else:
		b.disabled = true
	UI.pressable(b)
	return b

## seconds left on a free lobby's clock (public: then anyone may start; private: it closes)
func _lobby_left(r: Dictionary) -> int:
	var opened := int(r.get("stake_deadline", 0))
	if int(r["stake"]) > 0 or opened < 1_000_000_000:
		return -1
	var limit := PRIVATE_LOBBY_MAX if int(r["private_code"]) > 0 else PUBLIC_LOBBY_MAX
	return maxi(0, opened + limit - int(Time.get_unix_time_from_system()))

func _clock_text() -> String:
	if room.is_empty() or int(room["status"]) != 0:
		return ""
	if int(room["stake"]) > 0:
		var due := int(room["start_slot"])
		if due > 0:
			var left := maxi(0, due - int(Time.get_unix_time_from_system()))
			return "STARTS IN %d:%02d" % [left / 60, left % 60]
		return "WAITING FOR A SECOND STAKER"
	var left := _lobby_left(room)
	if left < 0:
		return ""
	if int(room["private_code"]) > 0:
		return "ROOM CLOSES IN %d:%02d" % [left / 60, left % 60] if left > 0 else "ROOM EXPIRED"
	return ("ANYONE CAN START IN %d:%02d" % [left / 60, left % 60]) if left > 0 else "ANYONE CAN START NOW"

# ------------------------------------------------------------------ show off: inspect a seat

const OP_NAMES := ["TITAN", "VIPER", "GRIM", "ECHO", "VEIL", "NOX"]

func _inspect(seat: int) -> void:
	if inspect_panel:
		inspect_panel.queue_free()
	focus = seat
	var s: Dictionary = room["seats"][seat]
	var d: Dictionary = Game.decode_look(s["look"], seat)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.glass(16, 18, Color(SEAT_COLORS[seat], 0.6), Color(0.03, 0.035, 0.055, 0.92)))
	p.anchor_left = 1.0
	p.anchor_right = 1.0
	p.offset_left = -440
	p.offset_right = -M
	p.offset_top = 150
	ui.add_child(p)
	inspect_panel = p
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var nm: String = s["name"] if String(s["name"]) != "" else ("BOT" if s["bot"] else "PLAYER")
	v.add_child(UI.label(nm + (" · BOT" if s["bot"] else ""), 12, SEAT_COLORS[seat], UI.mono))
	v.add_child(UI.label(OP_NAMES[int(d["op"]) % 6], 44, UI.FG, UI.display))
	for row in [["OUTFIT", Look.OUTFITS[int(d["outfit"]) % 7][0]], ["GUN FINISH", Look.FINISHES[int(d["finish"]) % 6][0]], ["RIFLE SKIN", Look.SKINS[int(d["long"]) % 28][1]], ["PISTOL SKIN", Look.SKINS[int(d["pistol"]) % 28][1]], ["SIGNATURE", Look.EMOTES[int(d["emote"]) % 6][1]]]:
		var h := HBoxContainer.new()
		var k := UI.label(row[0], 11, UI.DIM, UI.mono)
		k.custom_minimum_size = Vector2(130, 0)
		h.add_child(k)
		h.add_child(UI.label(String(row[1]).to_upper(), 15, UI.GOLD if row[0].ends_with("SKIN") and row[1] != "Factory" else UI.FG, UI.semi))
		v.add_child(h)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	v.add_child(btns)
	var play := UI.button("PLAY EMOTE", "gold", 13, func():
		if pads[seat]["soldier"]:
			pads[seat]["soldier"].emote(int(d["emote"])))
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play.custom_minimum_size = Vector2(0, 46)
	btns.add_child(play)
	if _is_host(room) and not s["bot"] and int(room["status"]) == 0 and int(room["stake"]) == 0:
		var kick := UI.button("KICK", "danger", 13, func(): _ask_kick(seat, nm))
		kick.custom_minimum_size = Vector2(90, 46)
		btns.add_child(kick)
	var close := UI.button("CLOSE", "ghost", 13, _uninspect)
	close.custom_minimum_size = Vector2(90, 46)
	btns.add_child(close)

func _uninspect() -> void:
	focus = -1
	if inspect_panel:
		inspect_panel.queue_free()
		inspect_panel = null

# ------------------------------------------------------------------ actions

func _emote() -> void:
	var me := Rooms.my_seat(room) if not room.is_empty() else -1
	if me < 0 or pads[me]["soldier"] == null:
		return
	var base: Vector3 = (pads[me]["root"] as Node3D).global_position
	EmoteWheel.open(ui, Game.operator, func(i):
		if pads[me]["soldier"]:
			pads[me]["soldier"].emote(i)
		# everyone sees this one (the look bytes carry it; your saved signature stays)
		emote_seq = 128 if emote_seq >= 255 else emote_seq + 1
		Net.fire([["set_look", Game.room_id, Game.look_bytes(i), emote_seq]]), cam.unproject_position(base + Vector3(0, 1.0, 0)))

## a tap (not a drag) on your own operator opens the wheel
var press_at := Vector2.ZERO
func _unhandled_input(e: InputEvent) -> void:
	var down: bool = (e is InputEventScreenTouch and e.pressed) or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT)
	var up: bool = (e is InputEventScreenTouch and not e.pressed) or (e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT)
	if down:
		press_at = e.position
	elif up and e.position.distance_to(press_at) < 18 and not room.is_empty():
		var me := Rooms.my_seat(room)
		for i in pads.size():
			if pads[i]["soldier"] == null or not (pads[i]["root"] as Node3D).visible:
				continue
			var base: Vector3 = (pads[i]["root"] as Node3D).global_position
			var feet := cam.unproject_position(base)
			var head := cam.unproject_position(base + Vector3(0, 1.9, 0))
			var w := absf(feet.y - head.y) * 0.32
			if Rect2(head.x - w, head.y, w * 2, feet.y - head.y).has_point(e.position):
				if i == me:
					_emote()
				else:
					_inspect(i)
				return

func _send(ix: Array) -> void:
	var r: Array = await Net.send([ix])
	if not r[0]:
		UI.toast(ui, "Didn't go through: " + str(r[1]).substr(0, 90))

## a centred confirm sheet over a dimmed screen: icon, title, one line, two big buttons
func _sheet(kicker: String, title: String, body: String, confirm: String, danger: bool, on_yes: Callable, cancel := "CANCEL") -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.008, 0.01, 0.016, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(dim)
	var tone := Color("#ff5d73") if danger else UI.GOLD
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(cc)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(520, 0)
	var sb := UI.glass(20, 28, Color(tone, 0.45), Color(0.035, 0.04, 0.065, 0.98))
	sb.border_width_top = 3
	card.add_theme_stylebox_override("panel", sb)
	cc.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	v.add_child(top)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UI.box(Color(tone, 0.14), Color(tone, 0.5), 30, 14))
	badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	badge.add_child(UI.icon("exit" if danger else "how", 28, tone))
	top.add_child(badge)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 4)
	top.add_child(tv)
	tv.add_child(UI.label(kicker, 11, tone, UI.mono))
	tv.add_child(UI.label(title, 26, UI.FG, UI.display))
	var bl := UI.label(body, 14, UI.DIM, UI.body)
	bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(bl)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	if cancel != "":
		var no := UI.button(cancel, "ghost", 15, func(): dim.queue_free())
		no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		no.custom_minimum_size = Vector2(0, 56)
		row.add_child(no)
	var yes := Button.new()
	yes.focus_mode = Control.FOCUS_NONE
	yes.text = confirm
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	yes.custom_minimum_size = Vector2(0, 56)
	yes.add_theme_font_override("font", UI.display)
	yes.add_theme_font_size_override("font_size", 16)
	var ys := UI.box(tone, tone, 14, 10)
	for k in ["normal", "hover", "focus"]:
		yes.add_theme_stylebox_override(k, ys)
	yes.add_theme_stylebox_override("pressed", UI.box(tone.lightened(0.15), tone, 14, 10))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		yes.add_theme_color_override(c, Color("#160406") if danger else Color("#141006"))
	yes.pressed.connect(func():
		if Settings.haptics: Input.vibrate_handheld(14)
		dim.queue_free()
		on_yes.call())
	UI.pressable(yes)
	row.add_child(yes)
	card.pivot_offset = Vector2(260, 100)
	card.scale = Vector2(0.92, 0.92)
	dim.modulate.a = 0
	var tw := create_tween().set_parallel()
	tw.tween_property(dim, "modulate:a", 1.0, 0.15)
	tw.tween_property(card, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _ask_leave() -> void:
	var host := not room.is_empty() and _is_host(room)
	_sheet("LEAVE ROOM", "Leave this room?", "Your seat opens for someone else." if not host else "You're the host: the room passes to whoever is still here.", "LEAVE", true, _leave, "STAY")

func _ask_kick(seat: int, name: String) -> void:
	_sheet("KICK PLAYER", "Remove %s?" % name, "They leave the room now. In a private room the code changes so they can't come back with it.", "KICK", true, func():
		var private := int(room["private_code"]) > 0
		_send(["kick", Game.room_id, seat, (100000 + randi() % 900000) if private else 0]))

func _removed() -> void:
	leaving = true
	Net.core.unwatch()
	Net.watching = -1
	Game.room_id = -1
	_sheet("REMOVED", "The host removed you.", "Find another night from PLAY.", "BACK TO THE LOBBY", false, func(): Curtain.go("res://scenes/home.tscn"), "")

func _leave() -> void:
	leaving = true
	var seat := Rooms.my_seat(room) if not room.is_empty() else -1
	if seat >= 0:
		Net.fire([["leave", Game.room_id, seat]])
	Net.core.unwatch()
	Net.watching = -1
	Game.room_id = -1
	Curtain.go("res://scenes/home.tscn")

# ------------------------------------------------------------------ every frame

func _process(dt: float) -> void:
	t += dt
	var want_pos := Vector3(sin(t * 0.25) * 0.15, 1.6, cam_dist)
	var want_at := Vector3(0, 0.45, -0.4)
	if focus >= 0:
		var fp: Vector3 = (pads[focus]["root"] as Node3D).global_position
		want_pos = fp + Vector3(-0.55, 1.35, 3.3)
		want_at = fp + Vector3(-0.55, 1.0, 0)
	cam_pos = cam_pos.lerp(want_pos, clampf(dt * 4.0, 0, 1)) if cam_pos != Vector3.ZERO else want_pos
	cam_at = cam_at.lerp(want_at, clampf(dt * 4.0, 0, 1)) if cam_at != Vector3.ZERO else want_at
	cam.position = cam_pos
	cam.look_at(cam_at)
	cards_layer.visible = focus < 0
	for p in pads:
		if p["soldier"]:
			p["soldier"].animate(dt, 0, false, true)
	_place_cards()
	clock_l.text = _clock_text()
	var now := Time.get_ticks_msec() / 1000.0
	if not room.is_empty() and int(room["status"]) in [0, 5] and now - last_beat > 8.0 and Rooms.my_seat(room) >= 0:
		last_beat = now
		Net.fire([["heartbeat", Game.room_id]])
		var due := int(room["start_slot"])
		if int(room["status"]) == 0 and int(room["stake"]) > 0 and due > 0 and Time.get_unix_time_from_system() >= due + 1 + Rooms.my_seat(room) * 1.5:
			Net.fire([["start", Game.room_id, 0]])
