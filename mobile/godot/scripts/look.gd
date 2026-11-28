## Everything you can wear, from the web (app/src/game/look.ts and ui/Characters.tsx), plus how a
## look is put onto a soldier or a gun. Pure data + static helpers.
class_name Look

const OUTFITS := [["Original", "#ffffff", "as issued"], ["Woodland", "#9fb07a", "forest greens"], ["Desert", "#d8bf8e", "sand and dust"], ["Urban", "#a4abb6", "concrete grey"], ["Midnight", "#5f6a8a", "night blue"], ["Arctic", "#e8eef5", "snow white"], ["Crimson", "#c27a74", "dried red"]]
const FINISHES := [["Gunmetal", "#ffffff", "bare steel"], ["Tan", "#d9c39b", "desert tan"], ["Olive", "#9aa678", "field olive"], ["Arctic", "#e9eef4", "polished white"], ["Gold", "#f2cf6a", "gold plate"], ["Crimson", "#d0766d", "red anodised"]]
const EMOTES := [["salute", "Salute", "emote_salute"], ["victory", "Victory", "emote_victory"], ["wave", "Wave", "emote_wave"], ["taunt", "Taunt", "emote_taunt"], ["dance", "Dance", "emote_dance"], ["thumbs", "Thumbs Up", "emote_thumbs"]]
const WEAPON_NAME := ["VESPER", "HORNET", "MAUL", "KESTREL", "TALON", "LANCE", "BULWARK", "WHISPER"]
## type, damage, rate (ticks between shots), magazine, range, note (the program's WEAPONS table)
const GUN_INFO := [["pistol", 22, 7, 10, 16, "sidearm, never runs dry"], ["SMG", 11, 2, 30, 14, "sprays fast, close range"], ["shotgun", 65, 16, 5, 8, "five pellets, one room"], ["assault rifle", 15, 3, 30, 20, "the all-rounder"], ["bolt sniper", 80, 30, 5, 26, "two hits, loud"], ["marksman rifle", 38, 9, 10, 24, "semi-auto, mid range"], ["light machine gun", 13, 2, 60, 20, "pin a corner"], ["crossbow", 70, 26, 1, 26, "no sound, no flash"]]
const ARMORY_ORDER := [0, 1, 2, 3, 5, 4, 6, 7]
## key, name, note, group, lore
const SKINS := [
	["plain", "Factory", "as it left the line", "classic", ""],
	["woodland", "Woodland", "four-colour forest", "classic", ""],
	["digital", "Digital", "urban pixels", "classic", ""],
	["tiger", "Tiger", "burnt orange stripes", "classic", ""],
	["carbon", "Carbon", "woven fibre, gloss", "classic", ""],
	["hex", "Hex Grid", "a pulse runs the cells", "live", ""],
	["ember", "Ember", "charred, still burning", "live", ""],
	["damascus", "Damascus", "folded steel, light sweep", "live", ""],
	["circuit", "Circuit", "signals race the traces", "live", ""],
	["molten", "Molten", "lava that never cools", "live", ""],
	["aurora", "Aurora", "northern lights drift", "live", ""],
	["void", "Void", "nebula and starlight", "live", ""],
	["glitch", "Glitch", "corrupted, flickering", "live", ""],
	["frost", "Frost", "ice crystals that glint", "live", ""],
	["prism", "Prism", "shifts colour as it turns", "live", ""],
	["toxic", "Toxic", "it bubbles", "live", ""],
	["monarch", "Monarch", "butterflies in migration", "legend", "Monarchs fly thousands of miles to a forest none of them has ever seen, and still find it. Wear it for the long way home through the dark."],
	["dragon", "Dragon", "fire runs the scales", "legend", "A dragon sleeps on a hoard it never spends. Tonight the pot is the hoard, and the one who guards it best goes home with it."],
	["koi", "Koi", "laps of a lit pond", "legend", "The koi that swims up the waterfall becomes a dragon. Every night you keep swimming against it."],
	["phoenix", "Phoenix", "burns out, comes back", "legend", "Down is not dead. It burns to ash, waits, and catches again from the grip outward. For the ones who get picked back up."],
	["sakura", "Sakura", "blossoms falling", "legend", "The cherry blossom lasts a week and nobody forgets it. A night lasts five minutes. Make it the one they remember."],
	["storm", "Storm", "lightning in the clouds", "legend", "You see the flash before you hear the thunder, and by then it has already struck. Built for the shot nobody hears coming."],
	["heartbeat", "Last Breath", "a monitor that flatlines", "legend", "Seven heartbeats go flat every night. Every fourth pass the line goes quiet too, to remind you whose is still going."],
	["moon", "Hunter's Moon", "waxes, wanes, clouds cross", "legend", "The one night the moon gives everyone away. Wear it anyway: whoever hunts under it is not hiding."],
	["constellation", "Constellation", "stars joined into figures", "legend", "Sailors found home by joining dots in the dark. The lines draw themselves, hold, and let go, like the people you meet in a night."],
	["abyss", "Abyss", "jellyfish of the deep", "legend", "Down where no sun reaches, everything makes its own light. Nobody brings a torch to the bottom of the sea."],
	["wisp", "Wisp", "spirit lights wander", "legend", "Marsh lights lead travellers off the path. Follow one and you will find someone. Maybe not who you wanted."],
	["clockwork", "Clockwork", "gears that tick", "legend", "The night runs on a twenty-tick heart inside a sealed machine. You only ever need to be one tick faster."],
]
## native operator index (soldier.gd OPERATORS) <-> the web's character id (look.ts CHARACTERS)
const WEB_CHAR := [1, 3, 2, 4, 6, 5]

static func op_from_web(id: int) -> int:
	var i := WEB_CHAR.find(id)
	return i if i >= 0 else 0

## tint every material of a character by the outfit (multiplied over its own colours, like the web)
static func apply_outfit(model: Node, outfit: int) -> void:
	if outfit <= 0:
		return
	var tint := Color(OUTFITS[outfit % OUTFITS.size()][1])
	for mi: MeshInstance3D in _meshes(model):
		for s in mi.mesh.get_surface_count():
			var m: Material = mi.get_active_material(s)
			if m is StandardMaterial3D:
				var d: StandardMaterial3D = m.duplicate()
				d.albedo_color = d.albedo_color * tint
				mi.set_surface_override_material(s, d)

## put a finish and a skin on a gun. `fit` is the transform from the gun scene's root into gun space
## (metres, centred), so a pattern is the same size on every gun, as on the web.
static func apply_gun(gun: Node3D, fit: Transform3D, finish: int, skin: int, glow := 1.0) -> void:
	var ftint := Color(FINISHES[finish % FINISHES.size()][1])
	var has_tint := finish > 0
	for mi: MeshInstance3D in _meshes(gun):
		var rel := _rel(gun, mi)
		for s in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(s)
			var std: StandardMaterial3D = src as StandardMaterial3D
			if skin > 0:
				var sm := ShaderMaterial.new()
				sm.shader = load("res://shaders/skins/gun_%d.gdshader" % skin)
				if std:
					sm.set_shader_parameter("albedo_tex", std.albedo_texture)
					sm.set_shader_parameter("normal_tex", std.normal_texture)
					sm.set_shader_parameter("use_normal", std.normal_enabled and std.normal_texture != null)
					sm.set_shader_parameter("base_rough", std.roughness)
					sm.set_shader_parameter("base_metal", std.metallic)
				sm.set_shader_parameter("to_gun", Projection(fit * rel))
				var tv := Color(1, 1, 1).lerp(ftint, 0.6) * 1.05 if has_tint else Color(1, 1, 1)
				sm.set_shader_parameter("tint", Vector3(tv.r, tv.g, tv.b))
				sm.set_shader_parameter("skin_glow", glow)
				sm.set_shader_parameter("relief", 1.4 if glow >= 1.0 else 1.0)
				mi.set_surface_override_material(s, sm)
			elif std:
				var d: StandardMaterial3D = std.duplicate()
				if d.albedo_texture == null:
					d.albedo_color = Color("#3b3f46")
					d.metallic = 0.6
					d.roughness = 0.45
				if has_tint:
					d.albedo_color = d.albedo_color.lerp(ftint, 0.55)
				mi.set_surface_override_material(s, d)
			else:
				mi.set_surface_override_material(s, null)

static func _rel(root: Node3D, n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t

static func _meshes(n: Node) -> Array:
	var out := []
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		out.append(n)
	for c in n.get_children():
		out.append_array(_meshes(c))
	return out
