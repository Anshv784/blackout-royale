## The story, before your first night (and from Home → Story): the web's own cinematic (recorded
## from the web game) with Dusk's voice and the subtitles on top, timed to the video. Skippable.
extends Control

const LINES := [
	[0.4, 3.2, "card", "03:12", "THE GRID FAILS", ""],
	[6.6, 9.4, "name", "DUSK", "the one telling this", ""],
	[13.4, 16.2, "name", "NYX", "the hunter", ""],
	[22.2, 25.0, "name", "WRAITH", "the loud one", ""],
	[33.4, 36.4, "card", "THE MEADOW", "NO WALLS · ONLY GRASS", ""],
	[41.7, 44.3, "name", "VEX", "the quiet one", ""],
	[3.6, 7.29, "say", "Eight of us woke up in the Yard. No lights. One way out.", "", "01"],
	[9.6, 15.48, "say", "My first mistake was the torch. A light lets you see... and lets everyone see you.", "", "02"],
	[15.4, 20.07, "say", "Nyx had already learned that. Anything his light touched was his.", "", "03"],
	[19.9, 23.36, "say", "So I stayed in the dark. And it passed me by.", "", "04"],
	[23.2, 24.94, "say", "Wraith never learned.", "", "05"],
	[25.2, 27.18, "say", "Every shot is a flare.", "", "06"],
	[27.4, 29.1, "say", "Nyx didn't miss.", "", "07"],
	[29.8, 33.49, "say", "Above us, the Warden sees everything. It tells no one.", "", "08"],
	[33.7, 39.72, "say", "The circle didn't care about walls. It pushed the last of us out of the Yard... into the Meadow.", "", "09"],
	[40.2, 42.69, "say", "Out here, the grass is the only cover.", "", "10"],
	[42.4, 44.33, "say", "Gloom kept his torch on.", "", "11"],
	[44.3, 47.2, "say", "Vex didn't need a light. Or a sound.", "", "12"],
	[46.95, 48.93, "say", "So I answered with a grenade.", "", "13"],
	[49.0, 52.04, "say", "And took his bow. Silent. No flash.", "", "14"],
	[51.9, 54.94, "say", "The Warden drew the last circle around the bridge.", "", "15"],
	[55.3, 58.58, "say", "Nyx was still out there... still trusting his light.", "", "16"],
	[59.4, 60.63, "say", "One bolt.", "", "17"],
	[62.0, 66.76, "say", "No flash. No sound. Eight walked in... one walks out.", "", "18"],
]
const END := 68.5

var video: VideoStreamPlayer
var voice := AudioStreamPlayer.new()
var sub_l: Label
var card_l: Label
var card_sub: Label
var title: Label
var shown := {}
var done := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = get_viewport_rect().size
	var bg := ColorRect.new()
	bg.color = Color("#020203")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	video = VideoStreamPlayer.new()
	video.stream = load("res://assets/video/story.ogv")
	video.expand = true
	video.set_anchors_preset(Control.PRESET_FULL_RECT)
	video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(video)
	video.finished.connect(_finish)
	add_child(voice)
	_ui()
	Sfx.ambience(true)
	video.play()
	# first launch only: it counts as seen the moment it starts (closing the app mid-story
	# won't bring it back); the Story tab plays it again on purpose
	if not Game.story_seen:
		Game.story_seen = true
		Game.save()

var name_box: VBoxContainer
var name_l: Label
var name_sub: Label
var shown_name := ""
var end_box: VBoxContainer

func _ui() -> void:
	# film letterbox, 9% of the height top and bottom (the web's .letterbox)
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_right = 1.0
		if top:
			bar.anchor_bottom = 0.09
		else:
			bar.anchor_top = 0.91
			bar.anchor_bottom = 1.0
		add_child(bar)
	# subtitles above the bottom bar
	sub_l = UI.label("", 22, Color("#eef1f6"), UI.body)
	sub_l.anchor_top = 0.72
	sub_l.anchor_bottom = 0.89
	sub_l.anchor_right = 1.0
	sub_l.offset_left = 160
	sub_l.offset_right = -160
	sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_l.add_theme_color_override("font_shadow_color", Color.BLACK)
	sub_l.add_theme_constant_override("shadow_outline_size", 8)
	add_child(sub_l)
	# title cards ("slam"): huge, a quarter of the way down
	var box := VBoxContainer.new()
	box.anchor_right = 1.0
	box.anchor_top = 0.2
	box.anchor_bottom = 0.5
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	card_l = UI.label("", 72, UI.FG, UI.display)
	card_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card_l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	card_l.add_theme_constant_override("shadow_outline_size", 16)
	box.add_child(card_l)
	card_sub = UI.label("", 15, UI.GOLD, UI.mono)
	card_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(card_sub)
	# a character's name: top-left, gold rule on the left, slides in
	name_box = VBoxContainer.new()
	name_box.position = Vector2(get_viewport_rect().size.x * 0.06, get_viewport_rect().size.y * 0.12 + 22)
	name_box.add_theme_constant_override("separation", 4)
	name_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_box.modulate.a = 0
	add_child(name_box)
	var rule := HBoxContainer.new()
	rule.add_theme_constant_override("separation", 12)
	name_box.add_child(rule)
	var gold := ColorRect.new()
	gold.color = UI.GOLD
	gold.custom_minimum_size = Vector2(2, 0)
	rule.add_child(gold)
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 4)
	rule.add_child(nv)
	name_l = UI.label("", 40, UI.FG, UI.display)
	name_l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	name_l.add_theme_constant_override("shadow_outline_size", 10)
	nv.add_child(name_l)
	name_sub = UI.label("", 12, UI.GOLD, UI.mono)
	nv.add_child(name_sub)
	# the end: wordmark, line, facts
	end_box = VBoxContainer.new()
	end_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	end_box.alignment = BoxContainer.ALIGNMENT_CENTER
	end_box.add_theme_constant_override("separation", 10)
	end_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	end_box.modulate.a = 0
	add_child(end_box)
	var wm := UI.wordmark(84)
	wm.alignment = BoxContainer.ALIGNMENT_CENTER
	end_box.add_child(wm)
	var line := UI.label("The battle royale nobody can see. Not even the chain.", 18, Color("#c9d0e0"), UI.body)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_box.add_child(line)
	var facts := HBoxContainer.new()
	facts.alignment = BoxContainer.ALIGNMENT_CENTER
	facts.add_theme_constant_override("separation", 28)
	end_box.add_child(facts)
	for f in [["8", "players"], ["2", "maps"], ["8", "guns"], ["0", "servers"]]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		h.add_child(UI.label(f[0], 20, UI.GOLD, UI.display))
		h.add_child(_vc(UI.label(f[1], 13, UI.DIM, UI.mono)))
		facts.add_child(h)
	var skip := UI.chip("", "SKIP  ›", UI.FG, UI.LINE, _finish)
	skip.add_theme_font_size_override("font_size", 15)
	skip.custom_minimum_size = Vector2(110, 44)
	skip.anchor_left = 1.0
	skip.anchor_right = 1.0
	skip.offset_left = -134
	skip.offset_right = -24
	skip.offset_top = 14
	add_child(skip)

func _vc(c: Control) -> Control:
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c

func _process(_dt: float) -> void:
	if done:
		return
	var t := video.stream_position
	var say := ""
	var card := ["", ""]
	var who := ["", ""]
	for L in LINES:
		if t >= L[0] and t < L[1]:
			if L[2] == "say":
				say = L[3]
			elif L[2] == "name":
				who = [L[3], L[4]]
			else:
				card = [L[3], L[4]]
		if L[2] == "say" and t >= L[0] and t < L[1] and not shown.has(L[5]):
			shown[L[5]] = true
			voice.stream = load("res://assets/story/%s.mp3" % L[5])
			voice.play()
	sub_l.text = say
	card_l.text = card[0]
	card_sub.text = "  ".join(Array(card[1].split(""))) if card[1] != "" else ""
	if who[0] != shown_name:
		shown_name = who[0]
		if who[0] != "":
			name_l.text = who[0]
			name_sub.text = who[1].to_upper()
			name_box.modulate.a = 0
			var x0 := get_viewport_rect().size.x * 0.06
			name_box.position.x = x0 - 14
			var tw := create_tween().set_parallel()
			tw.tween_property(name_box, "modulate:a", 1.0, 0.5).set_trans(Tween.TRANS_BACK)
			tw.tween_property(name_box, "position:x", x0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			create_tween().tween_property(name_box, "modulate:a", 0.0, 0.25)
	end_box.modulate.a = clampf((t - 64.5) / 1.6, 0.0, 1.0)
	if t >= END:
		_finish()

func _finish() -> void:
	if done:
		return
	done = true
	voice.stop()
	Game.story_seen = true
	Game.save()
	Curtain.go("res://scenes/home.tscn")
