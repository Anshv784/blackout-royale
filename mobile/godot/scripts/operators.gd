## The operator screen, everything the web's Character page has (app/src/ui/Characters.tsx),
## laid out for a phone held sideways:
##   OPERATOR  pick the operator, outfit tone and signature emote; choose the gun you carry;
##             your service record.
##   GUNSMITH  the armory (8 guns with their numbers), the gun finish and a skin per gun
##             (28 live shader skins in three groups, legends with their lore).
## The model stands in the middle (drag to turn). Everything saves on this phone and travels
## with your seat, so the whole table sees it.
extends Node3D

const Soldier := preload("res://scripts/soldier.gd")
const ROSTER := [
	["heraklios", "TITAN", "heavy armour · officer"],
	["arissa", "VIPER", "scout · light on her feet"],
	["ganfaul", "GRIM", "scarred · relentless"],
	["maria", "ECHO", "ranger · patient"],
	["medea", "VEIL", "duelist · cold-blooded"],
	["vampire", "NOX", "night stalker"],
]
const GUN_FILES := ["pistol", "smg", "shotgun", "rifle", "sniper", "rifle", "lmg", "crossbow"]
const M := 28
const PANEL_W := 490

var mode := "operator"
var tab := "operator"
var skin_group := "classic"
var weapon := 3 # the gun on the bench / in your hands

var op: Node3D
var gun_holder: Node3D
var cam: Camera3D
var t := 0.0
var spin := 0.0
var gun_spin := 0.0

var ui: Control
var kicker_l: Label
var name_l: Label
var sub_l: Label
var left_box: VBoxContainer
var tabs_row: HBoxContainer
var body: VBoxContainer
var footer: VBoxContainer
var mode_btns := {}
var enter_nodes: Array = []
var stand_parts: Array = [] # the plate and ring: only under the operator, not under a gun

func _ready() -> void:
	weapon = Game.gun
	_stage()
	_ui()
	_set_mode("operator")
	_enter()
	if "--shot" in OS.get_cmdline_user_args():
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--mode="):
				_set_mode(a.substr(7))
			if a.begins_with("--op="):
				Game.operator = int(a.substr(5))
				_spawn_op()
				_render()
			if a.begins_with("--gun="):
				Game.gun = int(a.substr(6))
				op.set_gun(Game.gun)
			if a.begins_with("--curl="):
				op.curl.boost = float(a.substr(7))
			if a.begins_with("--yaw="):
				spin = float(a.substr(6))
				op.rotation.y = PI + 0.45 + spin
			if a.begins_with("--skin="):
				Game.skins[weapon] = int(a.substr(7))
				_spawn_gun()
			if a.begins_with("--tab="):
				_set_tab(a.substr(6))
		await get_tree().create_timer(3.0).timeout
		get_viewport().get_texture().get_image().save_png("user://op.png")
		get_tree().quit()

# ------------------------------------------------------------------ stage

func _stage() -> void:
	var bgl := CanvasLayer.new()
	bgl.layer = -1
	add_child(bgl)
	var v := VideoStreamPlayer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE # touches go through to the operator (drag to turn)
	v.stream = load("res://assets/video/lobby_loop.ogv")
	v.autoplay = true
	v.expand = true
	v.loop = true
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.modulate = Color(0.5, 0.5, 0.58)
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
	cam = Camera3D.new()
	cam.fov = 30
	add_child(cam)
	var key := SpotLight3D.new()
	key.position = Vector3(0.6, 4.4, 2.2)
	key.light_color = Color("#ffdcaa")
	key.light_energy = 10.0
	key.spot_angle = 26
	key.spot_range = 10
	add_child(key)
	key.look_at(Vector3(0, 0.9, 0))
	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.4, 2.0, -1.4)
	rim.light_color = Color("#8a7dff")
	rim.light_energy = 2.5
	rim.omni_range = 5
	add_child(rim)
	# the gun bench: a warm key and a cool fill, like the web's GunStage
	var gk := DirectionalLight3D.new()
	gk.light_color = Color("#fff2e0")
	gk.light_energy = 1.4
	gk.rotation_degrees = Vector3(-40, 30, 0)
	add_child(gk)
	var gf := OmniLight3D.new()
	gf.position = Vector3(-1.5, 1.6, 1.8)
	gf.light_color = Color("#9fb8ff")
	gf.light_energy = 1.6
	gf.omni_range = 6
	add_child(gf)
	# the stand
	var plate := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.75
	cyl.bottom_radius = 0.82
	cyl.height = 0.1
	plate.mesh = cyl
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color("#10131b")
	pm.metallic = 0.7
	pm.roughness = 0.3
	plate.material_override = pm
	plate.position.y = -0.05
	add_child(plate)
	stand_parts.append(plate)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.75
	tm.outer_radius = 0.8
	tm.rings = 48
	ring.mesh = tm
	ring.scale = Vector3(1, 0.2, 1)
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(1, 0.82, 0.4)
	ring.material_override = rm
	add_child(ring)
	stand_parts.append(ring)
	gun_holder = Node3D.new()
	gun_holder.position = Vector3(0, 1.15, 0)
	add_child(gun_holder)
	_spawn_op()

func _spawn_op() -> void:
	if op:
		op.queue_free()
	op = Node3D.new()
	op.set_script(Soldier)
	add_child(op)
	op.setup(Game.operator, Game.outfit)
	op.glow = 1.0
	op.set_look(Game.finish, Game.skins)
	op.set_gun(Game.gun)
	op.rotation.y = PI + 0.45 + spin
	op.visible = mode == "operator"

## the gun on the bench, big, finish and skin on
func _spawn_gun() -> void:
	for c in gun_holder.get_children():
		c.queue_free()
	var g: Node3D = load("res://assets/models/guns/%s.glb" % GUN_FILES[weapon]).instantiate()
	var fit: Transform3D = Soldier.fit_part(g, weapon)
	var m: Dictionary = Soldier.GUN_MODELS[weapon]
	# centre the gun on the stand, every gun about the same size, a pistol a little smaller
	var k := (0.7 if weapon == 0 else 1.25) / float(m["len"])
	var mid := Vector3(float(m["rear"]) + float(m["len"]) / 2.0, float(m["y"]), 0)
	g.transform = Transform3D(Basis.from_scale(Vector3.ONE * k), -mid * k) * fit
	gun_holder.add_child(g)
	Look.apply_gun(g, fit, Game.finish, Game.skins[weapon], 1.0)
	gun_holder.visible = mode == "guns"

# ------------------------------------------------------------------ ui frame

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
	for side in [[Vector2(0, 0.5), Vector2(1, 0.5), 0.4], [Vector2(1, 0.5), Vector2(0, 0.5), 0.5]]:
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
	# top: back + the two modes
	var top := HBoxContainer.new()
	top.position = Vector2(M, 16)
	top.add_theme_constant_override("separation", 12)
	ui.add_child(top)
	enter_nodes.append([top, -300])
	var back := Button.new()
	back.focus_mode = Control.FOCUS_NONE
	back.text = "‹  ROOM" if Game.room_id >= 0 else "‹  LOBBY"
	back.custom_minimum_size = Vector2(124, 50)
	back.add_theme_font_override("font", UI.display)
	back.add_theme_font_size_override("font_size", 16)
	for k in ["normal", "hover", "focus"]:
		back.add_theme_stylebox_override(k, _slant(Color(0.03, 0.035, 0.055, 0.85), Color(1, 1, 1, 0.12)))
	back.add_theme_stylebox_override("pressed", _slant(Color(1, 0.82, 0.4, 0.25), UI.GOLD))
	back.pressed.connect(func(): Curtain.go("res://scenes/room.tscn" if Game.room_id >= 0 else "res://scenes/home.tscn"))
	UI.pressable(back)
	top.add_child(back)
	for it in [["operator", "OPERATOR", "operator"], ["guns", "GUNSMITH", "target"]]:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(178, 50)
		var h := HBoxContainer.new()
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_theme_constant_override("separation", 10)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		var ic := UI.icon(it[2], 20, UI.FG)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
		var l := UI.label(it[1], 17, UI.FG, UI.display)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(l)
		var id: String = it[0]
		b.pressed.connect(func():
			if Settings.haptics: Input.vibrate_handheld(8)
			_set_mode(id))
		UI.pressable(b)
		top.add_child(b)
		mode_btns[id] = [b, ic, l]
	# left: what's on the stand
	left_box = VBoxContainer.new()
	left_box.position = Vector2(M + 4, 92)
	left_box.custom_minimum_size = Vector2(380, 0)
	left_box.add_theme_constant_override("separation", 4)
	ui.add_child(left_box)
	enter_nodes.append([left_box, -420])
	# right: the kit panel
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.glass(16, 14, UI.LINE, Color(0.03, 0.035, 0.055, 0.88)))
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -PANEL_W - M
	panel.offset_right = -M
	panel.offset_top = 16
	panel.offset_bottom = -16
	ui.add_child(panel)
	enter_nodes.append([panel, 600])
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	panel.add_child(pv)
	tabs_row = HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 6)
	pv.add_child(tabs_row)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pv.add_child(sc)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	sc.add_child(body)
	footer = VBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	pv.add_child(footer)

func _set_mode(m: String) -> void:
	mode = m
	for k in mode_btns:
		var on: bool = k == m
		var b: Button = mode_btns[k][0]
		for st in ["normal", "hover", "focus", "pressed"]:
			b.add_theme_stylebox_override(st, _slant(Color(1, 0.82, 0.4, 0.95) if on else Color(0.03, 0.035, 0.055, 0.85), UI.GOLD if on else Color(1, 1, 1, 0.12)))
		var ink := Color("#141006") if on else UI.FG
		(mode_btns[k][1] as Control).modulate = ink
		(mode_btns[k][2] as Label).add_theme_color_override("font_color", ink)
	if op:
		op.visible = m == "operator"
	if m == "guns":
		skin_group = Look.SKINS[Game.skins[weapon]][3]
		_spawn_gun()
	gun_holder.visible = m == "guns"
	for sp in stand_parts:
		sp.visible = m == "operator"
	_set_tab("operator" if m == "operator" else "armory")

func _set_tab(tb: String) -> void:
	tab = tb
	for c in tabs_row.get_children():
		c.queue_free()
	var list := [["operator", "OPERATOR"], ["outfit", "OUTFIT"], ["emote", "EMOTE"]] if mode == "operator" else [["armory", "ARMORY"], ["finish", "GUN FINISH"], ["skin", "GUN SKIN"]]
	for it in list:
		var on: bool = it[0] == tb
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.text = it[1]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 46)
		b.add_theme_font_override("font", UI.display)
		b.add_theme_font_size_override("font_size", 14)
		var sb := UI.box(Color(1, 0.82, 0.4, 0.14) if on else Color(1, 1, 1, 0.03), UI.GOLD if on else Color(1, 1, 1, 0.08), 10, 6)
		sb.set_border_width_all(1)
		for st in ["normal", "hover", "focus", "pressed"]:
			b.add_theme_stylebox_override(st, sb)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, UI.GOLD if on else UI.DIM)
		var id: String = it[0]
		b.pressed.connect(func():
			if Settings.haptics: Input.vibrate_handheld(6)
			_set_tab(id))
		UI.pressable(b)
		tabs_row.add_child(b)
	_render()

# ------------------------------------------------------------------ content

func _clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

func _render() -> void:
	_clear(body)
	_clear(footer)
	_render_left()
	match tab:
		"operator": _tab_roster()
		"outfit": _tab_outfit()
		"emote": _tab_emote()
		"armory": _tab_armory()
		"finish": _tab_finish()
		"skin": _tab_skin()

func _note(text: String) -> void:
	var l := UI.label(text, 13, UI.DIM, UI.body)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(l)

func _grid(cols: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	body.add_child(g)
	return g

## a picture tile: image (or any control) on top, a name and a note under it
func _tile(pic: Control, title: String, note: String, on: bool, h: float, pressed: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, h)
	b.clip_contents = true
	var sb := UI.box(Color(0.07, 0.08, 0.11, 0.95) if on else Color(1, 1, 1, 0.03), UI.GOLD if on else Color(1, 1, 1, 0.08), 12, 0)
	sb.set_border_width_all(2 if on else 1)
	for st in ["normal", "hover", "focus", "pressed"]:
		b.add_theme_stylebox_override(st, sb)
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.offset_left = 6
	pic.offset_right = -6
	pic.offset_top = 6
	pic.offset_bottom = -(40 if note != "" else 28)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(pic)
	var v := VBoxContainer.new()
	v.anchor_top = 1.0
	v.anchor_bottom = 1.0
	v.anchor_right = 1.0
	v.offset_top = -(40 if note != "" else 28)
	v.offset_left = 8
	v.offset_right = -8
	v.offset_bottom = -4
	v.add_theme_constant_override("separation", -2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var tl := UI.label(title, 14, UI.GOLD if on else UI.FG, UI.display)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.clip_text = true
	v.add_child(tl)
	if note != "":
		var nl := UI.label(note, 10, UI.DIM, UI.mono)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.clip_text = true
		v.add_child(nl)
	b.pressed.connect(func():
		if Settings.haptics: Input.vibrate_handheld(8)
		pressed.call())
	UI.pressable(b)
	return b

func _img(path: String, tint := Color(1, 1, 1)) -> TextureRect:
	var r := TextureRect.new()
	r.texture = load(path)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.modulate = tint
	return r

func _render_left() -> void:
	_clear(left_box)
	if mode == "operator":
		var r: Array = ROSTER[Game.operator % 6]
		_title(Game.callsign, r[1], r[2].to_upper())
		_gap(14)
		left_box.add_child(UI.label("CARRYING · TAP TO SWAP", 11, UI.DIM, UI.mono))
		var g := GridContainer.new()
		g.columns = 4
		g.add_theme_constant_override("h_separation", 8)
		g.add_theme_constant_override("v_separation", 8)
		left_box.add_child(g)
		for w in [3, 1, 2, 4, 5, 6, 7, 0]:
			var on: bool = w == Game.gun
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(88, 52)
			var sb := UI.box(Color(1, 0.82, 0.4, 0.16) if on else Color(0.03, 0.035, 0.055, 0.8), UI.GOLD if on else Color(1, 1, 1, 0.1), 10, 4)
			sb.set_border_width_all(1)
			for st in ["normal", "hover", "focus", "pressed"]:
				b.add_theme_stylebox_override(st, sb)
			var pic := _img("res://assets/guns/thumb_%d.webp" % w)
			pic.set_anchors_preset(Control.PRESET_FULL_RECT)
			pic.offset_left = 6
			pic.offset_right = -6
			pic.offset_top = 4
			pic.offset_bottom = -4
			pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(pic)
			var ww: int = w
			b.pressed.connect(func():
				if Settings.haptics: Input.vibrate_handheld(8)
				Game.gun = ww
				weapon = ww
				Game.save()
				op.set_gun(ww)
				_render_left())
			UI.pressable(b)
			g.add_child(b)
		_gap(14)
		_service_record()
	else:
		var gi: Array = Look.GUN_INFO[weapon]
		_title("GUNSMITH · " + String(gi[0]).to_upper(), Look.WEAPON_NAME[weapon], String(gi[5]))
		_gap(12)
		# the numbers, on a card, each with its value
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UI.glass(14, 14, UI.LINE, Color(0.03, 0.035, 0.055, 0.8)))
		card.custom_minimum_size = Vector2(330, 0)
		card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		left_box.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 10)
		card.add_child(cv)
		for st in [["DAMAGE", float(gi[1]), 80.0, str(gi[1])], ["FIRE RATE", 30.0 / float(gi[2]), 15.0, "%.1f/s" % (20.0 / float(gi[2]))], ["MAGAZINE", float(gi[3]), 60.0, str(gi[3])], ["RANGE", float(gi[4]), 26.0, "%d m" % int(gi[4])]]:
			var row := VBoxContainer.new()
			row.add_theme_constant_override("separation", 4)
			var top := HBoxContainer.new()
			var l := UI.label(st[0], 10, UI.DIM, UI.mono)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			top.add_child(l)
			top.add_child(UI.label(st[3], 13, UI.FG, UI.display))
			row.add_child(top)
			var track := Panel.new()
			track.custom_minimum_size = Vector2(0, 6)
			track.add_theme_stylebox_override("panel", UI.box(Color(1, 1, 1, 0.08), Color(0, 0, 0, 0), 3, 0))
			row.add_child(track)
			var fill := Panel.new()
			fill.add_theme_stylebox_override("panel", UI.box(UI.GOLD, Color(0, 0, 0, 0), 3, 0))
			fill.anchor_bottom = 1.0
			fill.anchor_right = clampf(st[1] / st[2], 0.06, 1.0)
			track.add_child(fill)
			cv.add_child(row)
		_gap(12)
		# what it's wearing, as two chips
		var chips := HBoxContainer.new()
		chips.add_theme_constant_override("separation", 8)
		left_box.add_child(chips)
		for c in [["FINISH", Look.FINISHES[Game.finish][0], Color(Look.FINISHES[Game.finish][1]) if Game.finish > 0 else Color("#8a909c")], ["SKIN", Look.SKINS[Game.skins[weapon]][1], UI.GOLD if Game.skins[weapon] > 0 else UI.DIM]]:
			var p := PanelContainer.new()
			p.add_theme_stylebox_override("panel", UI.box(Color(0.03, 0.035, 0.055, 0.8), Color(c[2], 0.5), 20, 8))
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 8)
			p.add_child(h)
			var dot := Panel.new()
			dot.custom_minimum_size = Vector2(12, 12)
			dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			dot.add_theme_stylebox_override("panel", UI.box(c[2], Color(0, 0, 0, 0), 6, 0))
			h.add_child(dot)
			h.add_child(UI.label("%s  %s" % [c[0], String(c[1]).to_upper()], 11, UI.FG, UI.mono))
			chips.add_child(p)

func _title(kicker: String, title: String, sub: String) -> void:
	kicker_l = UI.label(kicker.to_upper(), 12, UI.GOLD, UI.mono)
	left_box.add_child(kicker_l)
	name_l = UI.label(title, 64 if mode == "operator" else 54, UI.FG, UI.display)
	name_l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	name_l.add_theme_constant_override("shadow_offset_y", 4)
	left_box.add_child(name_l)
	sub_l = UI.label(sub, 13, UI.DIM, UI.mono)
	left_box.add_child(sub_l)

func _gap(h: float) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	left_box.add_child(c)

func _service_record() -> void:
	var c: Dictionary = Game.career
	var nights := int(c["nights"])
	var head := HBoxContainer.new()
	var hl := UI.label("SERVICE RECORD", 11, UI.DIM, UI.mono)
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hl)
	if nights > 0:
		head.add_child(UI.label("%d%% walked out" % roundi(100.0 * int(c["wins"]) / nights), 11, UI.GOLD, UI.mono))
	left_box.add_child(head)
	if nights == 0:
		var l := UI.label("Finish a night and it starts here: your kills, wins and best placing.", 12, UI.DIM, UI.body)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(380, 0)
		left_box.add_child(l)
		return
	var deaths := int(c["deaths"])
	var kd := ("%.2f" % (float(c["kills"]) / deaths)) if deaths > 0 else str(int(c["kills"]))
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 18)
	left_box.add_child(g)
	for s in [[str(nights), "NIGHTS"], [str(int(c["wins"])), "WINS"], [str(int(c["kills"])), "KILLS"], [kd, "K / D"], ["#%d" % int(c["best"]) if int(c["best"]) > 0 else "—", "BEST"]]:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -2)
		v.add_child(UI.label(s[0], 22, UI.FG, UI.display))
		v.add_child(UI.label(s[1], 9, UI.DIM, UI.mono))
		g.add_child(v)

# --- operator tabs

func _tab_roster() -> void:
	_note("Everyone at your table sees your operator, outfit, gun finish and skins. Saved on this phone.")
	var g := _grid(3)
	for i in ROSTER.size():
		var tint := Color(1, 1, 1) if Game.outfit == 0 else Color(1, 1, 1).lerp(Color(Look.OUTFITS[Game.outfit][1]), 0.6)
		var ii := i
		g.add_child(_tile(_img("res://assets/thumbs/%s.png" % ROSTER[i][0], tint), ROSTER[i][1], ROSTER[i][2], i == Game.operator % 6, 176, func():
			if Game.operator == ii: return
			Game.operator = ii
			Game.save()
			_spawn_op()
			_render()))

func _tab_outfit() -> void:
	_note("The tone of your operator's gear.")
	var g := _grid(3)
	var key: String = ROSTER[Game.operator % 6][0]
	for i in Look.OUTFITS.size():
		var o: Array = Look.OUTFITS[i]
		var tint := Color(1, 1, 1) if i == 0 else Color(1, 1, 1).lerp(Color(o[1]), 0.75)
		var ii := i
		g.add_child(_tile(_img("res://assets/thumbs/%s.png" % key, tint), o[0].to_upper(), o[2], i == Game.outfit, 150, func():
			Game.outfit = ii
			Game.save()
			_spawn_op()
			_render()))

func _tab_emote() -> void:
	_note("Your signature. Tap to preview it on your operator. Everyone at your table sees which one you picked.")
	var g := _grid(3)
	for i in Look.EMOTES.size():
		var e: Array = Look.EMOTES[i]
		# your own operator, caught mid-emote (rendered by tools/emote_thumbs.gd)
		var pic := _img("res://assets/emotes/%d_%d.png" % [Game.operator % 6, i])
		var ii := i
		g.add_child(_tile(pic, e[1].to_upper(), "signature" if i == Game.emote else "tap to play", i == Game.emote, 196, func():
			Game.emote = ii
			Game.save()
			op.emote(ii)
			_render()))

# --- gunsmith tabs

func _pick_weapon(w: int) -> void:
	weapon = w
	skin_group = Look.SKINS[Game.skins[w]][3]
	_spawn_gun()
	_render()

func _tab_armory() -> void:
	_note("Pick a gun to dress it. Each gun keeps its own skin; the finish colours all of them.")
	var g := _grid(2)
	for w in Look.ARMORY_ORDER:
		var on: bool = w == weapon
		var gi: Array = Look.GUN_INFO[w]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 76)
		var sb := UI.box(Color(0.07, 0.08, 0.11, 0.95) if on else Color(1, 1, 1, 0.03), UI.GOLD if on else Color(1, 1, 1, 0.08), 12, 0)
		sb.set_border_width_all(2 if on else 1)
		for st in ["normal", "hover", "focus", "pressed"]:
			b.add_theme_stylebox_override(st, sb)
		var h := HBoxContainer.new()
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 8
		h.offset_right = -10
		h.add_theme_constant_override("separation", 10)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		var pic := _img("res://assets/guns/thumb_%d.webp" % w)
		pic.custom_minimum_size = Vector2(92, 0)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(pic)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		v.add_theme_constant_override("separation", 2)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(v)
		v.add_child(UI.label(Look.WEAPON_NAME[w], 15, UI.GOLD if on else UI.FG, UI.display))
		var sk: int = Game.skins[w]
		v.add_child(UI.label(gi[0] + (" · " + Look.SKINS[sk][1] if sk > 0 else ""), 10, UI.DIM, UI.mono))
		var track := Panel.new()
		track.custom_minimum_size = Vector2(0, 4)
		track.add_theme_stylebox_override("panel", UI.box(Color(1, 1, 1, 0.1), Color(0, 0, 0, 0), 2, 0))
		v.add_child(track)
		var fill := Panel.new()
		fill.add_theme_stylebox_override("panel", UI.box(UI.GOLD, Color(0, 0, 0, 0), 2, 0))
		fill.anchor_bottom = 1.0
		fill.anchor_right = clampf(float(gi[1]) / 80.0, 0.06, 1.0)
		track.add_child(fill)
		var ww: int = w
		b.pressed.connect(func():
			if Settings.haptics: Input.vibrate_handheld(8)
			_pick_weapon(ww))
		UI.pressable(b)
		g.add_child(b)

func _tab_finish() -> void:
	_note("The colour of your guns' metal.")
	var g := _grid(3)
	for i in Look.FINISHES.size():
		var f: Array = Look.FINISHES[i]
		var tint := Color("#c8ccd4") if i == 0 else Color(1, 1, 1).lerp(Color(f[1]), 0.8)
		var ii := i
		g.add_child(_tile(_img("res://assets/guns/thumb_%d.webp" % weapon, tint), f[0].to_upper(), f[2], i == Game.finish, 120, func():
			Game.finish = ii
			Game.save()
			_spawn_gun()
			_spawn_op()
			_render()))

func _tab_skin() -> void:
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 8)
	body.add_child(chips)
	for gp in [["classic", "CLASSIC"], ["live", "LIVE"], ["legend", "LEGENDS"]]:
		var n := 0
		for k in Look.SKINS:
			if k[3] == gp[0]:
				n += 1
		var on: bool = gp[0] == skin_group
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.text = "%s  %d" % [gp[1], n]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 40)
		b.add_theme_font_override("font", UI.mono)
		b.add_theme_font_size_override("font_size", 12)
		var col := Color("#c58bff") if gp[0] == "legend" else (Color("#5fe0ff") if gp[0] == "live" else UI.FG)
		var sb := UI.box(Color(col, 0.16) if on else Color(1, 1, 1, 0.03), col if on else Color(1, 1, 1, 0.08), 20, 4)
		sb.set_border_width_all(1)
		for st in ["normal", "hover", "focus", "pressed"]:
			b.add_theme_stylebox_override(st, sb)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, col if on else UI.DIM)
		var id: String = gp[0]
		b.pressed.connect(func():
			skin_group = id
			_render())
		UI.pressable(b)
		chips.add_child(b)
	var cur: int = Game.skins[weapon]
	var tip := RichTextLabel.new()
	tip.bbcode_enabled = true
	tip.fit_content = true
	tip.scroll_active = false
	tip.add_theme_font_override("normal_font", UI.body)
	tip.add_theme_font_override("bold_font", UI.display)
	tip.add_theme_font_size_override("normal_font_size", 13)
	tip.add_theme_font_size_override("bold_font_size", 13)
	tip.add_theme_color_override("default_color", UI.DIM)
	tip.text = "Skin for the [b][color=#ffd166]%s[/color][/b]. Pick another gun in the armory to give it its own." % Look.WEAPON_NAME[weapon]
	body.add_child(tip)
	if skin_group == "legend":
		var lore := PanelContainer.new()
		lore.add_theme_stylebox_override("panel", UI.box(Color(0.77, 0.55, 1.0, 0.08), Color(0.77, 0.55, 1.0, 0.35), 12, 12))
		var lv := VBoxContainer.new()
		lore.add_child(lv)
		if Look.SKINS[cur][4] != "":
			lv.add_child(UI.label(Look.SKINS[cur][1].to_upper(), 14, Color("#d9b8ff"), UI.display))
			var p := UI.label(Look.SKINS[cur][4], 13, UI.FG, UI.body)
			p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lv.add_child(p)
		else:
			var p := UI.label("Each legend is a story told in motion. Pick one to read it.", 13, UI.DIM, UI.body)
			p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lv.add_child(p)
		body.add_child(lore)
	var g := _grid(3)
	for i in Look.SKINS.size():
		var k: Array = Look.SKINS[i]
		if k[3] != skin_group:
			continue
		var sw := ColorRect.new()
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/skins/swatch_%d.gdshader" % i)
		m.set_shader_parameter("size", Vector2(150, 74))
		sw.material = m
		var ii := i
		g.add_child(_tile(sw, k[1].to_upper(), k[2], i == cur, 126, func():
			Game.skins[weapon] = ii
			Game.save()
			await _busy("APPLYING " + Look.SKINS[ii][1].to_upper() + "…")
			_spawn_gun()
			if weapon == Game.gun:
				_spawn_op()
			_render()
			await get_tree().process_frame
			await get_tree().process_frame
			_busy_done()))
	var all_same := true
	for v in Game.skins:
		if v != cur:
			all_same = false
	var put := Button.new()
	put.focus_mode = Control.FOCUS_NONE
	put.text = "PUT %s ON EVERY GUN" % Look.SKINS[cur][1].to_upper()
	put.custom_minimum_size = Vector2(0, 50)
	put.disabled = all_same
	put.add_theme_font_override("font", UI.display)
	put.add_theme_font_size_override("font_size", 15)
	var ps := UI.box(Color(0, 0, 0, 0), Color(UI.GOLD, 0.6), 12, 6)
	ps.set_border_width_all(1)
	for st in ["normal", "hover", "focus", "pressed"]:
		put.add_theme_stylebox_override(st, ps)
	var dis := UI.box(Color(0, 0, 0, 0), Color(1, 1, 1, 0.08), 12, 6)
	dis.set_border_width_all(1)
	put.add_theme_stylebox_override("disabled", dis)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		put.add_theme_color_override(c, UI.GOLD)
	put.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.25))
	put.pressed.connect(func():
		for w in 8:
			Game.skins[w] = cur
		Game.save()
		_spawn_op()
		_render()
		UI.toast(ui, Look.SKINS[cur][1] + " on every gun"))
	UI.pressable(put)
	footer.add_child(put)

# ------------------------------------------------------------------ the little loader

var busy_box: Control

## show a small spinner card on the stand and make sure it is on screen before the work starts
func _busy(text: String) -> void:
	_busy_done()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.glass(14, 12, Color(UI.GOLD, 0.5), Color(0.03, 0.035, 0.055, 0.92)))
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 1.0
	p.anchor_bottom = 1.0
	p.offset_left = -330
	p.offset_right = -70
	p.offset_top = -86
	p.offset_bottom = -34
	ui.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(24, 24)
	sp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var t0 := Time.get_ticks_msec()
	sp.draw.connect(func():
		var a := (Time.get_ticks_msec() - t0) / 1000.0 * 6.0
		sp.draw_arc(Vector2(12, 12), 9, 0, TAU, 24, Color(1, 1, 1, 0.15), 2.5, true)
		sp.draw_arc(Vector2(12, 12), 9, a, a + 1.8, 20, UI.GOLD, 2.5, true))
	sp.process_mode = Node.PROCESS_MODE_ALWAYS
	h.add_child(sp)
	var l := UI.label(text, 13, UI.FG, UI.display)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	busy_box = p
	var tw := create_tween().set_loops()
	tw.tween_callback(sp.queue_redraw).set_delay(0.03)
	p.tree_exiting.connect(func(): tw.kill())
	await get_tree().process_frame
	await get_tree().process_frame

func _busy_done() -> void:
	if busy_box:
		busy_box.queue_free()
		busy_box = null

# ------------------------------------------------------------------ motion

func _enter() -> void:
	await get_tree().process_frame
	var i := 0
	for en in enter_nodes:
		var n: Control = en[0]
		var x := n.position.x
		n.position.x = x + en[1]
		n.modulate.a = 0
		var tw := create_tween().set_parallel()
		tw.tween_property(n, "position:x", x, 0.45).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT).set_delay(0.05 * i)
		tw.tween_property(n, "modulate:a", 1.0, 0.3).set_delay(0.05 * i)
		i += 1

var fling := 0.0 # spin speed left after a swipe
var tap_at := Vector2.ZERO

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventScreenDrag or (e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		var d: float = e.relative.x * 0.012
		fling = d / maxf(get_process_delta_time(), 0.008)
		if mode == "operator":
			spin += d
		else:
			gun_spin += d
	elif (e is InputEventScreenTouch and e.pressed) or (e is InputEventMouseButton and e.pressed):
		fling = 0.0
		tap_at = e.position
	elif ((e is InputEventScreenTouch and not e.pressed) or (e is InputEventMouseButton and not e.pressed)) and e.position.distance_to(tap_at) < 18 and op and mode == "operator":
		var feet := cam.unproject_position(op.global_position)
		var head := cam.unproject_position(op.global_position + Vector3(0, 1.9, 0))
		var w := absf(feet.y - head.y) * 0.35
		if Rect2(head.x - w, head.y, w * 2, feet.y - head.y).has_point(e.position):
			EmoteWheel.open(ui, Game.operator, func(i): op.emote(i), (feet + head) / 2)

func _process(dt: float) -> void:
	t += dt
	# the stand sits in the gap between the left column and the kit panel
	var x := 0.42 if mode == "operator" else 0.25
	if mode == "operator":
		cam.position = Vector3(x + sin(t * 0.3) * 0.06, 1.45, 5.6)
		cam.look_at(Vector3(x, 0.95, 0))
	else:
		cam.position = Vector3(x, 1.5, 4.2)
		cam.look_at(Vector3(x, 1.1, 0))
		if absf(fling) < 0.05:
			gun_spin += dt * 0.25
		gun_holder.rotation.y = gun_spin
		gun_holder.position.y = 1.15 + sin(t * 1.2) * 0.03
	# a swipe keeps turning a little, then settles
	if absf(fling) > 0.01:
		if mode == "operator":
			spin += fling * dt
		else:
			gun_spin += fling * dt
		fling = lerpf(fling, 0.0, clampf(dt * 4.0, 0, 1))
	if op:
		op.rotation.y = PI + 0.45 + spin
		op.animate(dt, 0, false, true)
