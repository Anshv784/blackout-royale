## The emote wheel (like the web's EmoteWheel): six emotes in a ring around the centre, each a
## picture of your operator mid-emote. Tap one to play it, tap the centre or outside to close.
## Use anywhere:  EmoteWheel.open(parent_control, operator_index, func(i): ...)
class_name EmoteWheel
extends Control

var op := 0
var on_pick: Callable
var t := 0.0
var at := Vector2(-1, -1)
const R := 92.0
const B := 66.0

## `centre`: where to open it (on the character); default the middle of the screen
static func open(parent: Node, op_index: int, picked: Callable, centre := Vector2(-1, -1)) -> EmoteWheel:
	var w := EmoteWheel.new()
	w.op = op_index
	w.on_pick = picked
	w.at = centre
	parent.add_child(w)
	return w

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = get_viewport_rect().size
	mouse_filter = Control.MOUSE_FILTER_STOP
	# no dark overlay: an invisible catcher so a tap anywhere else closes it
	var dim := Control.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e):
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
			_close())
	add_child(dim)
	var c := size / 2 if at.x < 0 else at
	c.x = clampf(c.x, R + B, size.x - R - B)
	c.y = clampf(c.y, R + B, size.y - R - B)
	# the ring
	var ring := Control.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	ring.draw.connect(func():
		ring.draw_arc(c, R, 0, TAU, 72, Color(1, 0.82, 0.4, 0.35), 2.0, true))
	add_child(ring)
	for i in 6:
		var a := -PI / 2 + i * TAU / 6
		var p := c + Vector2(cos(a), sin(a)) * R
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size = Vector2(B, B)
		b.position = p - b.size / 2
		var on := i == Game.emote
		var sb := UI.box(Color(0.05, 0.055, 0.08, 0.88), UI.GOLD if on else Color(1, 1, 1, 0.22), B / 2, 0)
		sb.set_border_width_all(3 if on else 2)
		var sp := UI.box(Color(1, 0.82, 0.4, 0.35), UI.GOLD, B / 2, 0)
		sp.set_border_width_all(3)
		for k in ["normal", "hover", "focus"]:
			b.add_theme_stylebox_override(k, sb)
		b.add_theme_stylebox_override("pressed", sp)
		b.clip_contents = true
		var pic := TextureRect.new()
		pic.texture = load("res://assets/emotes/%d_%d.png" % [op % 6, i])
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.position = Vector2(8, 2)
		pic.size = Vector2(B - 16, B - 14)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pic)
		var l := UI.label(Look.EMOTES[i][1].to_upper(), 8, UI.GOLD if on else UI.FG, UI.display)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = Vector2(0, B - 15)
		l.size = Vector2(B, 12)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
		var ii := i
		b.pressed.connect(func():
			if Settings.haptics: Input.vibrate_handheld(14)
			# gone the instant you pick
			visible = false
			queue_free()
			on_pick.call(ii))
		UI.pressable(b)
		add_child(b)
		# pop in one after another
		b.pivot_offset = b.size / 2
		b.scale = Vector2(0.4, 0.4)
		b.modulate.a = 0
		var tw := create_tween().set_parallel()
		tw.tween_property(b, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(i * 0.025)
		tw.tween_property(b, "modulate:a", 1.0, 0.15).set_delay(i * 0.025)
	# centre: close
	var x := Button.new()
	x.focus_mode = Control.FOCUS_NONE
	x.size = Vector2(40, 40)
	x.position = c - x.size / 2
	var xs := UI.box(Color(0.05, 0.055, 0.08, 0.88), Color(1, 1, 1, 0.2), 20, 0)
	xs.set_border_width_all(2)
	for k in ["normal", "hover", "focus", "pressed"]:
		x.add_theme_stylebox_override(k, xs)
	var xv := VBoxContainer.new()
	xv.set_anchors_preset(Control.PRESET_FULL_RECT)
	xv.alignment = BoxContainer.ALIGNMENT_CENTER
	xv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	x.add_child(xv)
	var xl := UI.label("✕", 16, UI.DIM, UI.display)
	xl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	xv.add_child(xl)
	x.pressed.connect(_close)
	add_child(x)

func _close() -> void:
	if is_queued_for_deletion():
		return
	queue_free()
