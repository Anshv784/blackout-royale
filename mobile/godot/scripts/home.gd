## Home, landscape like a mobile shooter's lobby: your operator on a lit stage on the left, the big
## PLAY button and every other way in under your right thumb, a menu rail down the left edge.
extends Node3D

const Soldier := preload("res://scripts/soldier.gd")

var ui: Control
var busy := false
var code_edit: LineEdit
var status_l: Label
var op: Node3D

var open_l: Label
var live_l: Label
var kicker_l: Label

func _ready() -> void:
	if "--practice-test" in _args():
		Game.practice = true
		Curtain.go("res://scenes/night.tscn")
		return
	_stage()
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	_shade()
	_g_profile()
	_g_menu()
	_g_play()
	_g_corner()
	_poll_rooms()
	_g_enter()
	if "--online-test" in OS.get_cmdline_user_args() or "--to-room" in OS.get_cmdline_user_args() or "--e2e" in OS.get_cmdline_user_args():
		await get_tree().create_timer(2.0).timeout
		_play_now()
		return
	if "--code-shot" in OS.get_cmdline_user_args():
		await get_tree().create_timer(2.0).timeout
		_code_sheet()
		code_edit.text = "482"
		code_edit.text_changed.emit("482")
		await get_tree().create_timer(0.6).timeout
		get_viewport().get_texture().get_image().save_png("user://code.png")
		get_tree().quit()
		return
	if "--shot" in OS.get_cmdline_user_args():
		await get_tree().create_timer(3.5).timeout
		get_viewport().get_texture().get_image().save_png("user://home.png")
		print("SHOT ", ProjectSettings.globalize_path("user://home.png"))
		get_tree().quit()

## the lobby stands in the real Yard at night: your operator under a lamp, fog, the map behind
var cam: Camera3D
var drift := 0.0
var stand := Vector3(21.5, 0, 21.5)
var view_dir := Vector3(1, 0, 0) # from the operator towards the camera

## a lamp-lit spot with open ground towards the camera (checked against the map's walls)
func _pick_spot() -> void:
	var best := -1.0
	for l in BlackoutMap.lamps(0):
		for k in 16:
			var a := k * TAU / 16.0
			var d := Vector2(cos(a), sin(a))
			var p := Vector2(l.x + 0.5, l.y + 0.5) + Vector2(-d.y, d.x) * 1.7 - d * 0.6
			var clear := 0.0
			var ok := true
			for i in range(-6, 32):
				var q := p + d * (i * 0.2)
				if BlackoutMap.is_wall(0, int(floor(q.x)), int(floor(q.y))):
					if i < 26: ok = false
					break
				clear = i * 0.2
			for side in [-1.0, 1.0]:
				var q2: Vector2 = p + Vector2(-d.y, d.x) * float(side) * 1.4
				if BlackoutMap.is_wall(0, int(floor(q2.x)), int(floor(q2.y))): ok = false
			if ok and clear > best:
				best = clear
				stand = Vector3(p.x, 0, p.y)
				view_dir = Vector3(d.x, 0, d.y)
func _stage() -> void:
	# behind everything: the web's cinematic on a loop (a canvas layer the 3D draws over)
	var vl := CanvasLayer.new()
	vl.layer = -1
	add_child(vl)
	var v := VideoStreamPlayer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE # touches go through to the operator (drag to turn)
	v.stream = load("res://assets/video/lobby_loop.ogv")
	v.expand = true
	v.loop = true
	# 1.4x and shifted right: the Warden's eye floats in the open space above PLAY NOW instead of
	# sitting behind the operator's head
	v.anchor_left = -0.02
	v.anchor_right = 1.38
	v.anchor_top = -0.25
	v.anchor_bottom = 1.15
	v.modulate = Color(1, 1, 1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vl.add_child(v)
	v.play()
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CANVAS
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#2a3460")
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment = e
	add_child(env)
	stand = Vector3.ZERO
	view_dir = Vector3(0, 0, 1)
	op = Node3D.new()
	op.set_script(Soldier)
	add_child(op)
	op.setup(Game.operator, Game.outfit)
	op.glow = 1.0
	op.set_look(Game.finish, Game.skins)
	op.set_gun(Game.gun)
	op.rotation.y = PI + 0.55
	_pedestal()
	# a soft shadow under the feet so the operator stands on the scene, not floats over it
	var sh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.8, 1.8)
	sh.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://scripts/shadow.gdshader")
	sh.material_override = sm
	sh.position.y = 0.01
	add_child(sh)
	var key := SpotLight3D.new()
	key.position = Vector3(1.6, 4.2, 2.6)
	key.light_color = Color("#ffd8a0")
	key.light_energy = 9.0
	key.spot_angle = 24
	key.spot_range = 9
	add_child(key)
	key.look_at(Vector3(0, 0.9, 0))
	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.4, 2.2, -1.2)
	rim.light_color = Color("#7f9cff")
	rim.light_energy = 3.0
	rim.omni_range = 4
	add_child(rim)
	cam = Camera3D.new()
	cam.fov = 34
	add_child(cam)

func _process(dt: float) -> void:
	if op:
		op.animate(dt, 0, false, true)
	if cam:
		drift += dt * 0.12
		# the operator sits left of centre: aim the camera a little to their left
		# the operator in the centre gap between the two columns, the camera breathing slowly
		cam.position = Vector3(sin(drift) * 0.08, 1.35, 3.7)
		cam.look_at(Vector3(0, 1.08, 0))

func _shade() -> void:
	# dark on the right (behind the buttons) and along the bottom, like the web's lobby
	var g := TextureRect.new()
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.42, 0.62, 1.0])
	grad.colors = PackedColorArray([Color(0.02, 0.024, 0.04, 0.55), Color(0.02, 0.024, 0.04, 0.0), Color(0.02, 0.024, 0.04, 0.6), Color(0.02, 0.024, 0.04, 0.94)])
	var t := GradientTexture2D.new()
	t.gradient = grad
	t.width = 256
	t.height = 4
	g.texture = t
	g.stretch_mode = TextureRect.STRETCH_SCALE
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(g)

func _rail() -> void:
	var bg := Panel.new()
	bg.add_theme_stylebox_override("panel", UI.box(Color(0.016, 0.02, 0.035, 0.9), Color(1, 1, 1, 0.06), 0, 0))
	bg.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	bg.offset_right = 66
	ui.add_child(bg)
	var rail := VBoxContainer.new()
	rail.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	rail.offset_left = 5
	rail.offset_right = 61
	rail.offset_top = 8
	rail.offset_bottom = -8
	rail.add_theme_constant_override("separation", 2)
	ui.add_child(rail)
	var logo := Control.new()
	logo.custom_minimum_size = Vector2(56, 40)
	logo.draw.connect(func():
		logo.draw_arc(Vector2(28, 20), 10, 0, TAU, 32, UI.GOLD, 3.5, true)
		logo.draw_circle(Vector2(28, 20), 4.2, Color("#fff1c9")))
	rail.add_child(logo)
	for it in [["play", "Play", ""], ["operator", "Operator", "res://scenes/operators.tscn"], ["board", "Board", "res://scenes/board.tscn"], ["how", "How", "res://scenes/how.tscn"], ["story", "Story", "res://scenes/story.tscn"], ["settings", "Settings", "res://scenes/settings.tscn"]]:
		var target: String = it[2]
		var b := UI.icon_button(it[0], it[1], func():
			if target.begins_with("http"): OS.shell_open(target)
			elif target != "": Curtain.go(target), it[0] == "play", 56, 56)
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		rail.add_child(b)

func _top() -> void:
	var top := HBoxContainer.new()
	top.anchor_left = 1.0
	top.anchor_right = 1.0
	top.offset_left = -560
	top.offset_right = -12
	top.offset_top = 10
	top.offset_bottom = 44
	top.alignment = BoxContainer.ALIGNMENT_END
	top.add_theme_constant_override("separation", 8)
	ui.add_child(top)
	var name_b := UI.chip("", "●  " + Game.callsign)
	name_b.pressed.connect(_rename.bind(name_b))
	top.add_child(name_b)
	var wallet := UI.chip("wallet", " connect wallet" if Wallet.address == "" else " " + Wallet.address.substr(0, 4) + "…" + Wallet.address.substr(Wallet.address.length() - 4), UI.GOLD, Color(UI.GOLD, 0.55), func(): Wallet.connect_wallet(ui))
	top.add_child(wallet)
	Wallet.changed.connect(func(addr): wallet.text = (" " + addr.substr(0, 4) + "…" + addr.substr(addr.length() - 4)) if addr != "" else " connect wallet")
	var snd := UI.chip("sound", "", UI.FG, UI.LINE, func():
		Sfx.volume = 0.0 if Sfx.volume > 0 else maxf(Settings.volume, 0.3)
		Sfx.ambience(false))
	top.add_child(snd)

func _rename(b: Button) -> void:
	var e := LineEdit.new()
	e.text = Game.callsign
	e.max_length = 12
	e.custom_minimum_size = Vector2(180, 34)
	b.get_parent().add_child(e)
	b.get_parent().move_child(e, b.get_index())
	b.visible = false
	e.grab_focus()
	e.text_submitted.connect(func(t):
		var clean: String = t.to_upper().replace(" ", "")
		Game.callsign = clean.substr(0, 12) if clean != "" else Game.callsign
		Game.save()
		b.text = "●  " + Game.callsign
		b.visible = true
		e.queue_free())

func _left_text() -> void:
	var v := VBoxContainer.new()
	v.position = Vector2(86, 14)
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(v)
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", UI.box(Color(0, 0, 0, 0.35), UI.LINE, 999, 10))
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	kicker_l = UI.label("●  THE WARDEN IS WATCHING · every room is free", 9, UI.DIM, UI.mono)
	pill.add_child(kicker_l)
	v.add_child(pill)
	v.add_child(UI.wordmark(46))
	var tag := RichTextLabel.new()
	tag.bbcode_enabled = true
	tag.fit_content = true
	tag.custom_minimum_size = Vector2(330, 0)
	tag.add_theme_font_size_override("normal_font_size", 13)
	tag.add_theme_font_size_override("bold_font_size", 13)
	tag.add_theme_font_override("bold_font", UI.semi)
	tag.add_theme_color_override("default_color", Color("#b9c1d6"))
	tag.text = "Battle royale where [b][color=#ffffff]nobody can see you[/color][/b]. Not even the chain."
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tag)
	var plate := VBoxContainer.new()
	plate.anchor_top = 1.0
	plate.anchor_bottom = 1.0
	plate.offset_left = 86
	plate.offset_top = -62
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(UI.label("OPERATOR", 8, UI.DIM, UI.mono))
	plate.add_child(UI.label(Game.callsign, 16, UI.GOLD, UI.mono))
	ui.add_child(plate)

func _right() -> void:
	var col := VBoxContainer.new()
	col.anchor_left = 1.0
	col.anchor_right = 1.0
	col.anchor_bottom = 1.0
	col.offset_left = -430
	col.offset_right = -14
	col.offset_top = 58
	col.offset_bottom = -12
	col.add_theme_constant_override("separation", 8)
	col.alignment = BoxContainer.ALIGNMENT_END
	ui.add_child(col)
	var play := UI.play_button("PLAY NOW", "bots fill the empty seats", _play_now)
	play.custom_minimum_size = Vector2(0, 96)
	col.add_child(play)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	for it in [["target", "PRACTICE", _practice, false], ["room", "CREATE", func(): _create(false), false], ["friends", "FRIENDS", func(): _create(true), false], ["stake", "STAKED", _staked, true]]:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 50)
		var gold: bool = it[3]
		for st in ["normal", "hover", "focus"]:
			b.add_theme_stylebox_override(st, UI.glass(12, 6, Color(UI.GOLD, 0.5) if gold else UI.LINE))
		b.add_theme_stylebox_override("pressed", UI.glass(12, 6, UI.GOLD, Color(0.1, 0.11, 0.16, 0.95)))
		var h := HBoxContainer.new()
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_theme_constant_override("separation", 6)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		var c := UI.GOLD if gold else UI.FG
		h.add_child(UI.icon(it[0], 17, c))
		h.add_child(UI.label(it[1], 11, c, UI.mono))
		b.pressed.connect(it[2])
		UI.pressable(b)
		row.add_child(b)
	var code_row := PanelContainer.new()
	code_row.add_theme_stylebox_override("panel", UI.glass(12, 0))
	col.add_child(code_row)
	var ch := HBoxContainer.new()
	code_row.add_child(ch)
	code_edit = LineEdit.new()
	code_edit.placeholder_text = "ROOM CODE"
	code_edit.max_length = 7
	code_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_edit.custom_minimum_size = Vector2(0, 42)
	code_edit.add_theme_stylebox_override("normal", UI.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 12, 14))
	code_edit.add_theme_stylebox_override("focus", UI.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 12, 14))
	code_edit.add_theme_font_size_override("font_size", 14)
	code_edit.add_theme_color_override("font_placeholder_color", Color("#4a5165"))
	ch.add_child(code_edit)
	var join := Button.new()
	join.text = "JOIN"
	join.focus_mode = Control.FOCUS_NONE
	join.custom_minimum_size = Vector2(80, 42)
	join.add_theme_font_override("font", UI.mono)
	join.add_theme_font_size_override("font_size", 12)
	join.add_theme_color_override("font_color", UI.GOLD)
	for st in ["normal", "hover", "focus", "pressed"]:
		join.add_theme_stylebox_override(st, UI.box(Color("#141826"), Color(0, 0, 0, 0), 12, 8))
	join.pressed.connect(_join_code)
	ch.add_child(join)
	var pills := HBoxContainer.new()
	pills.add_theme_constant_override("separation", 8)
	col.add_child(pills)
	open_l = _pill(pills, "OPEN ROOMS", "…", UI.FG, UI.LINE)
	live_l = _pill(pills, "NIGHTS LIVE", "…", UI.FG, UI.LINE)
	status_l = UI.label("", 11, UI.DIM, UI.mono)
	status_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(status_l)

func _pill(row: HBoxContainer, title: String, value: String, color: Color, border: Color) -> Label:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UI.glass(12, 10, border, Color(0.04, 0.047, 0.075, 0.82)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	v.add_child(UI.label(title, 8, UI.DIM, UI.mono))
	var val := UI.label(value, 14, color, UI.mono)
	v.add_child(val)
	row.add_child(p)
	return val

## live counts from the rollup, every few seconds
func _poll_rooms() -> void:
	while is_inside_tree():
		var r: Array = await Net.req("rooms", Net.PUBLIC_ROOMS + Net.PRIVATE_ROOMS + Net.STAKED_ROOMS)
		var sl: Array = await Net.req("slot", [])
		if not is_inside_tree():
			return
		if r[0] and sl[0]:
			var open := 0
			var live := 0
			var players := 0
			for room in r[1]:
				var st := int(room["status"])
				if st == 2 or st == 3:
					live += 1
				if st == 0 and not room["unlisted"] and Rooms.host_here(room, sl[1]) and Rooms.first_empty(room) >= 0:
					open += 1
				players += Rooms.humans_live(room, sl[1])
			open_l.text = str(open)
			live_l.text = str(live)
			show_rooms(r[1], sl[1])
			if false: kicker_l.text = "DEVNET · " + ("%d %s in the dark" % [live, "night" if live == 1 else "nights"] if live > 0 else ("%d open %s" % [open, "room" if open == 1 else "rooms"] if open > 0 else "every room is free"))
		else:
			open_l.text = "—"
			live_l.text = "offline"
		await get_tree().create_timer(5.0).timeout

func _go_room(res: Array) -> void:
	busy = false
	if res[0]:
		Game.room_id = res[1]
		Curtain.go("res://scenes/room.tscn")
	else:
		status_l.text = ""
		UI.toast(ui, str(res[1]))

func _play_now() -> void:
	if busy: return
	busy = true
	status_l.text = "finding a room…"
	_go_room(await Rooms.quick_play())

func _create(unlisted: bool) -> void:
	if busy: return
	busy = true
	status_l.text = "opening a room…"
	_go_room(await Rooms.create(unlisted))

func _join_code() -> void:
	var c := code_edit.text.replace("-", "").strip_edges()
	if c.length() != 6 or not c.is_valid_int():
		UI.toast(ui, "Room codes are 6 digits")
		return
	if busy: return
	busy = true
	status_l.text = "finding room %s…" % c
	_go_room(await Rooms.join_code(int(c)))

## practice: pick the map and how good the bots are, then drop in (offline, the real rules)
func _practice() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.012, 0.02, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(dim)
	var pop := PanelContainer.new()
	pop.add_theme_stylebox_override("panel", UI.glass(18, 20, Color(UI.GOLD, 0.35), Color(0.035, 0.04, 0.065, 0.97)))
	pop.set_anchors_preset(Control.PRESET_CENTER)
	pop.offset_left = -250
	pop.offset_right = 250
	pop.offset_top = -120
	pop.offset_bottom = 120
	ui.add_child(pop)
	pop.tree_exiting.connect(dim.queue_free)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pop.add_child(v)
	v.add_child(UI.label("PRACTICE · YOU VS 5 BOTS · OFFLINE", 13, UI.GOLD, UI.mono))
	var maps := HBoxContainer.new()
	v.add_child(maps)
	var bots := HBoxContainer.new()
	v.add_child(bots)
	p_maps = maps
	p_bots = bots
	_practice_refresh()
	var go := HBoxContainer.new()
	go.add_theme_constant_override("separation", 8)
	v.add_child(go)
	var cancel := UI.button("CANCEL", "ghost", 14, func(): pop.queue_free())
	go.add_child(cancel)
	var start := UI.button("DROP IN", "primary", 18, func():
		Game.practice = true
		Curtain.go("res://scenes/night.tscn"))
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.add_child(start)

func _staked() -> void:
	Curtain.go("res://scenes/stakes.tscn")

var p_maps: HBoxContainer
var p_bots: HBoxContainer
func _practice_refresh() -> void:
	_pick_row(p_maps, ["THE YARD", "THE MEADOW"], Game.map_choice, func(i): Game.map_choice = i; _practice_refresh())
	_pick_row(p_bots, ["EASY", "NORMAL", "HARD"], [1, 0, 2].find(Game.bots), func(i): Game.bots = [1, 0, 2][i]; _practice_refresh())

func _pick_row(row: HBoxContainer, labels: Array, cur: int, on: Callable) -> void:
	for c in row.get_children():
		c.queue_free()
	for i in labels.size():
		var b := UI.button(labels[i], "gold" if i == cur else "ghost", 13)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(on.bind(i))
		row.add_child(b)

## test switches arrive as user args on desktop, or as launch arguments on Android
static func _args() -> PackedStringArray:
	return OS.get_cmdline_user_args() + OS.get_cmdline_args()

# ================================================================ mobile layout (PUBG-style)

const MODES := [
	["quick", "QUICK PLAY", "Joins the busiest open room · bots fill the seats", "play"],
	["practice", "PRACTICE", "You vs 5 bots · offline · the real rules", "target"],
	["create", "CREATE ROOM", "A public room you host", "room"],
	["friends", "PLAY WITH FRIENDS", "A private room with a 6-digit code", "friends"],
	["code", "JOIN WITH CODE", "Got a code from a friend? Enter it", "lock"],
	["staked", "STAKED NIGHT", "0.01–0.05 SOL tables · devnet SOL", "stake"],
]
var mode := "quick"
var mode_title: Label
var mode_sub: Label
var mode_icon: TextureRect
var start_b: Button
const M := 24.0 # safe margin from the screen edges

func _m_top() -> void:
	# player card, top-left
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.glass(16, 10, UI.LINE, Color(0.03, 0.035, 0.055, 0.82)))
	card.position = Vector2(M, 16)
	ui.add_child(card)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	card.add_child(h)
	var badge := Control.new()
	badge.custom_minimum_size = Vector2(46, 46)
	badge.draw.connect(func():
		badge.draw_circle(Vector2(23, 23), 22, Color("#141826"))
		badge.draw_arc(Vector2(23, 23), 22, 0, TAU, 40, UI.GOLD, 2.0, true)
		badge.draw_arc(Vector2(23, 23), 9, 0, TAU, 32, UI.GOLD, 3.5, true)
		badge.draw_circle(Vector2(23, 23), 3.6, Color("#fff1c9")))
	h.add_child(badge)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(v)
	var nm := Button.new()
	nm.text = Game.callsign + "  ✎"
	nm.flat = true
	nm.focus_mode = Control.FOCUS_NONE
	nm.alignment = HORIZONTAL_ALIGNMENT_LEFT
	nm.add_theme_font_override("font", UI.display)
	nm.add_theme_font_size_override("font_size", 20)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		nm.add_theme_color_override(c, UI.FG)
	nm.pressed.connect(_rename.bind(nm))
	v.add_child(nm)
	kicker_l = UI.label("DEVNET · every room is free", 12, UI.DIM, UI.mono)
	v.add_child(kicker_l)
	# wordmark, top-centre, small
	var wm := UI.wordmark(30)
	wm.anchor_left = 0.5
	wm.anchor_right = 0.5
	wm.offset_left = -95
	wm.offset_top = 18
	ui.add_child(wm)
	# chips, top-right
	var top := HBoxContainer.new()
	top.anchor_left = 1.0
	top.anchor_right = 1.0
	top.offset_left = -600
	top.offset_right = -M
	top.offset_top = 18
	top.offset_bottom = 62
	top.alignment = BoxContainer.ALIGNMENT_END
	top.add_theme_constant_override("separation", 10)
	ui.add_child(top)
	var wallet := _top_chip("wallet", "  CONNECT WALLET" if Wallet.address == "" else "  " + Wallet.address.substr(0, 4) + "…" + Wallet.address.substr(Wallet.address.length() - 4), UI.GOLD, Color(UI.GOLD, 0.55), func(): Wallet.connect_wallet(ui))
	top.add_child(wallet)
	Wallet.changed.connect(func(addr): wallet.text = ("  " + addr.substr(0, 4) + "…" + addr.substr(addr.length() - 4)) if addr != "" else "  CONNECT WALLET")
	top.add_child(_top_chip("sound", "", UI.FG, UI.LINE, func():
		Sfx.volume = 0.0 if Sfx.volume > 0 else maxf(Settings.volume, 0.3)
		Sfx.ambience(Sfx.volume > 0)))
	top.add_child(_top_chip("settings", "", UI.FG, UI.LINE, func(): Curtain.go("res://scenes/settings.tscn")))

func _top_chip(icon_name: String, text: String, color: Color, border: Color, on: Callable) -> Button:
	var b := UI.chip(icon_name, text, color, border, on)
	b.custom_minimum_size = Vector2(46 if text == "" else 0, 44)
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_constant_override("icon_max_width", 20)
	return b

func _m_nav() -> void:
	var row := HBoxContainer.new()
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.offset_left = M
	row.offset_top = -96
	row.offset_bottom = -M
	row.add_theme_constant_override("separation", 10)
	ui.add_child(row)
	for it in [["operator", "OPERATOR", "res://scenes/operators.tscn"], ["board", "BOARD", "res://scenes/board.tscn"], ["how", "HOW", "res://scenes/how.tscn"], ["story", "STORY", "res://scenes/story.tscn"]]:
		var target: String = it[2]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(82, 72)
		for st in ["normal", "hover", "focus"]:
			b.add_theme_stylebox_override(st, UI.glass(14, 6, UI.LINE, Color(0.03, 0.035, 0.055, 0.82)))
		b.add_theme_stylebox_override("pressed", UI.glass(14, 6, UI.GOLD, Color(0.08, 0.09, 0.13, 0.95)))
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 5)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var ic := UI.icon(it[0], 26, UI.FG)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
		var l := UI.label(it[1], 11, UI.DIM, UI.mono)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		b.pressed.connect(func():
			if Settings.haptics: Input.vibrate_handheld(8)
			if target.begins_with("http"): OS.shell_open(target)
			else: Curtain.go(target))
		UI.pressable(b)
		row.add_child(b)

func _m_play() -> void:
	var col := VBoxContainer.new()
	col.anchor_left = 1.0
	col.anchor_right = 1.0
	col.anchor_top = 1.0
	col.anchor_bottom = 1.0
	col.offset_left = -400
	col.offset_right = -M
	col.offset_top = -300
	col.offset_bottom = -M
	col.alignment = BoxContainer.ALIGNMENT_END
	col.add_theme_constant_override("separation", 10)
	ui.add_child(col)
	# live counts
	var pills := HBoxContainer.new()
	pills.add_theme_constant_override("separation", 10)
	col.add_child(pills)
	open_l = _m_stat(pills, "OPEN ROOMS")
	live_l = _m_stat(pills, "NIGHTS LIVE")
	# the mode card: what START will do; tap to change
	var card := Button.new()
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(0, 74)
	for st in ["normal", "hover", "focus"]:
		card.add_theme_stylebox_override(st, UI.glass(16, 14, Color(1, 1, 1, 0.12), Color(0.03, 0.035, 0.055, 0.88)))
	card.add_theme_stylebox_override("pressed", UI.glass(16, 14, UI.GOLD, Color(0.08, 0.09, 0.13, 0.95)))
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 16
	h.offset_right = -16
	h.add_theme_constant_override("separation", 14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(h)
	mode_icon = UI.icon("play", 30, UI.GOLD)
	mode_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(mode_icon)
	var mv := VBoxContainer.new()
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mv.add_theme_constant_override("separation", 0)
	h.add_child(mv)
	mv.add_child(UI.label("MODE", 10, UI.DIM, UI.mono))
	mode_title = UI.label("QUICK PLAY", 20, UI.FG, UI.display)
	mv.add_child(mode_title)
	mode_sub = UI.label("", 11, UI.DIM)
	mode_sub.clip_text = true
	mode_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	mv.add_child(mode_sub)
	mv.clip_contents = true
	var chev := UI.label("CHANGE ›", 12, UI.GOLD, UI.mono)
	chev.custom_minimum_size = Vector2(78, 0)
	chev.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	chev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(chev)
	card.pressed.connect(_mode_sheet)
	UI.pressable(card)
	col.add_child(card)
	start_b = UI.play_button("START", "", _start)
	start_b.custom_minimum_size = Vector2(0, 96)
	(start_b.get_child(0).get_child(0) as Label).add_theme_font_size_override("font_size", 36)
	col.add_child(start_b)
	status_l = UI.label("", 12, UI.DIM, UI.mono)
	status_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(status_l)
	_set_mode(mode)

func _m_stat(row: HBoxContainer, title: String) -> Label:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UI.glass(12, 12, UI.LINE, Color(0.03, 0.035, 0.055, 0.78)))
	var h := HBoxContainer.new()
	p.add_child(h)
	var t := UI.label(title, 11, UI.DIM, UI.mono)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	var v := UI.label("…", 18, UI.FG, UI.display)
	h.add_child(v)
	row.add_child(p)
	return v

func _set_mode(m: String) -> void:
	mode = m
	for it in MODES:
		if it[0] == m:
			mode_title.text = it[1]
			mode_sub.text = it[2]
			mode_icon.texture = load("res://assets/icons/%s.svg" % it[3])
	var sub := start_b.get_child(0).get_child(1) as Label
	sub.text = {"quick": "drop into a night", "practice": "offline vs bots", "create": "open your room", "friends": "get a code to share", "code": "enter the code", "staked": "pick a table"}[m]

func _start() -> void:
	match mode:
		"quick": _play_now()
		"practice": _practice()
		"create": _create(false)
		"friends": _create(true)
		"staked": _staked()
		"code": _code_sheet()

## the mode list, as a sheet sliding over the lobby
func _mode_sheet() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.012, 0.02, 0.8)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(dim)
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", UI.glass(20, 18, Color(1, 1, 1, 0.12), Color(0.035, 0.04, 0.065, 0.98)))
	sheet.anchor_left = 1.0
	sheet.anchor_right = 1.0
	sheet.anchor_bottom = 1.0
	sheet.offset_left = -560
	sheet.offset_right = -M
	sheet.offset_top = M
	sheet.offset_bottom = -M
	ui.add_child(sheet)
	var close := func():
		dim.queue_free()
		sheet.queue_free()
	dim.gui_input.connect(func(e):
		if (e is InputEventScreenTouch or e is InputEventMouseButton) and not e.pressed: close.call())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	sheet.add_child(v)
	v.add_child(UI.label("CHOOSE A MODE", 13, UI.GOLD, UI.mono))
	for it in MODES:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 66)
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var sel: bool = it[0] == mode
		for st in ["normal", "hover", "focus"]:
			b.add_theme_stylebox_override(st, UI.glass(14, 10, UI.GOLD if sel else UI.LINE, Color(1, 0.82, 0.4, 0.08) if sel else Color(1, 1, 1, 0.03)))
		b.add_theme_stylebox_override("pressed", UI.glass(14, 10, UI.GOLD, Color(1, 0.82, 0.4, 0.14)))
		var h := HBoxContainer.new()
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 16
		h.offset_right = -16
		h.add_theme_constant_override("separation", 14)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		var ic := UI.icon(it[3], 26, UI.GOLD if sel else UI.FG)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
		var tv := VBoxContainer.new()
		tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tv.add_theme_constant_override("separation", 0)
		h.add_child(tv)
		tv.add_child(UI.label(it[1], 17, UI.GOLD if sel else UI.FG, UI.display))
		tv.add_child(UI.label(it[2], 12, UI.DIM))
		var id: String = it[0]
		b.pressed.connect(func():
			if Settings.haptics: Input.vibrate_handheld(8)
			_set_mode(id)
			close.call())
		UI.pressable(b)
		v.add_child(b)

## join with a code: a big number field and JOIN
## join a friend's room: six digit boxes (like a one-time code), paste, joins when all six are in
func _code_sheet() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.012, 0.02, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.offset_bottom = -180 # sit above the phone keyboard
	dim.add_child(cc)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(560, 0)
	var sb := UI.glass(20, 26, Color(UI.GOLD, 0.4), Color(0.035, 0.04, 0.065, 0.98))
	sb.border_width_top = 3
	p.add_theme_stylebox_override("panel", sb)
	cc.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	v.add_child(top)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UI.box(Color(1, 0.82, 0.4, 0.14), Color(1, 0.82, 0.4, 0.5), 26, 12))
	badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	badge.add_child(UI.icon("friends", 26, UI.GOLD))
	top.add_child(badge)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 2)
	tv.add_child(UI.label("JOIN A FRIEND", 11, UI.GOLD, UI.mono))
	tv.add_child(UI.label("Enter the room code", 24, UI.FG, UI.display))
	tv.add_child(UI.label("Your friend sees it at the top of their room.", 13, UI.DIM, UI.body))
	top.add_child(tv)
	# the six boxes, with an invisible input on top that takes the typing
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 74)
	v.add_child(holder)
	var boxes := HBoxContainer.new()
	boxes.set_anchors_preset(Control.PRESET_FULL_RECT)
	boxes.alignment = BoxContainer.ALIGNMENT_CENTER
	boxes.add_theme_constant_override("separation", 8)
	boxes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(boxes)
	var cells := []
	for i in 6:
		if i == 3:
			var dash := UI.label("–", 26, UI.DIM, UI.display)
			dash.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			boxes.add_child(dash)
		var l := Label.new()
		l.custom_minimum_size = Vector2(62, 74)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", UI.display)
		l.add_theme_font_size_override("font_size", 36)
		l.add_theme_color_override("font_color", UI.FG)
		boxes.add_child(l)
		cells.append(l)
	code_edit = LineEdit.new()
	code_edit.max_length = 6
	code_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	code_edit.set_anchors_preset(Control.PRESET_FULL_RECT)
	code_edit.modulate.a = 0.0
	code_edit.caret_blink = false
	holder.add_child(code_edit)
	var status := UI.label("", 12, UI.DIM, UI.mono)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(status)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var close := func():
		dim.queue_free()
	var cancel := UI.button("CANCEL", "ghost", 15, close)
	cancel.custom_minimum_size = Vector2(140, 56)
	row.add_child(cancel)
	var paste := UI.button("PASTE", "gold", 15, func():
		var t := DisplayServer.clipboard_get()
		var d := ""
		for ch in t:
			if ch >= "0" and ch <= "9":
				d += ch
		code_edit.text = d.substr(0, 6)
		code_edit.text_changed.emit(code_edit.text))
	paste.custom_minimum_size = Vector2(130, 56)
	row.add_child(paste)
	var join := UI.button("JOIN ROOM", "primary", 16, func():
		dim.queue_free()
		_join_code())
	join.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join.custom_minimum_size = Vector2(0, 56)
	row.add_child(join)
	var paint := func(txt: String):
		var digits := ""
		for ch in txt:
			if ch >= "0" and ch <= "9":
				digits += ch
		if digits != txt:
			code_edit.text = digits
			code_edit.caret_column = digits.length()
		for i in 6:
			var l: Label = cells[i]
			var filled := i < digits.length()
			var current := i == digits.length()
			l.text = digits[i] if filled else ""
			var st := UI.box(Color(1, 0.82, 0.4, 0.08) if filled else Color(1, 1, 1, 0.03), UI.GOLD if current else (Color(UI.GOLD, 0.5) if filled else Color(1, 1, 1, 0.14)), 12, 0)
			st.set_border_width_all(2 if current else 1)
			l.add_theme_stylebox_override("normal", st)
		join.disabled = digits.length() != 6
		status.text = "" if digits.length() < 6 else "JOINING…"
		if digits.length() == 6:
			# all six in: go
			(func():
				await get_tree().create_timer(0.25).timeout
				if is_instance_valid(dim):
					dim.queue_free()
					_join_code()).call()
	code_edit.text_changed.connect(paint)
	paint.call("")
	code_edit.grab_focus()
	p.scale = Vector2(0.94, 0.94)
	p.pivot_offset = Vector2(280, 120)
	var tw := create_tween()
	tw.tween_property(p, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _dust() -> void:
	var p := GPUParticles3D.new()
	p.amount = 36
	p.lifetime = 9.0
	p.preprocess = 9.0
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(2.2, 1.2, 2.2)
	m.gravity = Vector3(0, -0.02, 0)
	m.initial_velocity_min = 0.02
	m.initial_velocity_max = 0.08
	m.direction = Vector3(0.3, 0.2, 0.1)
	m.spread = 180
	m.scale_min = 0.5
	m.scale_max = 1.2
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.012, 0.012)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.albedo_color = Color(1, 0.9, 0.7, 0.35)
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = qm
	p.draw_pass_1 = q
	p.position = stand + Vector3(0, 1.8, 0)
	add_child(p)

# ================================================================ lobby v3: the web's content, one-thumb reach

func _pedestal() -> void:
	var plate := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.7
	cyl.bottom_radius = 0.78
	cyl.height = 0.1
	plate.mesh = cyl
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color("#11141c")
	pm.metallic = 0.7
	pm.roughness = 0.3
	plate.material_override = pm
	plate.position.y = -0.05
	add_child(plate)
	var ring := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.7
	t.outer_radius = 0.75
	t.rings = 48
	ring.mesh = t
	ring.scale = Vector3(1, 0.2, 1)
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(1, 0.82, 0.4, 0.95)
	ring.material_override = rm
	ring.position.y = 0.0
	add_child(ring)
	# the spotlight's visible cone from above (the web's hero stage)
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 1.25
	cm.height = 4.2
	cm.cap_top = false
	cm.cap_bottom = false
	cone.mesh = cm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://scripts/beam.gdshader")
	cone.material_override = sm
	cone.position.y = 2.1
	cone.rotation_degrees = Vector3(180, 0, 0)
	cone.free()
	var top := SpotLight3D.new()
	top.position = Vector3(0, 4.4, 0.3)
	top.rotation_degrees = Vector3(-90, 0, 0)
	top.light_color = Color("#ffe2b0")
	top.light_energy = 6.0
	top.spot_angle = 18
	top.spot_range = 6
	add_child(top)

func _glass_card(title: String) -> Array:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.glass(16, 14, UI.LINE, Color(0.03, 0.035, 0.055, 0.86)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	v.add_child(UI.label(title, 11, UI.DIM, UI.mono))
	return [p, v]

func _l_top() -> void:
	var bar := HBoxContainer.new()
	bar.anchor_right = 1.0
	bar.offset_left = M
	bar.offset_right = -M
	bar.offset_top = 14
	bar.offset_bottom = 62
	bar.add_theme_constant_override("separation", 10)
	ui.add_child(bar)
	# player card
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.glass(14, 10, UI.LINE, Color(0.03, 0.035, 0.055, 0.86)))
	bar.add_child(card)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	card.add_child(h)
	var badge := Control.new()
	badge.custom_minimum_size = Vector2(34, 34)
	badge.draw.connect(func():
		badge.draw_arc(Vector2(17, 17), 8, 0, TAU, 32, UI.GOLD, 3.2, true)
		badge.draw_circle(Vector2(17, 17), 3.3, Color("#fff1c9")))
	h.add_child(badge)
	var nm := Button.new()
	nm.text = Game.callsign
	nm.flat = true
	nm.focus_mode = Control.FOCUS_NONE
	nm.add_theme_font_override("font", UI.display)
	nm.add_theme_font_size_override("font_size", 17)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		nm.add_theme_color_override(c, UI.FG)
	nm.pressed.connect(_rename.bind(nm))
	h.add_child(nm)
	# tabs (the web's top bar), all one tap away
	var tabs := HBoxContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 4)
	bar.add_child(tabs)
	for it in [["play", "PLAY", ""], ["operator", "OPERATOR", "res://scenes/operators.tscn"], ["board", "BOARD", "res://scenes/board.tscn"], ["how", "HOW", "res://scenes/how.tscn"], ["story", "STORY", "res://scenes/story.tscn"]]:
		var target: String = it[2]
		var on: bool = it[0] == "play"
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.text = " " + it[1]
		b.icon = load("res://assets/icons/%s.svg" % it[0])
		b.add_theme_constant_override("icon_max_width", 16)
		b.add_theme_font_override("font", UI.mono)
		b.add_theme_font_size_override("font_size", 12)
		var col := UI.GOLD if on else UI.DIM
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
			b.add_theme_color_override(c, col)
		for st in ["normal", "hover", "focus"]:
			b.add_theme_stylebox_override(st, UI.box(Color(1, 0.82, 0.4, 0.1) if on else Color(0, 0, 0, 0), Color(0, 0, 0, 0), 10, 10))
		b.add_theme_stylebox_override("pressed", UI.box(Color(1, 1, 1, 0.08), Color(0, 0, 0, 0), 10, 10))
		b.custom_minimum_size = Vector2(0, 44)
		b.pressed.connect(func():
			if target.begins_with("http"): OS.shell_open(target)
			elif target != "": Curtain.go(target))
		UI.pressable(b)
		tabs.add_child(b)
	var wallet := _top_chip("wallet", "  WALLET" if Wallet.address == "" else "  " + Wallet.address.substr(0, 4) + "…", UI.GOLD, Color(UI.GOLD, 0.55), func(): Wallet.connect_wallet(ui))
	bar.add_child(wallet)
	Wallet.changed.connect(func(addr): wallet.text = ("  " + addr.substr(0, 4) + "…") if addr != "" else "  WALLET")
	bar.add_child(_top_chip("sound", "", UI.FG, UI.LINE, func():
		Sfx.volume = 0.0 if Sfx.volume > 0 else maxf(Settings.volume, 0.3)
		Sfx.ambience(Sfx.volume > 0)))
	bar.add_child(_top_chip("settings", "", UI.FG, UI.LINE, func(): Curtain.go("res://scenes/settings.tscn")))

var rooms_v: VBoxContainer
var board_v: VBoxContainer

func _l_left() -> void:
	var col := VBoxContainer.new()
	col.offset_left = M
	col.offset_top = 76
	col.offset_right = M + 300
	col.anchor_bottom = 1.0
	col.offset_bottom = -64
	col.add_theme_constant_override("separation", 10)
	ui.add_child(col)
	kicker_l = UI.label("THE WARDEN IS WATCHING · every room is free", 11, UI.DIM, UI.mono)
	col.add_child(kicker_l)
	var rc := _glass_card("OPEN ROOMS · JOIN SOMEONE")
	col.add_child(rc[0])
	rooms_v = rc[1]
	rooms_v.add_child(UI.label("Looking for rooms…", 13, UI.DIM))
	var bc := _glass_card("TOP STAKED WINNERS")
	col.add_child(bc[0])
	board_v = bc[1]
	board_v.add_child(UI.label("Loading…", 13, UI.DIM))
	_load_board()

func _load_board() -> void:
	var r: Array = await Net.req("board", [])
	if not is_inside_tree():
		return
	for c in board_v.get_children():
		if c is Label and c.text == "Loading…":
			c.queue_free()
	if not r[0] or r[1].is_empty():
		board_v.add_child(UI.label("No staked winners yet. Be the first.", 13, UI.DIM))
		return
	var i := 0
	for e in r[1].slice(0, 3):
		i += 1
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(UI.label(["I", "II", "III"][i - 1], 14, UI.GOLD, UI.display))
		var n := UI.label(e["name"] if e["name"] != "" else e["key"].substr(0, 6), 14, UI.FG, UI.mono)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.clip_text = true
		row.add_child(n)
		row.add_child(UI.label("%dW · %.2f" % [e["wins"], float(e["earned"]) / 1e9], 12, UI.DIM, UI.mono))
		board_v.add_child(row)
	var all := UI.chip("board", " FULL LEADERBOARD ›", UI.GOLD, Color(0, 0, 0, 0), func(): Curtain.go("res://scenes/board.tscn"))
	board_v.add_child(all)

## the open-rooms card, refreshed with the room counts
func show_rooms(rooms: Array, slot: int) -> void:
	if rooms_v == null:
		return
	for c in rooms_v.get_children():
		c.queue_free()
	var open := rooms.filter(func(r): return int(r["status"]) == 0 and not r["unlisted"] and int(r["stake"]) == 0 and Rooms.host_here(r, slot) and Rooms.first_empty(r) >= 0)
	if open.is_empty():
		var l := UI.label("No one is waiting right now. Create a room: friends join with your code.", 13, UI.DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rooms_v.add_child(l)
		return
	for r in open.slice(0, 3):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var host := "Someone"
		for st in r["seats"]:
			if st["key"] == r["host"] and st["name"] != "":
				host = st["name"]
		var n := UI.label("%s's room" % host, 14, UI.FG)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.clip_text = true
		row.add_child(n)
		row.add_child(UI.label("%d/%d" % [Rooms.humans_live(r, slot), int(r["max_players"])], 12, UI.DIM, UI.mono))
		var id := int(r["id"])
		var j := UI.button("JOIN", "gold", 12, func():
			if busy: return
			busy = true
			var res: Array = await Net.send([Rooms._join_args(id, Rooms.first_empty(r), 0)])
			_go_room([true, id] if res[0] else [false, "Couldn't join: " + str(res[1]).substr(0, 80)]))
		j.custom_minimum_size = Vector2(70, 38)
		row.add_child(j)
		rooms_v.add_child(row)

func _l_right() -> void:
	var col := VBoxContainer.new()
	col.anchor_left = 1.0
	col.anchor_right = 1.0
	col.offset_left = -404
	col.offset_right = -M
	col.offset_top = 76
	col.anchor_bottom = 1.0
	col.offset_bottom = -64
	col.alignment = BoxContainer.ALIGNMENT_END
	col.add_theme_constant_override("separation", 10)
	ui.add_child(col)
	var play := UI.play_button("PLAY NOW", "opens a room · bots fill the empty seats", _play_now)
	play.custom_minimum_size = Vector2(0, 100)
	(play.get_child(0).get_child(0) as Label).add_theme_font_size_override("font_size", 34)
	col.add_child(play)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	col.add_child(grid)
	for it in [["target", "PRACTICE", "offline vs bots", _practice, false], ["room", "CREATE ROOM", "public · you host", func(): _create(false), false], ["friends", "WITH FRIENDS", "private · share a code", func(): _create(true), false], ["stake", "STAKED NIGHT", "0.01–0.05 SOL · devnet", _staked, true]]:
		grid.add_child(_tile(it[0], it[1], it[2], it[3], it[4]))
	var code_row := PanelContainer.new()
	code_row.add_theme_stylebox_override("panel", UI.glass(14, 0, UI.LINE, Color(0.03, 0.035, 0.055, 0.88)))
	col.add_child(code_row)
	var ch := HBoxContainer.new()
	code_row.add_child(ch)
	var lbl := UI.label("  GOT A CODE?", 11, UI.DIM, UI.mono)
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ch.add_child(lbl)
	code_edit = LineEdit.new()
	code_edit.placeholder_text = "123456"
	code_edit.max_length = 7
	code_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_edit.custom_minimum_size = Vector2(0, 50)
	code_edit.add_theme_stylebox_override("normal", UI.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 12, 12))
	code_edit.add_theme_stylebox_override("focus", UI.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 12, 12))
	code_edit.add_theme_font_override("font", UI.display)
	code_edit.add_theme_font_size_override("font_size", 20)
	code_edit.add_theme_color_override("font_placeholder_color", Color("#3a4054"))
	ch.add_child(code_edit)
	var join := UI.button("JOIN ›", "gold", 14, _join_code)
	join.custom_minimum_size = Vector2(96, 50)
	ch.add_child(join)
	status_l = UI.label("", 12, UI.DIM, UI.mono)
	status_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(status_l)
	open_l = Label.new()
	live_l = Label.new()

func _tile(icon_name: String, title: String, sub: String, on: Callable, gold: bool) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 62)
	for st in ["normal", "hover", "focus"]:
		b.add_theme_stylebox_override(st, UI.glass(14, 10, Color(UI.GOLD, 0.5) if gold else UI.LINE, Color(0.03, 0.035, 0.055, 0.88)))
	b.add_theme_stylebox_override("pressed", UI.glass(14, 10, UI.GOLD, Color(0.08, 0.09, 0.13, 0.95)))
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 12
	h.offset_right = -8
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var c := UI.GOLD if gold else UI.FG
	var ic := UI.icon(icon_name, 24, c)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	v.add_child(UI.label(title, 14, c, UI.display))
	v.add_child(UI.label(sub, 10, UI.DIM, UI.mono))
	b.pressed.connect(func():
		if Settings.haptics: Input.vibrate_handheld(8)
		on.call())
	UI.pressable(b)
	return b

## the web's feature strip along the bottom
func _l_strip() -> void:
	var strip := HBoxContainer.new()
	strip.anchor_top = 1.0
	strip.anchor_bottom = 1.0
	strip.anchor_right = 1.0
	strip.offset_left = M
	strip.offset_right = -M
	strip.offset_top = -52
	strip.offset_bottom = -12
	strip.add_theme_constant_override("separation", 10)
	ui.add_child(strip)
	for f in [["lock", "Sealed positions", "only your view leaves the TEE"], ["play", "20 ticks a second", "on-chain, no game server"], ["target", "VRF loot & zone", "nobody can rig the night"], ["how", "Lights-on replay", "every move revealed after"]]:
		var h := HBoxContainer.new()
		h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_theme_constant_override("separation", 8)
		var ic := UI.icon(f[0], 18, UI.GOLD)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.add_child(UI.label(f[1], 12, UI.FG, UI.semi))
		v.add_child(UI.label(f[2], 10, UI.DIM, UI.mono))
		h.add_child(v)
		strip.add_child(h)

# ================================================================ lobby v4: a mobile shooter's lobby

## a slanted panel style (COD-style parallelograms)
func _slant(bg: Color, edge: Color, radius := 6, skew := 0.18, pad := 14) -> StyleBoxFlat:
	var sb := UI.box(bg, edge, radius, pad)
	sb.skew = Vector2(skew, 0)
	sb.set_border_width_all(1 if edge.a > 0 else 0)
	return sb

var enter_nodes: Array = [] # [node, from_x]

func _g_profile() -> void:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _slant(Color(0.03, 0.035, 0.055, 0.85), Color(1, 1, 1, 0.1), 6, 0.18, 12))
	box.position = Vector2(M + 6, 16)
	ui.add_child(box)
	enter_nodes.append([box, -400])
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	box.add_child(h)
	var lv := 1 + Game.nights / 5
	var xp := float(Game.nights % 5) / 5.0
	var badge := Control.new()
	badge.custom_minimum_size = Vector2(48, 48)
	badge.draw.connect(func():
		var c := Vector2(24, 24)
		var pts := PackedVector2Array()
		for i in 6:
			var a := PI / 6 + i * TAU / 6
			pts.append(c + Vector2(cos(a), sin(a)) * 23)
		badge.draw_colored_polygon(pts, Color("#141826"))
		pts.append(pts[0])
		badge.draw_polyline(pts, UI.GOLD, 2.0, true)
		var t := str(lv)
		var w := UI.display.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		badge.draw_string(UI.display, c + Vector2(-w / 2, 7), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UI.GOLD))
	h.add_child(badge)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(v)
	var nm := Button.new()
	nm.text = Game.callsign
	nm.flat = true
	nm.focus_mode = Control.FOCUS_NONE
	nm.alignment = HORIZONTAL_ALIGNMENT_LEFT
	nm.add_theme_font_override("font", UI.display)
	nm.add_theme_font_size_override("font_size", 22)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		nm.add_theme_color_override(c, UI.FG)
	nm.pressed.connect(_rename.bind(nm))
	v.add_child(nm)
	var xpbar := Panel.new()
	xpbar.custom_minimum_size = Vector2(170, 5)
	xpbar.add_theme_stylebox_override("panel", UI.box(Color(1, 1, 1, 0.12), Color(0, 0, 0, 0), 2, 0))
	v.add_child(xpbar)
	var fill := ColorRect.new()
	fill.color = UI.GOLD
	fill.anchor_bottom = 1.0
	fill.anchor_right = maxf(0.04, xp)
	xpbar.add_child(fill)
	kicker_l = UI.label("LV %d · %d NIGHTS · DEVNET" % [lv, Game.nights], 11, UI.DIM, UI.mono)
	v.add_child(kicker_l)

## the menu down the left: full-bleed picture tiles with one bold word, like a shooter's lobby
func _g_menu() -> void:
	var col := VBoxContainer.new()
	col.position = Vector2(M, 118)
	col.add_theme_constant_override("separation", 8)
	ui.add_child(col)
	var op_key: String = ["heraklios", "arissa", "ganfaul", "maria", "medea", "vampire"][Game.operator % 6]
	var i := 0
	for it in [["OPERATOR", "res://assets/menu/op_%s.jpg" % op_key, "res://scenes/operators.tscn"],
			["LEADERBOARD", "res://assets/menu/board.jpg", "res://scenes/board.tscn"],
			["HOW TO PLAY", "res://assets/menu/how.jpg", "res://scenes/how.tscn"],
			["STORY", "res://assets/menu/story.jpg", "res://scenes/story.tscn"]]:
		var target: String = it[2]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(286, 70)
		b.clip_contents = true
		var nb := StyleBoxFlat.new()
		nb.bg_color = Color(0.03, 0.035, 0.055, 1)
		nb.skew = Vector2(0.12, 0)
		var pb := nb.duplicate()
		pb.border_width_left = 4
		pb.border_color = UI.GOLD
		for k in ["normal", "hover", "focus"]:
			b.add_theme_stylebox_override(k, nb)
		b.add_theme_stylebox_override("pressed", pb)
		var pic := TextureRect.new()
		pic.texture = load(it[1])
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.modulate = Color(0.85, 0.85, 0.9)
		b.add_child(pic)
		# darken toward the label side only
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(0.01, 0.012, 0.02, 0.92), Color(0.01, 0.012, 0.02, 0.0)])
		g.offsets = PackedFloat32Array([0.0, 0.75])
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_to = Vector2(1, 0)
		var shade := TextureRect.new()
		shade.texture = gt
		shade.stretch_mode = TextureRect.STRETCH_SCALE
		shade.set_anchors_preset(Control.PRESET_FULL_RECT)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(shade)
		var l := UI.label(it[0], 21, UI.FG, UI.display)
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.offset_left = 22
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("shadow_offset_y", 2)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
		var line := ColorRect.new()
		line.color = Color(1, 1, 1, 0.08)
		line.anchor_top = 1.0
		line.anchor_bottom = 1.0
		line.anchor_right = 1.0
		line.offset_top = -1
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(line)
		b.pressed.connect(func():
			if Settings.haptics: Input.vibrate_handheld(8)
			if target.begins_with("http"): OS.shell_open(target)
			else: Curtain.go(target))
		UI.pressable(b)
		col.add_child(b)
		enter_nodes.append([b, -340 - i * 40])
		i += 1

## right: the mode tabs and a huge slanted PLAY
func _g_play() -> void:
	var col := VBoxContainer.new()
	col.anchor_left = 1.0
	col.anchor_right = 1.0
	col.anchor_top = 1.0
	col.anchor_bottom = 1.0
	col.offset_left = -440
	col.offset_right = -M - 8
	col.offset_top = -330
	col.offset_bottom = -M
	col.alignment = BoxContainer.ALIGNMENT_END
	col.add_theme_constant_override("separation", 10)
	ui.add_child(col)
	enter_nodes.append([col, 500])
	var live := HBoxContainer.new()
	live.alignment = BoxContainer.ALIGNMENT_END
	live.add_theme_constant_override("separation", 8)
	col.add_child(live)
	var dot := UI.label("●", 12, Color("#4dff9a"), UI.mono)
	live.add_child(dot)
	open_l = UI.label("0", 13, UI.FG, UI.mono)
	live.add_child(open_l)
	live.add_child(UI.label("OPEN ROOMS  ·", 12, UI.DIM, UI.mono))
	live_l = UI.label("0", 13, UI.FG, UI.mono)
	live.add_child(live_l)
	live.add_child(UI.label("NIGHTS LIVE", 12, UI.DIM, UI.mono))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	col.add_child(tabs)
	mode_btns.clear()
	for it in [["quick", "QUICK", "play"], ["practice", "PRACTICE", "target"], ["create", "CREATE", "room"], ["friends", "FRIENDS", "friends"], ["staked", "STAKED", "stake"]]:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 66)
		var mv := VBoxContainer.new()
		mv.set_anchors_preset(Control.PRESET_FULL_RECT)
		mv.alignment = BoxContainer.ALIGNMENT_CENTER
		mv.add_theme_constant_override("separation", 4)
		mv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(mv)
		var mi := UI.icon(it[2], 22, UI.FG)
		mi.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		mv.add_child(mi)
		var ml := UI.label(it[1], 11, UI.FG, UI.display)
		ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mv.add_child(ml)
		mode_parts[it[0]] = [mi, ml]
		var id: String = it[0]
		b.pressed.connect(func():
			if Settings.haptics: Input.vibrate_handheld(8)
			_pick_mode(id))
		UI.pressable(b)
		tabs.add_child(b)
		mode_btns[id] = b
	big_play = Button.new()
	big_play.focus_mode = Control.FOCUS_NONE
	big_play.custom_minimum_size = Vector2(0, 112)
	var st := StyleBoxFlat.new()
	st.bg_color = Color("#ffcf52")
	st.skew = Vector2(0.16, 0)
	st.set_corner_radius_all(8)
	st.border_width_bottom = 5
	st.border_color = Color("#b8861f")
	st.anti_aliasing = true
	for k in ["normal", "hover", "focus"]:
		big_play.add_theme_stylebox_override(k, st)
	var pr := st.duplicate()
	pr.bg_color = Color("#ffe08a")
	big_play.add_theme_stylebox_override("pressed", pr)
	var pv := VBoxContainer.new()
	pv.set_anchors_preset(Control.PRESET_FULL_RECT)
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	pv.add_theme_constant_override("separation", 0)
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	big_play.add_child(pv)
	play_title = UI.label("PLAY", 46, Color("#141006"), UI.display)
	play_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(play_title)
	play_sub = UI.label("", 11, Color(0.08, 0.06, 0.02, 0.75), UI.mono)
	play_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(play_sub)
	big_play.pressed.connect(func():
		if Settings.haptics: Input.vibrate_handheld(16)
		if g_mode == "quick": _play_now()
		elif g_mode == "practice": _practice()
		elif g_mode == "create": _create(false)
		elif g_mode == "friends": _create(true)
		elif g_mode == "staked": _staked())
	UI.pressable(big_play)
	col.add_child(big_play)
	var code := Button.new()
	code.focus_mode = Control.FOCUS_NONE
	code.text = "HAVE A ROOM CODE?  JOIN ›"
	code.add_theme_font_override("font", UI.mono)
	code.add_theme_font_size_override("font_size", 13)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		code.add_theme_color_override(c, UI.GOLD)
	for k in ["normal", "hover", "focus", "pressed"]:
		code.add_theme_stylebox_override(k, _slant(Color(0.03, 0.035, 0.055, 0.82), Color(UI.GOLD, 0.35), 6, 0.16, 10))
	code.custom_minimum_size = Vector2(0, 44)
	code.pressed.connect(_code_sheet)
	UI.pressable(code)
	col.add_child(code)
	status_l = UI.label("", 12, UI.DIM, UI.mono)
	status_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(status_l)
	_pick_mode("quick")
	# PLAY breathes a little, like a mobile game's main button
	var pulse := create_tween().set_loops()
	pulse.tween_property(big_play, "modulate", Color(1.08, 1.06, 1.0), 0.9).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(big_play, "modulate", Color(1, 1, 1), 0.9).set_trans(Tween.TRANS_SINE)

var mode_btns := {}
var mode_parts := {}
var big_play: Button
var play_title: Label
var play_sub: Label
var g_mode := "quick"
const PLAY_SUBS := {"quick": "DROP INTO A NIGHT · BOTS FILL THE SEATS", "practice": "OFFLINE · YOU VS 5 BOTS", "create": "OPEN A PUBLIC ROOM · YOU HOST", "friends": "PRIVATE ROOM · SHARE THE CODE", "staked": "0.01–0.05 SOL TABLES · DEVNET"}

func _pick_mode(id: String) -> void:
	g_mode = id
	for k in mode_btns:
		var b: Button = mode_btns[k]
		var on: bool = k == id
		var sb := UI.box(Color(1, 0.82, 0.4, 0.95) if on else Color(0.03, 0.035, 0.055, 0.88), UI.GOLD if on else Color(1, 1, 1, 0.1), 12, 4)
		sb.set_border_width_all(1)
		for st in ["normal", "hover", "focus", "pressed"]:
			b.add_theme_stylebox_override(st, sb)
		var ink := Color("#141006") if on else UI.FG
		(mode_parts[k][0] as Control).modulate = ink if on else Color(1, 1, 1)
		(mode_parts[k][1] as Label).add_theme_color_override("font_color", ink)
	play_title.text = "PLAY" if id in ["quick", "practice"] else ("CREATE" if id in ["create", "friends"] else "STAKE")
	play_sub.text = PLAY_SUBS[id]

## top-right: wallet, sound, settings
func _g_corner() -> void:
	var top := HBoxContainer.new()
	top.anchor_left = 1.0
	top.anchor_right = 1.0
	top.offset_left = -560
	top.offset_right = -M
	top.offset_top = 18
	top.offset_bottom = 64
	top.alignment = BoxContainer.ALIGNMENT_END
	top.add_theme_constant_override("separation", 10)
	ui.add_child(top)
	enter_nodes.append([top, 400])
	var wallet := _top_chip("wallet", "  CONNECT WALLET" if Wallet.address == "" else "  " + Wallet.address.substr(0, 4) + "…" + Wallet.address.substr(Wallet.address.length() - 4), UI.GOLD, Color(UI.GOLD, 0.55), func(): Wallet.connect_wallet(ui))
	wallet.add_theme_stylebox_override("normal", _slant(Color(0.03, 0.035, 0.055, 0.85), Color(UI.GOLD, 0.55), 6, 0.16, 14))
	top.add_child(wallet)
	Wallet.changed.connect(func(addr): wallet.text = ("  " + addr.substr(0, 4) + "…" + addr.substr(addr.length() - 4)) if addr != "" else "  CONNECT WALLET")
	for it in [["sound", func():
			Sfx.volume = 0.0 if Sfx.volume > 0 else maxf(Settings.volume, 0.3)
			Sfx.ambience(Sfx.volume > 0)], ["settings", func(): Curtain.go("res://scenes/settings.tscn")]]:
		var b := _top_chip(it[0], "", UI.FG, UI.LINE, it[1])
		b.add_theme_stylebox_override("normal", _slant(Color(0.03, 0.035, 0.055, 0.85), Color(1, 1, 1, 0.12), 6, 0.16, 12))
		top.add_child(b)

## everything slides in from its side when you arrive
func _g_enter() -> void:
	await get_tree().process_frame
	var i := 0
	for e in enter_nodes:
		var n: Control = e[0]
		var dx: float = e[1]
		var x := n.position.x
		n.position.x = x + dx
		n.modulate.a = 0
		var t := create_tween().set_parallel()
		t.tween_property(n, "position:x", x, 0.45).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT).set_delay(0.04 * i)
		t.tween_property(n, "modulate:a", 1.0, 0.3).set_delay(0.04 * i)
		i += 1

# ---------------------------------------------------------------- drag the operator round
var op_spin := 0.0
var op_fling := 0.0

var tap_at := Vector2.ZERO
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventScreenDrag or (e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		var d: float = e.relative.x * 0.012
		op_spin += d
		op_fling = d / maxf(get_process_delta_time(), 0.008)
	elif (e is InputEventScreenTouch and e.pressed) or (e is InputEventMouseButton and e.pressed):
		op_fling = 0.0
		tap_at = e.position
	elif ((e is InputEventScreenTouch and not e.pressed) or (e is InputEventMouseButton and not e.pressed)) and e.position.distance_to(tap_at) < 18 and op:
		# a tap on your operator: the emote wheel
		var feet := cam.unproject_position(op.global_position)
		var head := cam.unproject_position(op.global_position + Vector3(0, 1.9, 0))
		var w := absf(feet.y - head.y) * 0.35
		if Rect2(head.x - w, head.y, w * 2, feet.y - head.y).has_point(e.position):
			EmoteWheel.open(ui, Game.operator, func(i): op.emote(i), (feet + head) / 2)

func _physics_process(dt: float) -> void:
	if absf(op_fling) > 0.01:
		op_spin += op_fling * dt
		op_fling = lerpf(op_fling, 0.0, clampf(dt * 4.0, 0, 1))
	if op:
		op.rotation.y = PI + 0.55 + op_spin
