## Player settings, saved on the device (user://settings.json): look sensitivity, haptics, and the
## touch button layout (same model as the web editor: x, y as screen fractions, size, hidden).
extends Node

var sens := 36.0
var haptics := true
var invert_y := false
var opacity := 0.9
var scale := 1.0
var stick := 1.0
var volume := 0.8
var amb_vol := 0.7      # the night's ambience, under the master volume
var quality := 1        # 0 low · 1 medium · 2 high (render scale, shadows, glow)
var fps_cap := 60
var show_fps := false
## id -> {x, y, s, hide}
var spots := {}

const PATH := "user://settings.json"

func _ready() -> void:
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return
	sens = d.get("sens", sens)
	haptics = d.get("haptics", haptics)
	opacity = d.get("opacity", opacity)
	scale = d.get("scale", scale)
	stick = d.get("stick", stick)
	invert_y = d.get("invert_y", invert_y)
	volume = d.get("volume", volume)
	amb_vol = d.get("amb_vol", amb_vol)
	quality = int(d.get("quality", quality))
	fps_cap = int(d.get("fps_cap", fps_cap))
	show_fps = d.get("show_fps", show_fps)
	Engine.max_fps = fps_cap
	(func(): Sfx.volume = volume).call_deferred()
	spots = d.get("spots", {})

func save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"sens": sens, "haptics": haptics, "opacity": opacity, "scale": scale, "stick": stick, "spots": spots, "invert_y": invert_y, "volume": volume, "amb_vol": amb_vol, "quality": quality, "fps_cap": fps_cap, "show_fps": show_fps}))

func reset_layout() -> void:
	spots = {}
	opacity = 0.9
	scale = 1.0
	stick = 1.0
	save()

## render scale for 3D by quality (the HUD stays sharp)
func render_scale() -> float:
	return [0.6, 0.8, 0.95][clampi(quality, 0, 2)]

func reset_all() -> void:
	sens = 36.0
	haptics = true
	invert_y = false
	volume = 0.8
	amb_vol = 0.7
	quality = 1
	fps_cap = 60
	show_fps = false
	Engine.max_fps = fps_cap
	reset_layout()
