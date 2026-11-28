## Who you are on this phone: callsign, operator, the room you're in. Saved in user://profile.json.
extends Node

const NAMES_A := ["COLD", "PALE", "QUIET", "HOLLOW", "GREY", "STILL", "ASH", "LOW"]
const NAMES_B := ["VIPER", "FOX", "LYNX", "RAVEN", "WOLF", "HARE", "BAT", "OWL"]

var callsign := ""
var operator := 0
var outfit := 0
var emote := 3
var map_choice := 0
var bots := 0
var room_id := -1
var room_code := 0
var practice := false
var story_seen := false
var nights := 0 # nights played on this phone (for the level badge)
var finish := 0
var skins := [0, 0, 0, 0, 0, 0, 0, 0] # one per gun, by weapon id
var gun := 3 # the gun you carry in the lobby and the operator screen
## the service record (web: game/career.ts)
var career := {"nights": 0, "wins": 0, "kills": 0, "deaths": 0, "best": 0, "alive": 0.0}

const PATH := "user://profile.json"

func _ready() -> void:
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if typeof(d) == TYPE_DICTIONARY:
			callsign = d.get("callsign", "")
			operator = int(d.get("operator", 0))
			emote = int(d.get("emote", 3))
			story_seen = bool(d.get("story_seen", false))
			nights = int(d.get("nights", 0))
			outfit = clampi(int(d.get("outfit", 0)), 0, 6)
			finish = clampi(int(d.get("finish", 0)), 0, 5)
			gun = clampi(int(d.get("gun", 3)), 0, 7)
			var sk = d.get("skins", [])
			if typeof(sk) == TYPE_ARRAY and sk.size() == 8:
				for i in 8:
					skins[i] = clampi(int(sk[i]), 0, 27)
			var c = d.get("career", {})
			if typeof(c) == TYPE_DICTIONARY:
				for k in career:
					career[k] = c.get(k, career[k])
	if callsign == "":
		callsign = NAMES_A.pick_random() + NAMES_B.pick_random()
		save()

func save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"callsign": callsign, "operator": operator, "emote": emote, "story_seen": story_seen, "nights": nights, "outfit": outfit, "finish": finish, "gun": gun, "skins": skins, "career": career}))

## the three look bytes the program stores with your seat (same packing as the web's encodeLook)
## v2: b13 = 11 · char(3) · outfit(3), b14 = finish(3) · emote(3) · pistol skin bit 4 · long skin bit 4,
## b15 = pistol skin low 4 · long-gun skin low 4. The char is the web's id (Look.WEB_CHAR).
func look_bytes(emote_now := -1) -> PackedByteArray:
	var em: int = emote if emote_now < 0 else emote_now
	var pistol: int = skins[0] & 0x1f
	var long := main_skin() & 0x1f
	var b13: int = 0xc0 | ((Look.WEB_CHAR[operator % 6] & 7) << 3) | (outfit & 7)
	var b14: int = ((finish & 7) << 5) | ((em & 7) << 2) | ((pistol >> 4) << 1) | (long >> 4)
	var b15: int = ((pistol & 0xf) << 4) | (long & 0xf)
	return PackedByteArray([b13, b14, b15])

## the one skin the table sees on your long guns: the carried gun's, else the most used
func main_skin() -> int:
	if gun > 0 and skins[gun] > 0:
		return skins[gun]
	var n := {}
	for w in range(1, 8):
		if skins[w] > 0:
			n[skins[w]] = n.get(skins[w], 0) + 1
	var best := 0
	var most := 0
	for k in n:
		if n[k] > most:
			best = k
			most = n[k]
	return best

## a seat's look from its three bytes (web decodeLook); bots and old clients get a per-seat default
static func decode_look(b: PackedByteArray, seat: int) -> Dictionary:
	if b.size() == 3 and (b[0] & 0xc0) == 0xc0:
		var pistol: int = (b[2] >> 4) | (((b[1] >> 1) & 1) << 4)
		var long: int = (b[2] & 0xf) | ((b[1] & 1) << 4)
		return {"op": Look.op_from_web((b[0] >> 3) & 7), "outfit": b[0] & 7, "finish": b[1] >> 5, "emote": (b[1] >> 2) & 7, "pistol": pistol, "long": long}
	return {"op": seat % 6, "outfit": 1 if seat % 3 == 2 else 0, "finish": 0, "emote": 3, "pistol": 0, "long": 0}
