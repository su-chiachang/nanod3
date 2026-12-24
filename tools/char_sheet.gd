extends SceneTree
## 角色檢視表：用遊戲內材質與骨架近拍。執行：godot --script res://tools/char_sheet.gd -- hero skel …
const POSES := [["idle", 0.0, "", 0.0], ["idle", 2.4, "", 0.0], ["run", .6, "", 0.0], ["run", -1.0, "", 0.0], ["atk", .5, "swing_r", .55], ["over", .5, "over", .4]]
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var w := Node3D.new(); root.add_child(w); var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(.16, .17, .2); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(.6, .65, .8); e.environment.ambient_light_energy = .7; e.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; w.add_child(e)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 35, 0); l.light_energy = 2.2; l.shadow_enabled = true; w.add_child(l)
	var c := Camera3D.new(); c.fov = 17; w.add_child(c); c.position = Vector3(0, 3.6, 17); c.look_at(Vector3(0, 1.05, 0)); c.make_current()
	for n in OS.get_cmdline_user_args():
		var rigs: Array[Rig] = []
		for i in POSES.size():
			var r := Rig.new(n, 1.0); w.add_child(r); r.position.x = (i - 2.5) * 2.3; r.rotation.y = POSES[i][1]; r.ph = 1.0; rigs.append(r)
		for k in 40:
			for i in rigs.size(): rigs[i].pose(.03, 1.0 if POSES[i][0] == "run" else 0.0, POSES[i][2], POSES[i][3], 1.0)
		for k in 6: await process_frame
		root.get_texture().get_image().save_png("res://reports/previews/ingame_%s.png" % n)
		for r in rigs: r.queue_free()
		await process_frame
	quit()
