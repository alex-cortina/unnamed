extends SceneTree
## Temporary probe (boulder code map): lists the wanderer glb's clips (length, track count) and which have finger tracks.


func _initialize() -> void:
	var body := (load("res://assets/characters/wanderer_i/wanderer_i.glb") as PackedScene).instantiate()
	var player: AnimationPlayer = null
	for n in body.find_children("*", "AnimationPlayer", true, false):
		player = n as AnimationPlayer
	var skel: Skeleton3D = null
	for n in body.find_children("*", "Skeleton3D", true, false):
		skel = n as Skeleton3D
	print("bones: ", skel.get_bone_count())
	var fingers: Array[String] = []
	for i in skel.get_bone_count():
		var nm := skel.get_bone_name(i)
		if nm.contains("LeftHand"):
			fingers.append(nm)
	print("left hand bones: ", ", ".join(fingers))
	for a in player.get_animation_list():
		var anim := player.get_animation(a)
		var finger_tracks := 0
		var moving_fingers := 0
		for t in anim.get_track_count():
			var path := String(anim.track_get_path(t))
			if path.contains("LeftHandIndex") or path.contains("LeftHandThumb") or path.contains("LeftHandMiddle"):
				finger_tracks += 1
				if anim.track_get_key_count(t) > 1:
					moving_fingers += 1
		print("clip %s: length %.3f s, tracks %d, left finger tracks %d (keyed >1: %d)" % [a, anim.length, anim.get_track_count(), finger_tracks, moving_fingers])
	body.free()
	quit(0)
