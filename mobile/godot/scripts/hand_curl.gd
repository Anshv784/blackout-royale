## Closes the fingers round the gun after the animation has posed them (web Soldier.tsx `curl`):
## each finger segment is turned about the knuckle line from its rest pose. The trigger finger on
## the gun hand stays a little straighter.
extends SkeletonModifier3D

var chains := [] # [side amount, [[bone, rest quat, local axis, segment k], ...]]
var holding := true
var boost := 1.0

func setup(sk: Skeleton3D) -> void:
	for side in [["Right", 0.95], ["Left", 0.85]]:
		var s: String = side[0]
		var h := sk.find_bone("mixamorig_%sHand" % s)
		var mid := sk.find_bone("mixamorig_%sHandMiddle1" % s)
		var idx := sk.find_bone("mixamorig_%sHandIndex1" % s)
		var pin := sk.find_bone("mixamorig_%sHandPinky1" % s)
		if h < 0 or mid < 0 or idx < 0 or pin < 0:
			continue
		var wrist := sk.get_bone_global_rest(h).origin
		var finger := (sk.get_bone_global_rest(mid).origin - wrist).normalized()
		var across := (sk.get_bone_global_rest(idx).origin - sk.get_bone_global_rest(pin).origin).normalized()
		var palm := finger.cross(across).normalized()
		if palm.y > 0:
			palm = -palm
		var axis_w := finger.cross(palm).normalized()
		var segs := []
		for f in ["Index", "Middle", "Ring", "Pinky"].size():
			var fname: String = ["Index", "Middle", "Ring", "Pinky"][f]
			for seg in 3:
				var b := sk.find_bone("mixamorig_%sHand%s%d" % [s, fname, seg + 1])
				if b < 0:
					continue
				var local := (sk.get_bone_global_rest(b).basis.orthonormalized().inverse() * axis_w).normalized()
				var k: float = (0.55 if (s == "Right" and f == 0) else 1.0) * [0.95, 1.05, 0.7][seg]
				segs.append([b, sk.get_bone_rest(b).basis.get_rotation_quaternion(), local, k])
		chains.append([side[1], segs])

func _process_modification() -> void:
	if not holding:
		return
	var sk := get_skeleton()
	if sk == null:
		return
	for c in chains:
		var amount: float = c[0]
		for s in c[1]:
			sk.set_bone_pose_rotation(s[0], (s[1] as Quaternion) * Quaternion(s[2], amount * boost * float(s[3])))
