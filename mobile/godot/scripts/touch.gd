## Phone controls, drawn and handled natively: left thumb moves (a stick that appears under it,
## push to the rim to run), right thumb drags anywhere to look, buttons under the right thumb.
## Every button's spot, size and visibility come from Settings (the layout editor).
extends Control

signal look_drag(rel: Vector2)

## default spots: centre as a fraction of the screen, base radius in px (at 1x)
const DEFAULTS := {
	"fire":   {"x": 0.92, "y": 0.80, "r": 40, "label": "FIRE", "hold": true},
	"fireL":  {"x": 0.08, "y": 0.34, "r": 30, "label": "FIRE", "hold": true},
	"scope":  {"x": 0.84, "y": 0.52, "r": 25, "label": "SCOPE", "toggle": true},
	"jump":   {"x": 0.83, "y": 0.90, "r": 24, "label": "JUMP"},
	"crouch": {"x": 0.83, "y": 0.72, "r": 24, "label": "CROUCH", "toggle": true},
	"prone":  {"x": 0.76, "y": 0.84, "r": 24, "label": "PRONE", "toggle": true},
	"reload": {"x": 0.95, "y": 0.52, "r": 24, "label": "RELOAD"},
	"swap":   {"x": 0.95, "y": 0.36, "r": 24, "label": "SWAP"},
	"gadget": {"x": 0.75, "y": 0.62, "r": 24, "label": "GADGET", "hold": true},
	"emote":  {"x": 0.69, "y": 0.92, "r": 22, "label": "EMOTE"},
}
var emote_req := false # set when EMOTE is tapped; the night picks it up
const BITS := {"fire": 1, "fireL": 1, "reload": 2, "gadget": 8, "swap": 16, "crouch": 32, "jump": 64, "prone": 128}
const STICK_R := 56.0

var stick := Vector2.ZERO
var stick_touch := -1
var stick_center := Vector2.ZERO
var look_touch := -1
var pressed := {}    # button id -> touch index
var toggled := {}    # crouch / prone
var pulse := {}      # tap buttons: id -> when (ms) the tap stops counting
var font: Font
## layout editor: drag buttons instead of pressing them
var editing := false
var selected := "fire"
var drag_id := ""
var drag_touch := -1
signal selection_changed(id: String)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	font = ThemeDB.fallback_font
	visible = editing or DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()

func spot(id: String) -> Dictionary:
	var d: Dictionary = DEFAULTS[id].duplicate()
	var s: Dictionary = Settings.spots.get(id, {})
	d["x"] = s.get("x", d["x"])
	d["y"] = s.get("y", d["y"])
	d["r"] = float(d["r"]) * float(s.get("s", 1.0)) * Settings.scale
	d["hide"] = s.get("hide", false)
	return d

func _hit(p: Vector2) -> String:
	for id in DEFAULTS:
		var d := spot(id)
		if d["hide"]:
			continue
		var c := Vector2(d["x"], d["y"]) * size
		if p.distance_to(c) <= float(d["r"]) + 10.0:
			return id
	return ""

func _gui_input(e: InputEvent) -> void:
	if editing:
		_edit_input(e)
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			var id := _hit(e.position)
			if id != "":
				pressed[id] = e.index
				_press(id)
			elif e.position.x < size.x * 0.42 and stick_touch < 0:
				stick_touch = e.index
				var r := STICK_R * Settings.stick
				stick_center = e.position.clamp(Vector2(r, r), Vector2(size.x * 0.42 - r, size.y - r))
				_move_stick(e.position)
			elif look_touch < 0:
				look_touch = e.index
		else:
			for id in pressed.keys():
				if pressed[id] == e.index:
					pressed.erase(id)
			if e.index == stick_touch:
				stick_touch = -1
				stick = Vector2.ZERO
			if e.index == look_touch:
				look_touch = -1
		queue_redraw()
		accept_event()
	elif e is InputEventScreenDrag:
		if e.index == stick_touch:
			_move_stick(e.position)
		elif e.index == look_touch or pressed.get("fire", -2) == e.index or pressed.get("fireL", -2) == e.index:
			look_drag.emit(e.relative) # fire buttons also turn the camera while held, to track
		queue_redraw()
		accept_event()

func _press(id: String) -> void:
	if Settings.haptics:
		Input.vibrate_handheld(12)
	if id == "emote":
		emote_req = true
		return
	if DEFAULTS[id].get("toggle", false):
		toggled[id] = not toggled.get(id, false)
		if id == "prone" and toggled[id]:
			toggled["crouch"] = false
	else:
		# a tap counts for 160 ms (like the web), so the rules see it whatever the tick rate; hold
		# buttons (fire) also stay down while the finger is on them
		pulse[id] = Time.get_ticks_msec() + 160

func _move_stick(p: Vector2) -> void:
	var r := STICK_R * Settings.stick
	stick = ((p - stick_center) / r).limit_length(1.0)

func sprinting() -> bool:
	return stick.length() > 0.96 and stick.y < -0.5

func buttons() -> int:
	var b := 0
	for id in pressed:
		if DEFAULTS[id].get("hold", false):
			b |= BITS.get(id, 0)
	for id in toggled:
		if toggled[id]:
			b |= BITS[id]
	var now := Time.get_ticks_msec()
	for id in pulse.keys():
		if now >= int(pulse[id]):
			pulse.erase(id)
		else:
			b |= BITS.get(id, 0)
	return b

## kept for the practice loop; taps now expire by time
func after_tick() -> void:
	pass

func scope_on() -> bool:
	return toggled.get("scope", false)

## let go of everything (a menu opened, the app lost focus, the controls were hidden)
func release_all() -> void:
	pressed.clear()
	pulse.clear()
	stick_touch = -1
	look_touch = -1
	stick = Vector2.ZERO
	queue_redraw()

## a finger lifted anywhere on screen (even over a popup) lets go of whatever it held
func _input(e: InputEvent) -> void:
	if editing or not (e is InputEventScreenTouch) or e.pressed:
		return
	for id in pressed.keys():
		if pressed[id] == e.index:
			pressed.erase(id)
	if e.index == stick_touch:
		stick_touch = -1
		stick = Vector2.ZERO
	if e.index == look_touch:
		look_touch = -1
	queue_redraw()

var had_pulse := false
func _process(_dt: float) -> void:
	# taps expire by time: redraw while one is lit and once when it ends, so no button looks stuck
	var now := Time.get_ticks_msec()
	for id in pulse.keys():
		if now >= int(pulse[id]):
			pulse.erase(id)
	if not pulse.is_empty() or had_pulse:
		queue_redraw()
	had_pulse = not pulse.is_empty()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_VISIBILITY_CHANGED]:
		if what != NOTIFICATION_VISIBILITY_CHANGED or not is_visible_in_tree():
			release_all()

func _draw() -> void:
	var op := Settings.opacity
	# move stick
	var r := STICK_R * Settings.stick
	var c := stick_center if stick_touch >= 0 else Vector2(92, size.y - 92)
	draw_circle(c, r, Color(1, 1, 1, 0.05 * op))
	draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, 0.18 * op), 2.0, true)
	draw_circle(c + stick * r, r * 0.42, Color(1, 0.82, 0.4, 0.35 * op))
	for id in DEFAULTS:
		var d := spot(id)
		if d["hide"] and not editing:
			continue
		var p := Vector2(d["x"], d["y"]) * size
		if editing and id == selected:
			draw_arc(p, float(d["r"]) + 6.0, 0, TAU, 48, Color("#ffd166"), 2.5, true)
		if editing and d["hide"]:
			draw_arc(p, float(d["r"]), 0, TAU, 24, Color(1, 1, 1, 0.25), 1.0, true)
			continue
		var rad: float = d["r"]
		var down: bool = pressed.has(id) or toggled.get(id, false) or pulse.has(id)
		var fire: bool = id.begins_with("fire")
		var fill := Color(0.47, 0.08, 0.04, 0.4) if fire else Color(0.03, 0.04, 0.06, 0.45)
		if down:
			fill = Color(1, 0.82, 0.4, 0.38)
		draw_circle(p, rad, Color(fill, fill.a * op))
		var edge := Color(1, 0.35, 0.27, 0.8) if fire else Color(1, 1, 1, 0.3)
		if toggled.get(id, false): edge = Color("#ffd166")
		draw_arc(p, rad, 0, TAU, 40, Color(edge, edge.a * op), 1.6, true)
		# the web's icon inside, the word under the circle
		var ic: Texture2D = _icon(id)
		var isz := rad * (0.95 if fire else 0.9)
		var tint := Color(1, 0.48, 0.36, op) if fire else Color(1, 1, 1, 0.88 * op)
		if toggled.get(id, false): tint = Color(UI.GOLD, op)
		draw_texture_rect(ic, Rect2(p - Vector2(isz, isz) / 2.0, Vector2(isz, isz)), false, tint)
		var fs := 8
		var txt: String = d["label"]
		var w := UI.mono.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		draw_string(UI.mono, p + Vector2(-w / 2.0, rad + 11), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.7 * op))

func _edit_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			var id := _hit_any(e.position)
			if id != "":
				selected = id
				drag_id = id
				drag_touch = e.index
				selection_changed.emit(id)
		elif e.index == drag_touch:
			drag_id = ""
			drag_touch = -1
		queue_redraw()
		accept_event()
	elif e is InputEventScreenDrag and e.index == drag_touch and drag_id != "":
		var s: Dictionary = Settings.spots.get(drag_id, {})
		var p: Vector2 = (e.position / size).clamp(Vector2(0.03, 0.05), Vector2(0.97, 0.95))
		s["x"] = p.x
		s["y"] = p.y
		Settings.spots[drag_id] = s
		queue_redraw()
		accept_event()

## like _hit, but hidden buttons can be picked too (to show them again)
func _hit_any(p: Vector2) -> String:
	for id in DEFAULTS:
		var d := spot(id)
		if p.distance_to(Vector2(d["x"], d["y"]) * size) <= float(d["r"]) + 12.0:
			return id
	return ""

var _icons := {}
func _icon(id: String) -> Texture2D:
	var name := "fire" if id.begins_with("fire") else id
	if not _icons.has(name):
		_icons[name] = load("res://assets/icons/%s.svg" % name)
	return _icons[name]
