## The minimap, top right: the map's walls (from the program's table), the zone and the next zone,
## you with your facing, and whoever your View says you can see right now.
extends Control

var SIZE := 118.0
var tex: ImageTexture
var map_id := -1
var view: Dictionary = {}
var yaw := 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -SIZE - 14
	offset_right = -14
	offset_top = 54
	offset_bottom = 54 + SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true

## MAP: the minimap grows into a big map in the middle of the screen
func set_big(on: bool) -> void:
	SIZE = 340.0 if on else 118.0
	custom_minimum_size = Vector2(SIZE, SIZE)
	if on:
		anchor_left = 0.5
		anchor_right = 0.5
		offset_left = -SIZE / 2
		offset_right = SIZE / 2
		offset_top = 110
		offset_bottom = 110 + SIZE
	else:
		anchor_left = 1.0
		anchor_right = 1.0
		offset_left = -SIZE - 14
		offset_right = -14
		offset_top = 54
		offset_bottom = 54 + SIZE
	queue_redraw()

func show_view(v: Dictionary, map: int, cam_yaw: float) -> void:
	if map != map_id:
		map_id = map
		var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.04, 0.05, 0.08, 0.82))
		# the web's minimap is drawn from the map rows: walls light, roads a shade lighter
		for t in BlackoutMap.wall_tiles(map):
			img.set_pixel(t.x, t.y, Color(0.32, 0.35, 0.42, 0.95))
		tex = ImageTexture.create_from_image(img)
	view = v
	yaw = cam_yaw
	queue_redraw()

func _draw() -> void:
	if tex == null or view.is_empty():
		return
	var k := SIZE / 48.0
	draw_texture_rect(tex, Rect2(Vector2.ZERO, Vector2(SIZE, SIZE)), false)
	draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE, SIZE)), Color(1, 1, 1, 0.15), false, 1.0)
	var z: Vector3 = view.get("zone", Vector3.ZERO)
	if z.z > 0:
		draw_arc(Vector2(z.x, z.y) * k, z.z * k, 0, TAU, 64, Color(1, 0.3, 0.35, 0.9), 1.2, true)
	var n: Vector3 = view.get("next_zone", Vector3.ZERO)
	if n.z > 0 and n.z < z.z:
		draw_arc(Vector2(n.x, n.y) * k, n.z * k, 0, TAU, 64, Color(1, 1, 1, 0.5), 1.0, true)
	for e in view.get("players", []):
		var p: Vector2 = e["pos"]
		draw_circle(p * k, 2.6, Color("#ff5d73"))
	var me: Vector2 = view["me"]["pos"] * k
	# your sight: the flashlight's cone, 10 tiles, ±38°
	var cone := PackedVector2Array([me])
	for i in 9:
		var a := yaw - 0.67 + i * (1.34 / 8.0)
		cone.append(me + Vector2(cos(a), sin(a)) * 10.0 * k)
	draw_colored_polygon(cone, Color(1, 0.95, 0.8, 0.13))
	var f := Vector2(cos(yaw), sin(yaw))
	var s := Vector2(-f.y, f.x)
	draw_colored_polygon(PackedVector2Array([me + f * 6.0, me - f * 3.0 + s * 3.5, me - f * 3.0 - s * 3.5]), Color("#ffd166"))
