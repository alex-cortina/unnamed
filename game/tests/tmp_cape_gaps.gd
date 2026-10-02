extends SceneTree
## (temp) how close each cape chain joint sits to each body capsule's bone line at rest (cm)
func _initialize() -> void:
	StageSelect.kind = StageSelect.Kind.DESERT
	StageSelect.chosen = true
	var main := (load("res://main.tscn") as PackedScene).instantiate() as Main
	get_root().add_child(main)
	await process_frame
	await process_frame
	var w: Wizard = main._wizard
	var body: WandererSkinned = w.get("_skinned")
	var rig := body.rig
	var skel := rig.skeleton
	var re := RegEx.create_from_string("Cape([0-9]+)_([0-9]+)$")
	for k in WandererCape.BODY_FROM.size():
		var a := rig.find(WandererCape.BODY_FROM[k])
		var b := rig.find(WandererCape.BODY_TO[k])
		var p0 := rig.rest_global[a].origin
		var p1 := rig.rest_global[b].origin
		var best := 9.0
		var who := ""
		for i in skel.get_bone_count():
			var m := re.search(skel.get_bone_name(i))
			if m == null:
				continue
			var d := WandererCape._segment_distance(rig.rest_global[i].origin, p0, p1)
			if d < best:
				best = d
				who = "chain %s joint %s" % [m.get_string(1), m.get_string(2)]
		print("GAP %-13s nearest cape joint %.1f cm (%s); wanted radius %.1f" % [WandererCape.BODY_FROM[k], best * 100, who, WandererCape.BODY_RADIUS[k] * 100])
	quit(0)
