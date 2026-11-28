## How a gun sits in the right hand (tuned by eye), and each gun's real length in metres (the
## source models come in different units, so every gun is scaled to this).
extends Node

var pos := Vector3(0.0, 0.08, 0.05)
var rot := Vector3(0, 0, 0)
const LENGTHS := {"pistol": 0.22, "smg": 0.55, "shotgun": 0.95, "rifle": 0.9, "sniper": 1.15, "lmg": 1.05, "crossbow": 0.8}

func length(name: String) -> float:
	return LENGTHS.get(name, 0.8)
