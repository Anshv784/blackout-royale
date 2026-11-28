## The night's HUD: alive / killed, health and armour, ammo, the clock, the kill feed, and the
## lights-on verdict at the end.
extends Control

const WEAPONS := ["VESPER", "HORNET", "MAUL", "KESTREL", "TALON", "LANCE", "BULWARK", "WHISPER"]
const COUNTDOWN := 60
const MATCH := 6000

@onready var results: PanelContainer = $Results
@onready var results_l: Label = $Results/V/Text

## the zone's three shrinks (reveal, start, end), ticks after the night goes live (web sim.ts)
const ZONES := [[222, 1111, 2000], [2000, 2666, 3555], [3555, 4000, 4888]]

var alive_n: Label
var kill_n: Label
var net_l: Label
var clock_l: Label
var zone_l: Label
var ammo_l: Label
var gun_l: Label
var pips: HBoxContainer
var hp_fill: ColorRect
var hp_n: Label
var feed_v: VBoxContainer
var compass: Control
var cross: Control
var heading := 0.0
var last_feed := -1

func _ready() -> void:
	for n in ["Top", "Clock", "Bottom", "Feed"]:
		if has_node(n):
			get_node(n).visible = false
	_top_left()
	_compass()
	_bottom()
	_cross()
	feed_v = VBoxContainer.new()
	# under the clock, clear of the minimap and the right-hand buttons
	feed_v.anchor_left = 0.5
	feed_v.anchor_right = 0.5
	feed_v.offset_left = -170
	feed_v.offset_right = 170
	feed_v.offset_top = 150
	feed_v.alignment = BoxContainer.ALIGNMENT_BEGIN
	feed_v.add_theme_constant_override("separation", 3)
	feed_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(feed_v)

func _chip_box() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(Color(0.03, 0.035, 0.055, 0.78), UI.LINE, 10, 10))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

func _top_left() -> void:
	var v := VBoxContainer.new()
	v.position = Vector2(14, 10)
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	var counts := _chip_box()
	v.add_child(counts)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	counts.add_child(h)
	alive_n = UI.label("8", 22, UI.FG, UI.display)
	h.add_child(alive_n)
	h.add_child(_vcenter(UI.label("ALIVE", 10, UI.DIM, UI.mono)))
	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(1, 18)
	sep.color = UI.LINE
	h.add_child(_vcenter(sep))
	kill_n = UI.label("0", 22, UI.GOLD, UI.display)
	h.add_child(kill_n)
	h.add_child(_vcenter(UI.label("KILLED", 10, UI.DIM, UI.mono)))
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 6)
	v.add_child(tools)
	tools.add_child(UI.chip("map", " MAP", UI.FG, UI.LINE, func(): get_parent().toggle_map()))
	tools.add_child(UI.chip("settings", " SETTINGS", UI.FG, UI.LINE, func(): get_parent().open_settings()))
	tools.add_child(UI.chip("exit", " EXIT", UI.RED, Color(UI.RED, 0.4), func(): get_parent().exit_night()))
	net_l = UI.label("●  READY", 10, Color("#4dff9a"), UI.mono)
	var nb := _chip_box()
	nb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	nb.add_child(net_l)
	v.add_child(nb)

func _vcenter(c: Control) -> Control:
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c

func _compass() -> void:
	compass = Control.new()
	compass.anchor_left = 0.5
	compass.anchor_right = 0.5
	compass.offset_left = -230
	compass.offset_right = 230
	compass.offset_top = 6
	compass.offset_bottom = 44
	compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compass.draw.connect(_draw_compass)
	add_child(compass)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.box(Color(0.03, 0.035, 0.055, 0.78), Color(UI.GOLD, 0.45), 12, 14))
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.offset_left = -78
	card.offset_right = 78
	card.offset_top = 52
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 0)
	card.add_child(cv)
	clock_l = UI.label("5:00", 22, UI.GOLD, UI.display)
	clock_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(clock_l)
	zone_l = UI.label("", 9, UI.GOLD, UI.mono)
	zone_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(zone_l)

## a strip of headings like the web: ticks every 15°, letters on the cardinal points
func _draw_compass() -> void:
	var w := compass.size.x
	var mid := w / 2.0
	var deg := fposmod(rad_to_deg(heading) + 90.0, 360.0)
	compass.draw_line(Vector2(0, 22), Vector2(w, 22), Color(1, 1, 1, 0.18), 1.0)
	for k in range(-6, 7):
		var a := snappedf(deg, 15.0) + k * 15.0
		var x := mid + (a - deg) * 3.2
		if x < 0 or x > w:
			continue
		var aa := int(fposmod(a, 360.0))
		var names := {0: "N", 90: "E", 180: "S", 270: "W", 45: "NE", 135: "SE", 225: "SW", 315: "NW"}
		var fade := 1.0 - absf(x - mid) / mid
		if names.has(aa):
			var t: String = names[aa]
			var tw := UI.mono.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			compass.draw_string(UI.mono, Vector2(x - tw / 2, 15), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.9 * fade))
		else:
			var t2 := str(aa)
			var tw2 := UI.mono.get_string_size(t2, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
			compass.draw_string(UI.mono, Vector2(x - tw2 / 2, 14), t2, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 1, 1, 0.55 * fade))
		compass.draw_line(Vector2(x, 18), Vector2(x, 26), Color(1, 1, 1, 0.5 * fade), 1.0)
	compass.draw_colored_polygon(PackedVector2Array([Vector2(mid - 5, 32), Vector2(mid + 5, 32), Vector2(mid, 26)]), Color.WHITE)
	var hd := str(int(deg))
	var hw := UI.mono.get_string_size(hd, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	compass.draw_string(UI.mono, Vector2(mid - hw / 2, 44), hd, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)

func _bottom() -> void:
	var v := VBoxContainer.new()
	v.anchor_left = 0.5
	v.anchor_right = 0.5
	v.anchor_top = 1.0
	v.anchor_bottom = 1.0
	v.offset_left = -170
	v.offset_right = 170
	v.offset_top = -96
	v.offset_bottom = -8
	v.alignment = BoxContainer.ALIGNMENT_END
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	var card := _chip_box()
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.custom_minimum_size = Vector2(150, 0)
	v.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 3)
	card.add_child(cv)
	var top := HBoxContainer.new()
	cv.add_child(top)
	gun_l = UI.label("VESPER", 11, UI.DIM, UI.mono)
	gun_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_vcenter(gun_l))
	ammo_l = UI.label("10", 22, UI.FG, UI.display)
	top.add_child(ammo_l)
	pips = HBoxContainer.new()
	pips.add_theme_constant_override("separation", 2)
	cv.add_child(pips)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	v.add_child(bar)
	bar.add_child(_vcenter(UI.label("+", 16, UI.FG, UI.display)))
	var track := Panel.new()
	track.custom_minimum_size = Vector2(0, 12)
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	track.add_theme_stylebox_override("panel", UI.box(Color(1, 1, 1, 0.1), Color(0, 0, 0, 0), 3, 0))
	bar.add_child(track)
	hp_fill = ColorRect.new()
	hp_fill.color = Color("#eef1f6")
	hp_fill.anchor_bottom = 1.0
	hp_fill.anchor_right = 1.0
	track.add_child(hp_fill)
	hp_n = UI.label("100", 12, UI.FG, UI.mono)
	bar.add_child(_vcenter(hp_n))

func _cross() -> void:
	cross = Control.new()
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cross.draw.connect(func():
		var c := UI.GOLD
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			cross.draw_line(d * 6.0, d * 15.0, c, 2.0, true)
		cross.draw_circle(Vector2.ZERO, 2.2, c))
	add_child(cross)

## night events the announcer calls out (same lines as the web game)
var said := {}
var last_alive := -1
var last_zone := ""
func _say_once(key: String, line: String) -> void:
	if said.has(key): return
	said[key] = true
	Sfx.say(line)

func _announce(v: Dictionary, live: int) -> void:
	if live < 0: return
	if v.get("feed", []).size() > 0: _say_once("first", "first_blood")
	var alive := int(v.get("alive_count", 0))
	if alive != last_alive and last_alive > 0:
		if alive == 3: _say_once("three", "final_three")
		elif alive == 2: _say_once("two", "last_two")
		elif alive == 1 and int(v["me"]["hp"]) > 0: _say_once("win", "victory")
	last_alive = alive
	var z := _zone_text(live)
	if z != last_zone and last_zone != "":
		if z == "ZONE CLOSING": Sfx.say("zone_moving")
		elif z == "FINAL CIRCLE": _say_once("final", "final_circle")
	last_zone = z

func update(v: Dictionary) -> void:
	if night_t0 < 0:
		night_t0 = Time.get_ticks_msec() / 1000.0
	if died_at < 0 and int(v.get("me", {}).get("hp", 1)) <= 0:
		died_at = Time.get_ticks_msec() / 1000.0
		_say_once("down", "youre_down")
	heading = get_parent().cam_yaw
	compass.queue_redraw()
	alive_n.text = str(int(v.get("alive_count", 0)))
	kill_n.text = str(int(v["kills"]))
	var t: int = int(v["tick"])
	var live := t - COUNTDOWN
	if live < 0:
		clock_l.text = "0:%02d" % ceili(-live / 20.0)
		zone_l.text = "DROPPING IN"
	else:
		var left := maxi(0, MATCH - live) / 20
		clock_l.text = "%d:%02d" % [left / 60, left % 60]
		zone_l.text = _zone_text(live)
		_announce(v, live)
	var me: Dictionary = v["me"]
	var hp := int(me["hp"])
	hp_fill.anchor_right = clampf(hp / 100.0, 0.0, 1.0)
	hp_fill.color = Color("#eef1f6") if hp > 35 else Color("#ff5d73")
	hp_n.text = str(hp)
	var w: int = int(me["weapon"])
	gun_l.text = WEAPONS[w % 8]
	var reloading := int(me["reload"]) > 0
	var mag := int(me["mag"])
	ammo_l.text = "··" if reloading else str(mag)
	if pips.get_child_count() != mini(mag, 30) or reloading:
		for c in pips.get_children():
			c.queue_free()
		for i in mini(mag, 30):
			var p := ColorRect.new()
			p.custom_minimum_size = Vector2(5, 6)
			p.color = Color(1, 0.82, 0.4, 0.9) if not reloading else Color(1, 1, 1, 0.2)
			pips.add_child(p)
	var f: Array = v.get("feed", [])
	if f.size() != last_feed:
		last_feed = f.size()
		for c in feed_v.get_children():
			c.queue_free()
		var night: Node = get_parent()
		for i in range(maxi(0, f.size() - 4), f.size()):
			var k: Vector4 = f[i]
			var row := _chip_box()
			row.size_flags_horizontal = Control.SIZE_SHRINK_END
			row.add_child(UI.label("%s  ✕  %s" % [night.seat_name(int(k.y)), night.seat_name(int(k.z))], 11, UI.FG, UI.mono))
			feed_v.add_child(row)

func set_net(text: String, ok: bool) -> void:
	net_l.text = "●  " + text
	net_l.add_theme_color_override("font_color", Color("#4dff9a") if ok else UI.RED)

func _zone_text(live: int) -> String:
	for z in ZONES:
		if live < z[1]:
			return "ZONE CLOSES IN %d:%02d" % [(z[1] - live) / 20 / 60, (z[1] - live) / 20 % 60]
		if live < z[2]:
			return "ZONE CLOSING"
	return "FINAL CIRCLE"

## the lights-on verdict, like the web's: a dim screen, the winner up top, every seat ranked
const OP_KEYS := ["heraklios", "arissa", "ganfaul", "maria", "medea", "vampire"]
const MEDALS := [Color("#ffd166"), Color("#cfd8e6"), Color("#d98c5f")]
var night_t0 := -1.0
var died_at := -1.0

## the lights come on: your result on the left (a trophy if you won, your place if not, the
## numbers, what next), everyone's standings on the right
func show_results(rows: Array) -> void:
	Game.nights += 1
	rows.sort_custom(func(a, b): return int(a["place"]) < int(b["place"]))
	if has_node("Touch"):
		$Touch.visible = false
	results.visible = false
	for c in get_children():
		if c is Control and c != results and c.name != "Touch":
			c.visible = false
	var me_row: Dictionary = {}
	for r in rows:
		if r.get("name", "") == "YOU" or (Game.practice and int(r["seat"]) == 0):
			me_row = r
	var place := int(me_row.get("place", 0))
	var kills := int(me_row.get("kills", 0))
	var won := place == 1
	# the service record (web: game/career.ts)
	var c: Dictionary = Game.career
	c["nights"] = int(c["nights"]) + 1
	c["kills"] = int(c["kills"]) + kills
	if won:
		c["wins"] = int(c["wins"]) + 1
	elif place > 1:
		c["deaths"] = int(c["deaths"]) + 1
	if place > 0 and (int(c["best"]) == 0 or place < int(c["best"])):
		c["best"] = place
	var now := Time.get_ticks_msec() / 1000.0
	var survived := (died_at if died_at > 0 else now) - (night_t0 if night_t0 > 0 else now)
	c["alive"] = float(c.get("alive", 0.0)) + survived
	Game.save()
	var winner := "YOU"
	for r in rows:
		if int(r["place"]) == 1:
			winner = r.get("name", "BOT %d" % int(r["seat"]))
	# the stage
	var dim := ColorRect.new()
	dim.color = Color(0.008, 0.01, 0.016, 0.9)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var glow := Control.new()
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tint := UI.GOLD if won else (Color("#9fb4ff") if place <= 3 else Color("#ff5d73"))
	glow.draw.connect(func():
		var c0 := Vector2(glow.size.x * 0.28, glow.size.y * 0.42)
		for k in 40:
			glow.draw_circle(c0, 440.0 - k * 11.0, Color(tint, 0.004)))
	dim.add_child(glow)
	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 48
	root.offset_right = -36
	root.offset_top = 30
	root.offset_bottom = -28
	root.add_theme_constant_override("separation", 34)
	dim.add_child(root)
	# ---- left: you
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 10)
	root.add_child(left)
	left.add_child(UI.label("THE LIGHTS ARE ON  ·  " + ("PRACTICE" if Game.practice else "ROOM %d" % Game.room_id), 12, UI.GOLD, UI.mono))
	var hero := HBoxContainer.new()
	hero.add_theme_constant_override("separation", 24)
	left.add_child(hero)
	if won:
		hero.add_child(_trophy())
		var hv := VBoxContainer.new()
		hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hv.add_theme_constant_override("separation", 0)
		hv.add_child(UI.label("YOU WON", 72, UI.GOLD, UI.display))
		hv.add_child(UI.label("LAST ONE STANDING", 14, UI.FG, UI.mono))
		hero.add_child(hv)
	else:
		var big := UI.label("#%d" % place if place > 0 else "—", 150, tint, UI.display)
		big.add_theme_constant_override("line_spacing", -30)
		hero.add_child(big)
		var hv := VBoxContainer.new()
		hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hv.add_theme_constant_override("separation", 2)
		hv.add_child(UI.label("OF %d" % rows.size(), 30, UI.FG, UI.display))
		hv.add_child(UI.label(["", "", "SO CLOSE.", "ON THE PODIUM.", "STILL STANDING LONG.", "THE DARK GOT YOU.", "THE DARK GOT YOU.", "NEXT NIGHT."][clampi(place, 0, 7)], 15, UI.DIM, UI.mono))
		hv.add_child(UI.label("%s WON THE NIGHT" % String(winner).to_upper(), 13, UI.GOLD, UI.mono))
		hero.add_child(hv)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 12)
	left.add_child(stats)
	for st in [[str(kills), "KILLS", "fire"], ["%d:%02d" % [int(survived) / 60, int(survived) % 60], "SURVIVED", "target"], ["#%d" % place if place > 0 else "—", "PLACE", "board"]]:
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel", UI.glass(14, 16, UI.LINE, Color(0.04, 0.045, 0.07, 0.9)))
		var ph := HBoxContainer.new()
		ph.add_theme_constant_override("separation", 12)
		p.add_child(ph)
		var ic := UI.icon(st[2], 24, UI.GOLD)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ph.add_child(ic)
		var pv := VBoxContainer.new()
		pv.add_theme_constant_override("separation", -2)
		pv.add_child(UI.label(st[0], 30, UI.FG, UI.display))
		pv.add_child(UI.label(st[1], 10, UI.DIM, UI.mono))
		ph.add_child(pv)
		stats.add_child(p)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(spacer)
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 10)
	left.add_child(acts)
	var home := UI.button("HOME", "ghost", 15, _on_home_pressed)
	home.custom_minimum_size = Vector2(130, 76)
	acts.add_child(home)
	if not Game.practice and Game.room_id >= 0:
		var ver := UI.button("VERIFY", "gold", 15, func(): _verify_into(left))
		ver.custom_minimum_size = Vector2(130, 76)
		acts.add_child(ver)
	var again := Button.new()
	again.focus_mode = Control.FOCUS_NONE
	again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	again.custom_minimum_size = Vector2(0, 76)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#ffcf52")
	sb.skew = Vector2(0.16, 0)
	sb.set_corner_radius_all(8)
	sb.border_width_bottom = 5
	sb.border_color = Color("#b8861f")
	for k in ["normal", "hover", "focus"]:
		again.add_theme_stylebox_override(k, sb)
	var sp2 := sb.duplicate()
	sp2.bg_color = Color("#ffe08a")
	again.add_theme_stylebox_override("pressed", sp2)
	var av := VBoxContainer.new()
	av.set_anchors_preset(Control.PRESET_FULL_RECT)
	av.alignment = BoxContainer.ALIGNMENT_CENTER
	av.add_theme_constant_override("separation", -2)
	av.mouse_filter = Control.MOUSE_FILTER_IGNORE
	again.add_child(av)
	var at := UI.label("PLAY AGAIN", 30, Color("#141006"), UI.display)
	at.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	av.add_child(at)
	var asub := UI.label("NEW PRACTICE NIGHT" if Game.practice else "BACK TO THE ROOM", 10, Color(0.08, 0.06, 0.02, 0.75), UI.mono)
	asub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	av.add_child(asub)
	again.pressed.connect(func():
		if Settings.haptics: Input.vibrate_handheld(16)
		_on_again_pressed())
	UI.pressable(again)
	acts.add_child(again)
	# ---- right: standings
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	panel.add_theme_stylebox_override("panel", UI.glass(18, 18, UI.LINE, Color(0.03, 0.035, 0.055, 0.92)))
	root.add_child(panel)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	panel.add_child(rv)
	var rh := HBoxContainer.new()
	var rl := UI.label("STANDINGS", 12, UI.DIM, UI.mono)
	rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rh.add_child(rl)
	rh.add_child(UI.label("KILLS", 10, UI.DIM, UI.mono))
	rv.add_child(rh)
	var i := 0
	for r in rows:
		var who: String = r.get("name", "YOU" if int(r["seat"]) == 0 else "BOT %d" % int(r["seat"]))
		var mine := who == "YOU"
		var pl := int(r["place"])
		var row := PanelContainer.new()
		row.custom_minimum_size = Vector2(0, 58)
		row.add_theme_stylebox_override("panel", UI.box(Color(1, 0.82, 0.4, 0.14) if mine else Color(1, 1, 1, 0.035), Color(UI.GOLD, 0.7) if mine else Color(0, 0, 0, 0), 12, 8))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		row.add_child(h)
		var medal := Control.new()
		medal.custom_minimum_size = Vector2(36, 36)
		medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var mc: Color = MEDALS[pl - 1] if pl >= 1 and pl <= 3 else Color(1, 1, 1, 0.25)
		medal.draw.connect(func():
			medal.draw_circle(Vector2(18, 18), 17, Color(mc, 0.18 if pl > 3 else 0.9))
			var tx := str(pl)
			var w := UI.display.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			medal.draw_string(UI.display, Vector2(18 - w / 2, 24), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("#141006") if pl <= 3 else UI.FG))
		h.add_child(medal)
		var op := int(r.get("op", Game.operator if mine else int(r["seat"]) % 6))
		var face := TextureRect.new()
		face.texture = load("res://assets/thumbs/%s.png" % OP_KEYS[op % 6])
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		face.custom_minimum_size = Vector2(42, 42)
		face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(face)
		var nv := VBoxContainer.new()
		nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		nv.add_theme_constant_override("separation", -2)
		nv.add_child(UI.label(who, 16, UI.GOLD if mine else UI.FG, UI.display))
		if pl == 1:
			nv.add_child(UI.label("LAST ONE STANDING", 9, UI.GOLD, UI.mono))
		elif r.get("bot", false):
			nv.add_child(UI.label("BOT", 9, UI.DIM, UI.mono))
		h.add_child(nv)
		var kl := UI.label(str(int(r["kills"])), 22, UI.FG if int(r["kills"]) > 0 else UI.DIM, UI.display)
		kl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(kl)
		rv.add_child(row)
		# slide in one after another
		row.modulate.a = 0
		var tw := create_tween().set_parallel()
		tw.tween_property(row, "modulate:a", 1.0, 0.25).set_delay(0.25 + i * 0.06)
		i += 1
	# the hero pops in
	hero.pivot_offset = Vector2(160, 80)
	hero.scale = Vector2(0.85, 0.85)
	hero.modulate.a = 0
	var ht := create_tween().set_parallel()
	ht.tween_property(hero, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	ht.tween_property(hero, "modulate:a", 1.0, 0.3)
	if won:
		_confetti(dim)

## the web's trophy: a gold cup with a star, rays turning behind it
func _trophy() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(170, 170)
	var t0 := Time.get_ticks_msec()
	c.draw.connect(func():
		var o := Vector2(85, 85)
		var rot := (Time.get_ticks_msec() - t0) / 4000.0
		for k in 12:
			var a := rot + k * TAU / 12
			var pts := PackedVector2Array([o, o + Vector2(cos(a - 0.09), sin(a - 0.09)) * 95, o + Vector2(cos(a + 0.09), sin(a + 0.09)) * 95])
			c.draw_colored_polygon(pts, Color(1, 0.82, 0.4, 0.08))
		var s := 1.35
		var at := func(x: float, y: float) -> Vector2: return Vector2(85 + (x - 50) * s, 85 + (y - 52) * s)
		# handles
		c.draw_arc(at.call(25, 30), 13 * s, PI * 0.5, PI * 1.5, 16, Color("#ffd166"), 5)
		c.draw_arc(at.call(75, 30), 13 * s, -PI * 0.5, PI * 0.5, 16, Color("#ffd166"), 5)
		# cup
		var cup := PackedVector2Array()
		cup.append(at.call(27, 8))
		cup.append(at.call(73, 8))
		for k in 13:
			var a := k / 12.0 * PI
			cup.append(at.call(50 + cos(a) * 23, 40 + sin(a) * 30))
		c.draw_colored_polygon(cup, Color("#f2c14e"))
		c.draw_rect(Rect2(at.call(44, 70), Vector2(12, 14) * s), Color("#c9971f"))
		c.draw_rect(Rect2(at.call(31, 84), Vector2(38, 13) * s), Color("#2f3446"))
		# star
		var star := PackedVector2Array()
		for k in 10:
			var a := -PI / 2 + k * PI / 5
			var rr := 10.0 if k % 2 == 0 else 4.5
			star.append(at.call(50 + cos(a) * rr, 36 + sin(a) * rr))
		c.draw_colored_polygon(star, Color("#fff6d6")))
	var tw := create_tween().set_loops()
	tw.tween_callback(c.queue_redraw).set_delay(0.03)
	c.tree_exiting.connect(func(): tw.kill())
	return c

func _confetti(parent: Control) -> void:
	var p := CPUParticles2D.new()
	p.position = Vector2(get_viewport_rect().size.x * 0.25, get_viewport_rect().size.y * 0.3)
	p.amount = 90
	p.lifetime = 2.6
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = Vector2(0, -1)
	p.spread = 80
	p.initial_velocity_min = 260
	p.initial_velocity_max = 520
	p.gravity = Vector2(0, 520)
	p.angular_velocity_min = -360
	p.angular_velocity_max = 360
	p.scale_amount_min = 4
	p.scale_amount_max = 8
	var g := Gradient.new()
	g.colors = PackedColorArray([Color("#ffd166"), Color("#fff1b8"), Color("#c48a17"), Color("#ffd166")])
	p.color_initial_ramp = g
	parent.add_child(p)
	p.emitting = true

func _verify_into(v: Container) -> void:
	var l := UI.label("Checking against the revealed seed…", 12, UI.DIM, UI.mono)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	var r: Array = await Net.req("verify", [Game.room_id])
	if not r[0]:
		l.text = str(r[1])
		return
	var d: Dictionary = JSON.parse_string(r[1])
	l.text = "%s  zone + opening circle re-derived from seed %s… with the program's own code" % ["✓ MATCH" if d["ok"] else "✗ MISMATCH", str(d["seed"]).substr(0, 12)]
	l.add_theme_color_override("font_color", Color("#4dff9a") if d["ok"] else UI.RED)

func _on_again_pressed() -> void:
	if Game.practice:
		get_tree().reload_current_scene()
	else:
		Curtain.go("res://scenes/room.tscn")

func _on_home_pressed() -> void:
	if not Game.practice and Game.room_id >= 0:
		Net.core.unwatch()
		Net.watching = -1
	Sfx.ambience(false)
	Curtain.go("res://scenes/home.tscn")

var hurt_rect: ColorRect
func hurt() -> void:
	if hurt_rect == null:
		hurt_rect = ColorRect.new()
		hurt_rect.color = Color(0.7, 0.02, 0.02, 0.0)
		hurt_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		hurt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(hurt_rect)
		move_child(hurt_rect, 0)
	hurt_rect.color.a = 0.32
	var t := hurt_rect.create_tween()
	t.tween_property(hurt_rect, "color:a", 0.0, 0.45)
