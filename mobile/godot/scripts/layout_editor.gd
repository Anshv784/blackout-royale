## Button layout editor: drag any button where your thumbs want it, size each one, hide the ones
## you don't use, set how see-through they are and how big the move stick is. Saved on this phone.
extends Control

const Touch := preload("res://scripts/touch.gd")
var touch: Control
var sel_l: Label
var size_s: HSlider
var hide_b: Button
var folded := false
var panel: PanelContainer
var body: VBoxContainer

func _ready() -> void:
	# a scene root under the Window isn't sized by anchors: fill the screen explicitly
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = get_viewport_rect().size
	get_viewport().size_changed.connect(func(): if is_inside_tree(): size = get_viewport_rect().size)
	var bg := ColorRect.new()
	bg.color = Color("#0a0c13")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	touch = Control.new()
	touch.set_script(Touch)
	touch.editing = true
	touch.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(touch)
	touch.selection_changed.connect(_select)
	panel = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.position = Vector2(-200, 8)
	panel.custom_minimum_size = Vector2(400, 0)
	add_child(panel)
	var v := VBoxContainer.new()
	panel.add_child(v)
	var head := UI.button("BUTTON LAYOUT · drag any button, tap one to size it", "ghost", 12, _fold)
	v.add_child(head)
	body = VBoxContainer.new()
	v.add_child(body)
	sel_l = UI.label("", 13, UI.GOLD, UI.semi)
	var r1 := HBoxContainer.new()
	r1.add_child(sel_l)
	size_s = _slider(r1, 0.6, 1.8, 1.0, func(x):
		var s: Dictionary = Settings.spots.get(touch.selected, {})
		s["s"] = x
		Settings.spots[touch.selected] = s
		touch.queue_redraw())
	hide_b = UI.button("SHOWN", "ghost", 11, func():
		var s: Dictionary = Settings.spots.get(touch.selected, {})
		s["hide"] = not s.get("hide", false)
		Settings.spots[touch.selected] = s
		_select(touch.selected)
		touch.queue_redraw())
	r1.add_child(hide_b)
	body.add_child(r1)
	_row("All buttons", 0.7, 1.4, Settings.scale, func(x): Settings.scale = x; touch.queue_redraw())
	_row("See-through", 0.25, 1.0, Settings.opacity, func(x): Settings.opacity = x; touch.queue_redraw())
	_row("Move stick", 0.7, 1.5, Settings.stick, func(x): Settings.stick = x; touch.queue_redraw())
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 8)
	for a in [["RESET", "ghost", _reset], ["CANCEL", "ghost", _cancel], ["SAVE", "primary", _save]]:
		var b := UI.button(a[0], a[1], 13, a[2])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		acts.add_child(b)
	body.add_child(acts)
	_select("fire")

func _slider(row: HBoxContainer, lo: float, hi: float, val: float, on: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = val
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(150, 34)
	s.value_changed.connect(on)
	row.add_child(s)
	return s

func _row(name: String, lo: float, hi: float, val: float, on: Callable) -> void:
	var r := HBoxContainer.new()
	var l := UI.label(name, 12, Color("#c9d0e0"))
	l.custom_minimum_size = Vector2(100, 0)
	r.add_child(l)
	_slider(r, lo, hi, val, on)
	body.add_child(r)

func _select(id: String) -> void:
	var s: Dictionary = Settings.spots.get(id, {})
	sel_l.text = touch.DEFAULTS[id]["label"] + ("  (left)" if id == "fireL" else "")
	sel_l.custom_minimum_size = Vector2(100, 0)
	size_s.set_value_no_signal(float(s.get("s", 1.0)))
	hide_b.text = "HIDDEN" if s.get("hide", false) else "SHOWN"

func _fold() -> void:
	folded = not folded
	body.visible = not folded

func _reset() -> void:
	Settings.reset_layout()
	get_tree().reload_current_scene()

func _cancel() -> void:
	Settings._ready() # back to what was saved
	Curtain.go("res://scenes/settings.tscn")

func _save() -> void:
	Settings.save()
	Curtain.go("res://scenes/settings.tscn")
