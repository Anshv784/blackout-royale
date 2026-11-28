## BLACKOUT's look for native screens: colours, fonts and small builders, so every menu matches.
extends Node

const BG := Color("#05060a")
const CARD := Color("#0e1119")
const LINE := Color("#222838")
const FG := Color("#eef1f6")
const DIM := Color("#8a93a8")
const GOLD := Color("#ffd166")
const RED := Color("#ff5d73")
const VIOLET := Color("#c77dff")

var display: Font = load("res://assets/fonts/ChakraPetch-Bold.ttf")
var semi: Font = load("res://assets/fonts/ChakraPetch-SemiBold.ttf")
var body: Font = load("res://assets/fonts/ChakraPetch-Regular.ttf")
var mono: Font = load("res://assets/fonts/JetBrainsMono.ttf")
var theme := Theme.new()

func _ready() -> void:
	theme.default_font = body
	theme.default_font_size = 16
	theme.set_color("font_color", "Label", FG)
	for kind in ["normal", "hover", "pressed", "disabled", "focus"]:
		theme.set_stylebox(kind, "Button", box(CARD if kind != "pressed" else Color("#171b27"), LINE, 12))
	theme.set_color("font_color", "Button", FG)
	theme.set_color("font_pressed_color", "Button", GOLD)
	theme.set_font("font", "Button", semi)
	theme.set_stylebox("normal", "LineEdit", box(Color("#0a0c13"), LINE, 12))
	theme.set_stylebox("focus", "LineEdit", box(Color("#0a0c13"), GOLD, 12))
	theme.set_font("font", "LineEdit", mono)
	theme.set_stylebox("panel", "PanelContainer", box(CARD, LINE, 16))
	theme.set_stylebox("background", "ProgressBar", box(Color(1, 1, 1, 0.1), Color(0, 0, 0, 0), 4))
	theme.set_stylebox("fill", "ProgressBar", box(Color("#eef1f6"), Color(0, 0, 0, 0), 4))
	get_tree().root.theme = theme

func box(bg: Color, border: Color, radius := 12, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1 if border.a > 0 else 0)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	s.anti_aliasing = true
	return s

func label(text: String, size := 16, color := FG, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font:
		l.add_theme_font_override("font", font)
	return l

## kind: "primary" (gold), "gold" (outlined), "ghost", "danger"
func button(text: String, kind := "ghost", size := 15, on_press := Callable()) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_NONE
	var bg := CARD
	var edge := LINE
	var fg := FG
	match kind:
		"primary":
			bg = GOLD
			edge = GOLD
			fg = Color("#141006")
		"gold":
			edge = Color(GOLD, 0.55)
			fg = GOLD
		"danger":
			edge = Color(RED, 0.5)
			fg = RED
	for st in ["normal", "hover", "focus"]:
		b.add_theme_stylebox_override(st, box(bg, edge, 14, 18))
	# disabled: the same shape, dimmed, with readable text (it was gold text on gold)
	b.add_theme_stylebox_override("disabled", box(Color(bg, bg.a * 0.35), Color(edge, edge.a * 0.5), 14, 18))
	b.add_theme_color_override("font_disabled_color", Color(fg if kind != "primary" else GOLD, 0.55))
	b.add_theme_stylebox_override("pressed", box(bg.lightened(0.12) if kind == "primary" else Color("#1a1f2d"), GOLD, 14, 18))
	for c in ["font_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(c, fg)
	b.add_theme_color_override("font_pressed_color", fg)
	b.add_theme_font_override("font", display if kind == "primary" else semi)
	if on_press.is_valid():
		b.pressed.connect(func():
			if Settings.haptics: Input.vibrate_handheld(10)
			on_press.call())
	# instant feedback: shrink a touch while pressed
	b.button_down.connect(func(): b.pivot_offset = b.size / 2; b.scale = Vector2(0.97, 0.97))
	b.button_up.connect(func(): b.scale = Vector2.ONE)
	return b

func toast(parent: Node, text: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(Color("#1c2130"), LINE, 12, 16))
	p.add_child(label(text, 14))
	p.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	p.position.y -= 70
	parent.add_child(p)
	p.reset_size()
	p.position.x = (parent.get_viewport().get_visible_rect().size.x - p.size.x) / 2.0
	p.position.y = parent.get_viewport().get_visible_rect().size.y - 90
	var t := p.create_tween()
	t.tween_interval(3.0)
	t.tween_property(p, "modulate:a", 0.0, 0.4)
	t.tween_callback(p.queue_free)

# ---------------------------------------------------------------- v2: the web's components

func icon(name: String, px := 22, color := FG) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://assets/icons/%s.svg" % name)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(px, px)
	t.modulate = color
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

## a glass card like the web's (rgba(14,17,27,.88), 1px line, rounded)
func glass(radius := 14, pad := 14, border := LINE, bg := Color(0.055, 0.067, 0.106, 0.88)) -> StyleBoxFlat:
	return box(bg, border, radius, pad)

## press feedback for any control: a quick shrink and a tick of vibration
func pressable(c: Control) -> void:
	c.gui_input.connect(func(e):
		if e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
			c.pivot_offset = c.size / 2
			var t := c.create_tween()
			t.tween_property(c, "scale", Vector2(0.96, 0.96) if e.pressed else Vector2.ONE, 0.07))

## an icon over a small mono label (rails, tiles)
func icon_button(icon_name: String, text: String, on_press: Callable, active := false, w := 56, h := 52, icon_px := 20) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(w, h)
	var bg := Color(GOLD, 0.1) if active else Color(0, 0, 0, 0)
	for st in ["normal", "hover", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, box(bg, Color(0, 0, 0, 0), 12, 4))
	b.add_theme_stylebox_override("pressed", box(Color(1, 1, 1, 0.08), Color(0, 0, 0, 0), 12, 4))
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var c := GOLD if active else DIM
	var ic := icon(icon_name, icon_px, c)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	if text != "":
		var l := label(text.to_upper(), 8, c, mono)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	b.pressed.connect(func():
		if Settings.haptics: Input.vibrate_handheld(8)
		on_press.call())
	pressable(b)
	return b

## the BLACKOUT wordmark: the O is the lens
func wordmark(px := 44) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var a := label("BLACK", px, FG, display)
	h.add_child(a)
	var lens := Control.new()
	lens.custom_minimum_size = Vector2(px * 0.82, px)
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lens.draw.connect(func():
		var c := Vector2(px * 0.41, px * 0.62)
		var r := px * 0.3
		lens.draw_arc(c, r, 0, TAU, 48, GOLD, px * 0.11, true)
		lens.draw_circle(c, r * 0.42, Color("#fff1c9")))
	h.add_child(lens)
	h.add_child(label("UT", px, FG, display))
	return h

## the big gold PLAY button with the web's sweeping shine
func play_button(text: String, sub: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	var st := StyleBoxFlat.new()
	st.bg_color = Color("#ffcf52")
	st.set_corner_radius_all(16)
	st.border_width_bottom = 4
	st.border_color = Color("#c9952b")
	st.shadow_size = 0
	st.anti_aliasing = true
	for s in ["normal", "hover", "focus", "disabled"]:
		b.add_theme_stylebox_override(s, st)
	var pr := st.duplicate()
	pr.bg_color = Color("#ffe08a")
	b.add_theme_stylebox_override("pressed", pr)
	b.clip_contents = false
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var t := label(text, 28, Color("#141006"), display)
	t.name = "Title"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var s2 := label(sub.to_upper(), 9, Color(0.08, 0.06, 0.02, 0.7), mono)
	s2.name = "Sub"
	s2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(s2)
	var shine := ColorRect.new()
	shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = load("res://scripts/shine.gdshader")
	shine.material = sm
	# the sweep stays inside the rounded button (the shader masks the corners)
	shine.resized.connect(func(): sm.set_shader_parameter("size", shine.size))
	shine.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.add_child(shine)
	b.pressed.connect(func():
		if Settings.haptics: Input.vibrate_handheld(14)
		on_press.call())
	pressable(b)
	return b

## a small chip (top bar): icon + mono text
func chip(icon_name: String, text: String, color := FG, border := LINE, on_press := Callable()) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.text = text
	b.icon = load("res://assets/icons/%s.svg" % icon_name) if icon_name != "" else null
	b.expand_icon = false
	b.add_theme_constant_override("icon_max_width", 16)
	b.add_theme_font_override("font", mono)
	b.add_theme_font_size_override("font_size", 12)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(c, color)
	for s in ["normal", "hover", "focus", "pressed"]:
		b.add_theme_stylebox_override(s, box(Color(0.047, 0.055, 0.086, 0.85), border, 10, 10))
	b.custom_minimum_size = Vector2(0, 34)
	if on_press.is_valid():
		b.pressed.connect(on_press)
	pressable(b)
	return b
